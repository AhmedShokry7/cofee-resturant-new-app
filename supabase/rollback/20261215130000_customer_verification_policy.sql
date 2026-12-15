-- Roll back the local verification policy candidate only after reviewing every
-- function dependency and preserving policy versions/audit history.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';
DO $preflight$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname NOT IN ('pg_catalog','information_schema')
      AND p.oid NOT IN (
        to_regprocedure('identity.customer_verification_policy(text)'),
        to_regprocedure('identity.require_customer_verification(text)'),
      to_regprocedure('identity.require_customer_verification_for_customer(text,uuid)'),
      to_regprocedure('identity.require_customer_verification_for_customer(text,uuid,text)'),
        to_regprocedure('public.admin_update_customer_verification_policy(integer,text,jsonb,text)'),
      to_regprocedure('public.customer_verification_policy(text)'),
      to_regprocedure('public.require_customer_verification(text)'),
        to_regprocedure('public.create_my_customer_event_request(jsonb)'),
        to_regprocedure('public.create_customer_reservation(jsonb)'),
        to_regprocedure('public.finalize_moyasar_checkout(uuid,uuid)'),
        to_regprocedure('public.quote_checkout(uuid,jsonb,text,uuid,text,uuid)'),
        to_regprocedure('public.quote_checkout(uuid,jsonb,text,uuid,text,uuid,bigint)'),
        to_regprocedure('public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)'),
        to_regprocedure('public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint)'),
        to_regprocedure('orders.place_order(uuid,text,text,uuid,text,text,uuid)')
      ) AND (pg_get_functiondef(p.oid) LIKE '%identity.require_customer_verification(%'
        OR pg_get_functiondef(p.oid) LIKE '%identity.require_customer_verification_for_customer(%')
  ) THEN
    RAISE EXCEPTION 'unrecognized dependent function; use forward recovery';
  END IF;
END
$preflight$;

-- Forward recovery is preferred:
-- 1. Keep the policy table/helpers and inspect dependent function bodies,
--    SECURITY DEFINER/search_path, owner, ACLs, idempotency, and payment snapshot
--    behavior. Compare against the latest source migrations 20261209071012,
--    20261125144747, 20261124211129, 270, and 20261212182145.
-- 2. Restore a damaged RPC from its latest source, then reapply the centralized
--    policy check and measured owner/grants. Rehearse in disposable captured
--    state and assert old-client denial and current-client behavior.
-- 3. Never replay a superseded authenticated checkout definition that removes
--    current rate-limit, quote, cart-revision, or payment-snapshot protections.
-- 4. A full rollback requires a separate reviewed migration: restore every
--    latest function definition and ACL first, prove no dependents/data loss,
--    then remove policy objects only if their data has been exported/preserved.
-- Hosted rollback also requires a fresh backup, deployment plan, lock timeout,
-- postconditions, and explicit deployment authorization. This script refuses
-- to destructively remove policy data or active server enforcement.
DO $forward_only$
BEGIN
  RAISE EXCEPTION 'forward recovery only: inspect dependencies and restore guarded current RPC definitions before a separate reviewed hosted rollback';
END
$forward_only$;
COMMIT;
