-- Disposable migration-replay contract. All synthetic rows roll back.
\set ON_ERROR_STOP on
BEGIN;

INSERT INTO auth.users(id,email,email_confirmed_at,raw_user_meta_data)
VALUES
  ('de000000-0000-4000-8000-000000000001','demo-customer@test.invalid',now(),
   '{"full_name":"Demo Customer","contact_phone":"٠٥٠١٢٣٤٥٦٧"}'::jsonb),
  ('de000000-0000-4000-8000-000000000002','demo-unconfirmed@test.invalid',NULL,
   '{"contact_phone":"0501234567"}'::jsonb),
  ('de000000-0000-4000-8000-000000000003','demo-no-contact@test.invalid',now(),
   '{}'::jsonb),
  ('de000000-0000-4000-8000-000000000004','demo-admin@test.invalid',now(),
   '{"full_name":"Replay Admin"}'::jsonb);

INSERT INTO identity.staff_members(id,user_id,status,full_name,email)
VALUES ('de000000-0000-4000-8000-000000000014',
        'de000000-0000-4000-8000-000000000004','active',
        'Replay Admin','demo-admin@test.invalid');
INSERT INTO identity.staff_roles(staff_id,role_id)
SELECT 'de000000-0000-4000-8000-000000000014',id
  FROM identity.roles WHERE code='owner';

INSERT INTO core.branches(id,brand_id,code,name_ar,name_en,address,is_active)
VALUES ('de000000-0000-4000-8000-000000000010',
        '00000000-0000-4000-8000-000000000001',
        'DEMO_TEST','فرع تجريبي','Demo test branch','Replay fixture',true);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims',
  '{"sub":"de000000-0000-4000-8000-000000000004","role":"authenticated","aud":"authenticated"}',true);
SELECT set_config('request.jwt.claim.sub','de000000-0000-4000-8000-000000000004',true);
SELECT set_config('request.jwt.claim.role','authenticated',true);
DO $admin_policy$
DECLARE
  v_policy jsonb;
  v_new_version integer;
  v_expected integer;
BEGIN
  v_policy := public.customer_verification_policy();
  v_expected := (v_policy->>'version')::integer;
  IF v_expected IS NULL OR v_expected < 2 THEN
    RAISE EXCEPTION 'invalid customer verification policy version';
  END IF;
  v_policy := v_policy - 'mode' - 'version';
  v_policy := jsonb_set(v_policy,'{customer_phone_verification,required_for_customer_workflows}','true'::jsonb);
  v_policy := jsonb_set(v_policy,'{services,online_payment,requires_verified_phone}','true'::jsonb);
  v_policy := jsonb_set(v_policy,'{services,reservation,requires_verified_phone}','true'::jsonb);
  v_policy := jsonb_set(v_policy,'{services,cash_on_delivery,requires_verified_phone}','true'::jsonb);
  v_policy := jsonb_set(v_policy,'{demo}',
    '{"enabled":true,"authorized_customer_ids":["de000000-0000-4000-8000-000000000001"]}'::jsonb,
    true);
  v_new_version := public.admin_update_customer_verification_policy(
    v_expected,'email_first',v_policy,'restore verified phone requirement');
  IF v_new_version IS DISTINCT FROM v_expected + 1 THEN
    RAISE EXCEPTION 'Admin phone-requirement update did not advance the policy version';
  END IF;
  v_policy := jsonb_set(v_policy,'{customer_phone_verification,required_for_customer_workflows}','false'::jsonb);
  v_policy := jsonb_set(v_policy,'{services,online_payment,requires_verified_phone}','false'::jsonb);
  v_policy := jsonb_set(v_policy,'{services,reservation,requires_verified_phone}','false'::jsonb);
  v_policy := jsonb_set(v_policy,'{services,cash_on_delivery,requires_verified_phone}','false'::jsonb);
  v_new_version := public.admin_update_customer_verification_policy(
    v_new_version,'email_first',v_policy,'temporary device demonstration');
  IF v_new_version IS DISTINCT FROM v_expected + 2 THEN
    RAISE EXCEPTION 'Admin phone-requirement update did not restore email-first operation';
  END IF;
END;
$admin_policy$;
RESET ROLE;

UPDATE core.customer_verification_policy
SET policy=jsonb_set(
      jsonb_set(policy,'{demo,enabled}','true'::jsonb,true),
      '{demo,authorized_customer_ids}',
      '["de000000-0000-4000-8000-000000000001","de000000-0000-4000-8000-000000000002","de000000-0000-4000-8000-000000000003"]'::jsonb,
      true)
