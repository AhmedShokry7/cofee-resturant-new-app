-- Demo Mode uses the existing versioned verification policy. Customer
-- demonstrations are written to an isolated table and never become orders,
-- payments, reservations, loyalty changes, or fulfillment work.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

CREATE TABLE orders.demo_workflows (
  id uuid PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES identity.profiles(id) ON DELETE CASCADE,
  workflow_type text NOT NULL CHECK (workflow_type IN ('checkout','reservation','event')),
  idempotency_key text NOT NULL CHECK (length(btrim(idempotency_key)) BETWEEN 1 AND 128),
  status text NOT NULL DEFAULT 'simulated' CHECK (status = 'simulated'),
  payload jsonb NOT NULL CHECK (jsonb_typeof(payload) = 'object'),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, workflow_type, idempotency_key)
);

ALTER TABLE orders.demo_workflows ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON orders.demo_workflows FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION identity.require_demo_customer_identity(p_customer_id uuid)
RETURNS void
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_email_verified boolean;
  v_policy jsonb;
  v_trusted_identity boolean := false;
BEGIN
  IF auth.uid() IS NULL OR auth.uid() <> p_customer_id THEN
    RAISE EXCEPTION 'authentication required' USING ERRCODE='42501';
  END IF;
  IF NOT identity.is_authorized_demo_customer(p_customer_id) THEN
    RAISE EXCEPTION 'authorized demo customer required' USING ERRCODE='42501';
  END IF;
  SELECT u.email_confirmed_at IS NOT NULL
    INTO v_email_verified FROM auth.users u WHERE u.id=p_customer_id;
  IF v_email_verified IS DISTINCT FROM true THEN
    v_policy := identity.customer_verification_policy();
    IF jsonb_typeof(v_policy->'authentication'->'approved_trusted_identity') <> 'array' THEN
      RAISE EXCEPTION 'trusted identity policy unavailable' USING ERRCODE='55000';
    END IF;
    IF jsonb_array_length(v_policy->'authentication'->'approved_trusted_identity') > 0
       AND to_regclass('auth.identities') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1 FROM auth.identities i
        JOIN jsonb_array_elements_text(v_policy->'authentication'->'approved_trusted_identity') a(provider)
          ON a.provider=i.provider
        WHERE i.user_id=p_customer_id
      ) INTO v_trusted_identity;
    END IF;
    IF NOT v_trusted_identity THEN
      RAISE EXCEPTION 'verified account identity required' USING ERRCODE='42501';
    END IF;
  END IF;
