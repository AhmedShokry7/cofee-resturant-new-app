-- Enforce mandatory verified-phone status from the caller's trusted Auth row.
-- This deliberately does not alter auth.users or depend on an Auth-owned trigger.
-- Carries the safe checkout effect for
-- legacy_20261126161000_mandatory_verified_customer_phone.sql.
-- Reversal: replace orders.place_order_with_lines with the captured prior
-- definition (pg_get_functiondef MD5 23ef308f1fb67595ab214a5a8eb6a0d0) and drop
-- identity.current_customer_phone_verified() after verifying no other callers.
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';
DO $preflight$
DECLARE v_oid oid := 'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure;
DECLARE v_old text;
DECLARE v_anchor text := '  perform public.enforce_customer_rate_limit(''place_order'', 1);';
BEGIN
  IF md5(pg_get_functiondef(v_oid)) <> '23ef308f1fb67595ab214a5a8eb6a0d0' THEN
    RAISE EXCEPTION 'Checkout definition changed since preflight';
  END IF;
  IF NOT (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Checkout must remain SECURITY DEFINER with pinned empty search_path';
  END IF;
  IF to_regprocedure('identity.current_customer_phone_verified()') IS NOT NULL THEN
    RAISE EXCEPTION 'Phone-verification helper already exists; reconcile before proceeding';
  END IF;
  IF NOT has_table_privilege('postgres','auth.users','SELECT') THEN
    RAISE EXCEPTION 'Current function owner cannot read Auth records';
  END IF;
  IF length(pg_get_functiondef(v_oid))-length(replace(pg_get_functiondef(v_oid),v_anchor,'')) <> length(v_anchor) THEN
    RAISE EXCEPTION 'Checkout insertion anchor is not unique';
  END IF;
  IF EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208141126') THEN
    RAISE EXCEPTION 'Migration version already exists';
  END IF;
END
$preflight$;
CREATE OR REPLACE FUNCTION identity.current_customer_phone_verified()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT EXISTS (
    SELECT 1
    FROM auth.users AS u
    WHERE u.id = auth.uid()
      AND u.phone_confirmed_at IS NOT NULL
      AND nullif(btrim(u.phone), '') IS NOT NULL
  );
$fn$;
REVOKE ALL ON FUNCTION identity.current_customer_phone_verified() FROM PUBLIC, anon, authenticated, service_role;
DO $rewrite$
DECLARE v_oid oid := 'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure;
DECLARE v_old text := pg_get_functiondef(v_oid);
DECLARE v_anchor text := '  perform public.enforce_customer_rate_limit(''place_order'', 1);';
DECLARE v_replacement text := E'  if not identity.current_customer_phone_verified() then\n    raise exception ''verified phone required'' using errcode = ''42501'';\n  end if;\n\n' || v_anchor;
BEGIN
  IF length(v_old)-length(replace(v_old,v_anchor,'')) <> length(v_anchor) THEN
    RAISE EXCEPTION 'Checkout insertion anchor changed during migration';
  END IF;
  EXECUTE replace(v_old,v_anchor,v_replacement);
END
$rewrite$;
DO $postcondition$
DECLARE v_oid oid := 'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure;
DECLARE v_helper oid := 'identity.current_customer_phone_verified()'::regprocedure;
BEGIN
  IF NOT position('identity.current_customer_phone_verified()' in pg_get_functiondef(v_oid)) > 0 THEN
    RAISE EXCEPTION 'Checkout does not enforce the Auth-backed phone check';
  END IF;
  IF NOT (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Checkout security attributes changed';
  END IF;
  IF NOT (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_helper) THEN
    RAISE EXCEPTION 'Phone helper security attributes changed';
  END IF;
  IF has_function_privilege('anon',v_helper,'EXECUTE') OR has_function_privilege('authenticated',v_helper,'EXECUTE') OR has_function_privilege('service_role',v_helper,'EXECUTE') THEN
    RAISE EXCEPTION 'Internal phone helper is unexpectedly executable by an API role';
  END IF;
END
$postcondition$;
INSERT INTO supabase_migrations.schema_migrations(version,name,statements)
VALUES ('20261208141126','enforce_verified_auth_phone_for_checkout',ARRAY[]::text[]);
DO $ledgercheck$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208141126' AND name='enforce_verified_auth_phone_for_checkout') THEN
    RAISE EXCEPTION 'Migration ledger postcondition failed';
  END IF;
END
$ledgercheck$;
COMMIT;