WHERE singleton;

CREATE TEMP TABLE demo_test_live_counts AS
SELECT (SELECT count(*) FROM orders.orders) AS orders_before,
       (SELECT count(*) FROM payments.payment_transactions) AS payments_before;
DO $auth_phone$
BEGIN
  IF (SELECT phone_confirmed_at FROM auth.users
       WHERE id='de000000-0000-4000-8000-000000000001') IS NOT NULL
     OR (SELECT phone FROM auth.users
          WHERE id='de000000-0000-4000-8000-000000000001') IS NOT NULL THEN
    RAISE EXCEPTION 'demo contact phone was recorded as a verified Auth phone';
  END IF;
END;
$auth_phone$;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims',
  '{"sub":"de000000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
SELECT set_config('request.jwt.claim.sub','de000000-0000-4000-8000-000000000001',true);
SELECT set_config('request.jwt.claim.role','authenticated',true);

DO $test$
DECLARE
  v_policy jsonb;
  v_first jsonb;
  v_retry jsonb;
  v_rejected boolean := false;
BEGIN
  v_policy := public.customer_verification_policy();
  IF v_policy#>>'{demo,enabled}' IS DISTINCT FROM 'true'
     OR v_policy#>>'{demo,authorized}' IS DISTINCT FROM 'true'
     OR v_policy#>'{demo,authorized_customer_ids}' IS NOT NULL THEN
    RAISE EXCEPTION 'customer demo policy response is not scoped or redacted';
  END IF;
  IF has_table_privilege('authenticated','orders.demo_workflows','SELECT')
     OR has_table_privilege('authenticated','orders.demo_workflows','INSERT') THEN
    RAISE EXCEPTION 'demo table is directly accessible to customer sessions';
  END IF;
  IF coalesce((v_policy#>>'{customer_phone_verification,required_for_customer_workflows}')::boolean,true)
     IS DISTINCT FROM false
     OR coalesce((v_policy#>>'{services,cash_on_delivery,requires_verified_phone}')::boolean,true)
     IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'isolated Demo Mode changed the central customer phone policy';
  END IF;
  v_rejected := false;
  BEGIN
    PERFORM identity.require_customer_verification('cash_on_delivery');
  EXCEPTION WHEN SQLSTATE '42501' THEN v_rejected := true;
  END;
  IF v_rejected THEN
    RAISE EXCEPTION 'authenticated COD should follow the disabled global phone requirement';
  END IF;
  v_first := public.create_demo_customer_workflow(
    'checkout',
    '{"branch_id":"de000000-0000-4000-8000-000000000010","fulfillment_type":"pickup","payment_method":"cash_on_delivery","items":[{"product_id":"de000000-0000-4000-8000-000000000099","quantity":2}],"display_total":12.50}'::jsonb,
    'demo-checkout-idem-1');
  v_retry := public.create_demo_customer_workflow(
    'checkout',
    '{"branch_id":"de000000-0000-4000-8000-000000000010","fulfillment_type":"pickup","payment_method":"cash_on_delivery","items":[{"product_id":"de000000-0000-4000-8000-000000000099","quantity":2}],"display_total":12.50}'::jsonb,
    'demo-checkout-idem-1');
  IF v_first->>'status' IS DISTINCT FROM 'simulated'
     OR v_first->>'demo' IS DISTINCT FROM 'true'
     OR v_first->>'workflow_id' IS DISTINCT FROM v_retry->>'workflow_id' THEN
    RAISE EXCEPTION 'demo checkout simulation/idempotency contract failed';
  END IF;
  v_first := public.create_demo_customer_workflow(
    'checkout',
    '{"branch_id":"de000000-0000-4000-8000-000000000010","fulfillment_type":"pickup","payment_method":"sandbox_online","items":[{"product_id":"de000000-0000-4000-8000-000000000099","quantity":1}],"display_total":5}'::jsonb,
    'demo-checkout-sandbox-1');
  IF v_first->>'status' IS DISTINCT FROM 'simulated' THEN
    RAISE EXCEPTION 'sandbox demo payment was not recorded as a simulation';
  END IF;
  v_first := public.create_demo_customer_workflow(
    'reservation',
    jsonb_build_object(
      'branch_id','de000000-0000-4000-8000-000000000010',
      'reserved_for',(now()+interval '2 days')::text,
      'duration_minutes',90,'party_size',2,'contact_phone','0501234567',
      'reservation_type','table'),
    'demo-reservation-1');
  IF v_first->>'status' IS DISTINCT FROM 'simulated' THEN
    RAISE EXCEPTION 'demo reservation was not isolated';
  END IF;
  v_first := public.create_demo_customer_workflow(
    'event',
    jsonb_build_object(
      'branch_id','de000000-0000-4000-8000-000000000010',
      'preferred_start_at',(now()+interval '3 days')::text,
      'preferred_end_at',(now()+interval '3 days 2 hours')::text,
      'guest_count',8,'occasion_type','birthday',
      'requested_space_type','any','contact_phone','0501234567'),
    'demo-event-1');
  IF v_first->>'status' IS DISTINCT FROM 'simulated' THEN
    RAISE EXCEPTION 'demo event request was not isolated';
  END IF;
  PERFORM set_config('request.jwt.claim.sub','de000000-0000-4000-8000-000000000003',true);
  PERFORM set_config('request.jwt.claims',
    '{"sub":"de000000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}',true);
  v_rejected := false;
  BEGIN
    PERFORM public.create_demo_customer_workflow(
      'checkout',
      '{"branch_id":"de000000-0000-4000-8000-000000000010","fulfillment_type":"pickup","payment_method":"cash_on_delivery","items":[{"product_id":"de000000-0000-4000-8000-000000000099","quantity":1}],"display_total":1}'::jsonb,
      'demo-checkout-missing-contact');
  EXCEPTION WHEN SQLSTATE '22023' THEN
    IF SQLERRM NOT LIKE '%valid contact phone required%' THEN RAISE; END IF;
    v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'demo checkout without contact phone was accepted'; END IF;

  PERFORM set_config('request.jwt.claim.sub','de000000-0000-4000-8000-000000000002',true);
  PERFORM set_config('request.jwt.claims',
    '{"sub":"de000000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
  v_rejected := false;
  BEGIN
    PERFORM public.create_demo_customer_workflow(
      'checkout',
      '{"branch_id":"de000000-0000-4000-8000-000000000010","fulfillment_type":"pickup","payment_method":"cash_on_delivery","items":[{"product_id":"de000000-0000-4000-8000-000000000099","quantity":1}],"display_total":1}'::jsonb,
      'demo-unconfirmed-identity');
  EXCEPTION WHEN SQLSTATE '42501' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'unverified account identity was accepted for demo'; END IF;

END;
$test$;

RESET ROLE;
DO $live_counts$
BEGIN
  IF (SELECT count(*) FROM orders.orders) <
       (SELECT orders_before FROM demo_test_live_counts)
     OR (SELECT count(*) FROM payments.payment_transactions) <
       (SELECT payments_before FROM demo_test_live_counts) THEN
    RAISE EXCEPTION 'demo workflow changed an existing live order/payment count';
  END IF;
  IF (SELECT count(*) FROM orders.orders) <>
       (SELECT orders_before FROM demo_test_live_counts)
     OR (SELECT count(*) FROM payments.payment_transactions) <>
       (SELECT payments_before FROM demo_test_live_counts) THEN
    RAISE EXCEPTION 'demo workflow wrote to live order/payment tables';
  END IF;
END;
$live_counts$;
DO $guards$
DECLARE v_rejected boolean;
BEGIN
  v_rejected := false;
  BEGIN
    INSERT INTO orders.orders(user_id)
      VALUES ('de000000-0000-4000-8000-000000000001');
  EXCEPTION WHEN SQLSTATE '55000' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'demo account could insert a live order'; END IF;

  v_rejected := false;
  BEGIN
    INSERT INTO floor.reservations(user_id)
      VALUES ('de000000-0000-4000-8000-000000000001');
  EXCEPTION WHEN SQLSTATE '55000' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'demo account could insert a live reservation'; END IF;

  v_rejected := false;
  BEGIN
    INSERT INTO floor.customer_event_requests(user_id)
      VALUES ('de000000-0000-4000-8000-000000000001');
  EXCEPTION WHEN SQLSTATE '55000' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'demo account could insert a live event request'; END IF;
END;
$guards$;

UPDATE core.customer_verification_policy
SET policy=jsonb_set(policy,'{demo,enabled}','false'::jsonb,true)
WHERE singleton;
DO $production$
BEGIN
  IF identity.is_authorized_demo_customer('de000000-0000-4000-8000-000000000001') THEN
    RAISE EXCEPTION 'Production Mode did not disable the demo exception';
  END IF;
END;
$production$;
ROLLBACK;