END;
$fn$;
REVOKE ALL ON FUNCTION identity.require_demo_customer_identity(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.create_demo_customer_workflow(
  p_workflow_type text,
  p_payload jsonb,
  p_idempotency_key text
) RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_branch uuid;
  v_phone text;
  v_payload jsonb;
  v_items jsonb := '[]'::jsonb;
  v_item jsonb;
  v_item_count integer := 0;
  v_quantity integer;
  v_total numeric;
  v_id uuid;
  v_created_at timestamptz;
  v_reserved_for timestamptz;
  v_start timestamptz;
  v_end timestamptz;
  v_fulfillment text;
  v_payment text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'authentication required' USING ERRCODE='42501';
  END IF;
  PERFORM identity.require_demo_customer_identity(v_uid);
  IF NOT identity.demo_mode_enabled() THEN
    RAISE EXCEPTION 'demo mode is disabled' USING ERRCODE='55000';
  END IF;
  IF p_workflow_type IS NULL
     OR p_workflow_type NOT IN ('checkout','reservation','event')
     OR jsonb_typeof(p_payload) IS DISTINCT FROM 'object'
     OR pg_column_size(p_payload) > 32768
     OR nullif(btrim(p_idempotency_key),'') IS NULL
     OR length(p_idempotency_key) > 128 THEN
    RAISE EXCEPTION 'invalid demo workflow' USING ERRCODE='22023';
  END IF;

  v_branch := nullif(p_payload->>'branch_id','')::uuid;
  IF v_branch IS NULL OR NOT EXISTS (
    SELECT 1 FROM core.branches b WHERE b.id=v_branch AND b.is_active
  ) THEN
    RAISE EXCEPTION 'active branch required' USING ERRCODE='22023';
  END IF;
  SELECT identity.normalize_customer_contact_phone(
    coalesce(nullif(p_payload->>'contact_phone',''), p.contact_phone)
  ) INTO v_phone
    FROM identity.profiles p WHERE p.id=v_uid;
  IF v_phone IS NULL THEN
    RAISE EXCEPTION 'valid contact phone required' USING ERRCODE='22023';
  END IF;

  IF p_workflow_type='checkout' THEN
    v_fulfillment := coalesce(p_payload->>'fulfillment_type','');
    v_payment := coalesce(p_payload->>'payment_method','');
    IF v_fulfillment NOT IN ('delivery','pickup')
       OR v_payment NOT IN ('cash_on_delivery','sandbox_online') THEN
      RAISE EXCEPTION 'invalid demo checkout' USING ERRCODE='22023';
    END IF;
    IF jsonb_typeof(p_payload->'items') <> 'array' THEN
      RAISE EXCEPTION 'invalid demo cart' USING ERRCODE='22023';
    END IF;
    IF jsonb_array_length(p_payload->'items') < 1
       OR jsonb_array_length(p_payload->'items') > 40 THEN
      RAISE EXCEPTION 'invalid demo cart' USING ERRCODE='22023';
    END IF;
    IF v_fulfillment='delivery' THEN
      IF nullif(p_payload->>'address_id','') IS NULL
         OR nullif(p_payload->>'delivery_zone_id','') IS NULL
         OR NOT EXISTS (
           SELECT 1 FROM identity.customer_addresses a
            WHERE a.id=(p_payload->>'address_id')::uuid
              AND a.user_id=v_uid AND a.archived_at IS NULL
         )
         OR NOT EXISTS (
           SELECT 1 FROM core.delivery_zone_branches dzb
            JOIN core.delivery_zones dz ON dz.id=dzb.zone_id AND dz.is_active
            WHERE dzb.zone_id=(p_payload->>'delivery_zone_id')::uuid
              AND dzb.branch_id=v_branch
         ) THEN
        RAISE EXCEPTION 'delivery address and zone required' USING ERRCODE='22023';
      END IF;
    END IF;
    FOR v_item IN SELECT value FROM jsonb_array_elements(p_payload->'items') LOOP
      IF jsonb_typeof(v_item) <> 'object'
         OR coalesce(v_item->>'product_id','') !~* '^[0-9a-f-]{36}$'
         OR coalesce(v_item->>'quantity','') !~ '^[1-9][0-9]?$' THEN
        RAISE EXCEPTION 'invalid demo cart item' USING ERRCODE='22023';
      END IF;
      v_quantity := (v_item->>'quantity')::integer;
      IF v_quantity > 99 THEN
        RAISE EXCEPTION 'invalid demo cart quantity' USING ERRCODE='22023';
      END IF;
      v_items := v_items || jsonb_build_array(jsonb_build_object(
        'product_id', (v_item->>'product_id')::uuid,
        'quantity', v_quantity
      ));
      v_item_count := v_item_count + v_quantity;
    END LOOP;
    v_total := nullif(p_payload->>'display_total','')::numeric;
    IF v_total IS NULL OR v_total < 0 OR v_total > 10000000 THEN
      RAISE EXCEPTION 'invalid demo display total' USING ERRCODE='22023';
    END IF;
    v_payload := jsonb_build_object(
      'branch_id',v_branch,
      'fulfillment_type',v_fulfillment,
      'payment_method',v_payment,
      'contact_phone_last4',right(v_phone,4),
      'item_count',v_item_count,
      'items',v_items,
      'display_total_only',v_total
    );
  ELSIF p_workflow_type='reservation' THEN
    v_reserved_for := nullif(p_payload->>'reserved_for','')::timestamptz;
    IF v_reserved_for IS NULL OR v_reserved_for <= now()
       OR v_reserved_for > now() + interval '365 days'
       OR coalesce(p_payload->>'reservation_type','') NOT IN ('table','room')
       OR coalesce(p_payload->>'party_size','') !~ '^[1-9][0-9]?$'
       OR (p_payload->>'party_size')::integer > 40 THEN
      RAISE EXCEPTION 'invalid demo reservation' USING ERRCODE='22023';
    END IF;
    v_payload := jsonb_build_object(
      'branch_id',v_branch,
      'reservation_type',p_payload->>'reservation_type',
      'reserved_for',v_reserved_for,
      'duration_minutes',least(greatest(coalesce(nullif(p_payload->>'duration_minutes','')::integer,60),30),480),
      'party_size',(p_payload->>'party_size')::integer,
      'contact_phone_last4',right(v_phone,4)
    );
  ELSE
    v_start := nullif(p_payload->>'preferred_start_at','')::timestamptz;
    v_end := nullif(p_payload->>'preferred_end_at','')::timestamptz;
    IF v_start IS NULL OR v_end IS NULL OR v_start <= now()
       OR v_end <= v_start OR v_end-v_start > interval '8 hours'
       OR coalesce(p_payload->>'guest_count','') !~ '^[1-9][0-9]?$'
       OR (p_payload->>'guest_count')::integer > 40
       OR coalesce(p_payload->>'occasion_type','') NOT IN ('birthday','graduation','family_gathering','other')
       OR coalesce(p_payload->>'requested_space_type','') NOT IN ('any','table','room') THEN
      RAISE EXCEPTION 'invalid demo event request' USING ERRCODE='22023';
    END IF;
    v_payload := jsonb_build_object(
      'branch_id',v_branch,
      'occasion_type',p_payload->>'occasion_type',
      'preferred_start_at',v_start,
      'preferred_end_at',v_end,
      'guest_count',(p_payload->>'guest_count')::integer,
      'space_type',p_payload->>'requested_space_type',
      'contact_phone_last4',right(v_phone,4)
    );
  END IF;

  INSERT INTO orders.demo_workflows(user_id,workflow_type,idempotency_key,payload)
  VALUES (v_uid,p_workflow_type,p_idempotency_key,v_payload)
  ON CONFLICT (user_id,workflow_type,idempotency_key) DO NOTHING
  RETURNING id,created_at INTO v_id,v_created_at;
  IF v_id IS NULL THEN
    SELECT id,created_at INTO v_id,v_created_at FROM orders.demo_workflows
     WHERE user_id=v_uid AND workflow_type=p_workflow_type
       AND idempotency_key=p_idempotency_key;
  END IF;
  RETURN jsonb_build_object(
    'demo',true,
    'workflow_id',v_id,
    'reference','DEMO-' || upper(substr(replace(v_id::text,'-',''),1,10)),
    'created_at',v_created_at,
    'status','simulated'
  );
END;
$fn$;
REVOKE ALL ON FUNCTION public.create_demo_customer_workflow(text,jsonb,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_demo_customer_workflow(text,jsonb,text) TO authenticated;

CREATE OR REPLACE FUNCTION identity.prevent_live_customer_operation_in_demo()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
BEGIN
  IF identity.is_authorized_demo_customer(NEW.user_id) THEN
    RAISE EXCEPTION 'demo customer must use the isolated demo workflow'
      USING ERRCODE='55000';
  END IF;
  RETURN NEW;
END;
$fn$;
REVOKE ALL ON FUNCTION identity.prevent_live_customer_operation_in_demo() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER orders_block_live_demo_customer_insert
  BEFORE INSERT ON orders.orders
  FOR EACH ROW EXECUTE FUNCTION identity.prevent_live_customer_operation_in_demo();

CREATE TRIGGER reservations_block_live_demo_customer_insert
  BEFORE INSERT ON floor.reservations
  FOR EACH ROW EXECUTE FUNCTION identity.prevent_live_customer_operation_in_demo();

CREATE TRIGGER event_requests_block_live_demo_customer_insert
  BEFORE INSERT ON floor.customer_event_requests
  FOR EACH ROW EXECUTE FUNCTION identity.prevent_live_customer_operation_in_demo();

COMMENT ON TABLE orders.demo_workflows IS
  'Isolated customer demonstrations only. Rows are not orders, payments, reservations, fulfillment, or loyalty activity.';

COMMIT;
