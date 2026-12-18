-- Narrow ACL repair: the function body already rejects non-service_role callers.
-- Reversal: GRANT EXECUTE ON FUNCTION public.service_finish_account_deletion(uuid, uuid, text) TO authenticated;
-- The reverse grant should only be used as an explicit reviewed rollback.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';
DO $preflight$
DECLARE v_oid oid;
BEGIN
  SELECT p.oid INTO v_oid
  FROM pg_proc p
  WHERE p.oid = 'public.service_finish_account_deletion(uuid,uuid,text)'::regprocedure
    AND p.prosecdef
    AND p.proconfig @> ARRAY['search_path=""'];
  IF v_oid IS NULL THEN RAISE EXCEPTION 'Expected SECURITY DEFINER function and pinned empty search_path'; END IF;
  IF md5(pg_get_functiondef(v_oid)) <> 'aa139f7c008d83696019d14ef38b5fca' THEN
    RAISE EXCEPTION 'Function definition changed since preflight; aborting ACL repair';
  END IF;
  IF NOT has_function_privilege('authenticated', v_oid, 'EXECUTE')
     OR NOT has_function_privilege('service_role', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'ACL differs from captured precondition; aborting';
  END IF;
  IF EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208135443') THEN
    RAISE EXCEPTION 'Migration version already exists';
  END IF;
END
$preflight$;
REVOKE ALL ON FUNCTION public.service_finish_account_deletion(uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.service_finish_account_deletion(uuid, uuid, text) TO service_role;
DO $postcondition$
DECLARE v_oid oid := 'public.service_finish_account_deletion(uuid,uuid,text)'::regprocedure;
BEGIN
  IF has_function_privilege('anon', v_oid, 'EXECUTE')
     OR has_function_privilege('authenticated', v_oid, 'EXECUTE')
     OR NOT has_function_privilege('service_role', v_oid, 'EXECUTE') THEN
    RAISE EXCEPTION 'Unexpected function ACL after repair';
  END IF;
  IF md5(pg_get_functiondef(v_oid)) <> 'aa139f7c008d83696019d14ef38b5fca'
     OR NOT (SELECT proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Function body or pinned search_path changed unexpectedly';
  END IF;
END
$postcondition$;
INSERT INTO supabase_migrations.schema_migrations(version,name,statements)
VALUES ('20261208135443','revoke_account_deletion_finish_authenticated_execute',ARRAY[
  'REVOKE ALL ON FUNCTION public.service_finish_account_deletion(uuid, uuid, text) FROM PUBLIC, anon, authenticated',
  'GRANT EXECUTE ON FUNCTION public.service_finish_account_deletion(uuid, uuid, text) TO service_role'
]);
DO $ledgercheck$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208135443' AND name='revoke_account_deletion_finish_authenticated_execute' AND array_length(statements,1)=2) THEN
    RAISE EXCEPTION 'Migration ledger postcondition failed';
  END IF;
END
$ledgercheck$;
COMMIT;
