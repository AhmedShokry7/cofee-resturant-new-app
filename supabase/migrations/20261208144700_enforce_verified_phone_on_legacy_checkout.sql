-- Close the legacy public.place_order route with the same trusted Auth check
-- used by the current cart/quote checkout wrappers. Idempotent replays remain
-- before phone enforcement, matching the guarded orders.place_order_with_lines.
-- No existing order/cart/payment data is read beyond the caller's own key or
-- changed by this migration.
-- Reversal: restore the captured definition MD5 282c65bd0d12a0bf6128370aa4eec2a9
-- for orders.place_order(uuid,text,text,uuid,text,text,uuid). The newer checkout
-- guard remains in place. Do not drop the helper while it has any caller.
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';

DO $preflight$
DECLARE
  v_oid oid := 'orders.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure;
  v_public_oid oid := 'public.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure;
  v_definition text := pg_get_functiondef(v_oid);
BEGIN
  IF md5(v_definition) <> '282c65bd0d12a0bf6128370aa4eec2a9' THEN
    RAISE EXCEPTION 'Legacy checkout definition changed since preflight';
  END IF;
  IF NOT (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Legacy checkout must remain SECURITY DEFINER with pinned empty search_path';
  END IF;
  IF to_regprocedure('identity.current_customer_phone_verified()') IS NULL THEN
    RAISE EXCEPTION 'Trusted Auth phone helper is missing';
  END IF;
  IF position('orders.place_order(' in pg_get_functiondef(v_public_oid)) = 0
     OR NOT has_function_privilege('authenticated',v_public_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Expected authenticated legacy public checkout bridge changed';
  END IF;
  IF position('identity.current_customer_phone_verified()' in v_definition) > 0 THEN
    RAISE EXCEPTION 'Legacy checkout already has the phone guard; reconcile ledger first';
  END IF;
  IF EXISTS (SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208144700') THEN
    RAISE EXCEPTION 'Migration version already exists';
  END IF;
END
$preflight$;

CREATE OR REPLACE FUNCTION orders.place_order(
  p_cart_id uuid,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_delivery_zone_id uuid DEFAULT NULL,
  p_coupon_code text DEFAULT NULL,
  p_note text DEFAULT NULL,
  p_address_id uuid DEFAULT NULL
)
RETURNS TABLE (
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_existing orders.orders%rowtype;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'authentication required' USING errcode='42501';
  END IF;
  IF nullif(btrim(coalesce(p_idempotency_key,'')), '') IS NULL THEN
    RAISE EXCEPTION 'idempotency key required' USING errcode='22023';
  END IF;

  PERFORM pg_advisory_xact_lock(
    hashtextextended(v_uid::text || ':order:' || p_idempotency_key, 0)
  );
  SELECT * INTO v_existing
    FROM orders.orders o
   WHERE o.user_id=v_uid AND o.idempotency_key=p_idempotency_key;
  IF FOUND THEN
    RETURN QUERY SELECT v_existing.id, v_existing.order_number,
      v_existing.subtotal, v_existing.discount_total, v_existing.delivery_fee,
      v_existing.tax_total, v_existing.grand_total,
      v_existing.loyalty_points_earned, true;
    RETURN;
  END IF;

  IF NOT identity.current_customer_phone_verified() THEN
    RAISE EXCEPTION 'verified phone required' USING errcode='42501';
  END IF;

  PERFORM public.enforce_customer_rate_limit('place_order', 1);
  RETURN QUERY SELECT * FROM orders.place_order_unlimited(
    p_cart_id, p_idempotency_key, p_fulfillment_type,
    p_delivery_zone_id, p_coupon_code, p_note, p_address_id
  );
END;
$fn$;

DO $postcondition$
DECLARE
  v_oid oid := 'orders.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure;
  v_definition text := pg_get_functiondef(v_oid);
BEGIN
  IF NOT (SELECT prosecdef AND proconfig @> ARRAY['search_path=""'] FROM pg_proc WHERE oid=v_oid) THEN
    RAISE EXCEPTION 'Legacy checkout security attributes changed';
  END IF;
  IF position('identity.current_customer_phone_verified()' in v_definition) <=
     position('return query select v_existing.id' in v_definition) THEN
    RAISE EXCEPTION 'Phone guard must follow the valid idempotent replay return';
  END IF;
  IF NOT has_function_privilege('authenticated',v_oid,'EXECUTE') THEN
    RAISE EXCEPTION 'Legacy checkout compatibility grant was lost';
  END IF;
  IF NOT has_function_privilege('authenticated','public.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure,'EXECUTE') THEN
    RAISE EXCEPTION 'Public legacy checkout bridge grant was lost';
  END IF;
END
$postcondition$;

INSERT INTO supabase_migrations.schema_migrations(version,name,statements)
VALUES (
  '20261208144700',
  'enforce_verified_phone_on_legacy_checkout',
  ARRAY[]::text[]
);
DO $ledgercheck$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM supabase_migrations.schema_migrations
     WHERE version='20261208144700' AND name='enforce_verified_phone_on_legacy_checkout'
  ) THEN
    RAISE EXCEPTION 'Migration ledger postcondition failed';
  END IF;
END
$ledgercheck$;
COMMIT;
