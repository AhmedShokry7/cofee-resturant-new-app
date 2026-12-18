-- Restrict the exposed SECURITY DEFINER search RPC to trusted backend roles.
-- Customer catalog search is rate-limited by Edge Function catalog-search;
-- this prevents direct Data API RPC calls from bypassing that quota.
-- Reversal: GRANT EXECUTE ON FUNCTION catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer) TO PUBLIC, anon, authenticated;
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';
DO $preflight$
DECLARE v_oid oid := 'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)'::regprocedure;
BEGIN
  IF md5(pg_get_functiondef(v_oid)) <> '7e48dcaf88899d417536fe8fee30b654' THEN
    RAISE EXCEPTION 'Catalog search definition changed since preflight';
  END IF;
  IF NOT (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Catalog search security attributes differ from reviewed state';
  END IF;
  IF NOT has_function_privilege('anon',v_oid,'EXECUTE')
     OR NOT has_function_privilege('authenticated',v_oid,'EXECUTE')
     OR NOT has_function_privilege('service_role',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Catalog search grants differ from reviewed precondition';
  END IF;
  IF EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208142349') THEN
    RAISE EXCEPTION 'Migration version already exists';
  END IF;
END
$preflight$;
REVOKE ALL ON FUNCTION catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer) TO service_role;
DO $postcondition$
DECLARE v_oid oid := 'catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)'::regprocedure;
BEGIN
  IF has_function_privilege('anon',v_oid,'EXECUTE')
     OR has_function_privilege('authenticated',v_oid,'EXECUTE')
     OR NOT has_function_privilege('service_role',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Unexpected catalog search ACL after repair';
  END IF;
  IF md5(pg_get_functiondef(v_oid)) <> '7e48dcaf88899d417536fe8fee30b654'
     OR NOT (SELECT proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Catalog search body or pinned search_path changed';
  END IF;
  IF NOT has_function_privilege('authenticated','public.assistant_search_knowledge(text,uuid,text,integer)','EXECUTE')
     OR NOT has_function_privilege('service_role','public.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)','EXECUTE') THEN
    RAISE EXCEPTION 'Authenticated assistant or service search wrapper contract changed';
  END IF;
END
$postcondition$;
INSERT INTO supabase_migrations.schema_migrations(version,name,statements)
VALUES ('20261208142349','restrict_exposed_catalog_search_rpc_to_service_role',ARRAY[
  'REVOKE ALL ON FUNCTION catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer) FROM PUBLIC, anon, authenticated',
  'GRANT EXECUTE ON FUNCTION catalog.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer) TO service_role'
]);
DO $ledgercheck$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208142349' AND name='restrict_exposed_catalog_search_rpc_to_service_role' AND array_length(statements,1)=2) THEN
    RAISE EXCEPTION 'Migration ledger postcondition failed';
  END IF;
END
$ledgercheck$;
COMMIT;
