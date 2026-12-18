-- Synthetic, rollback-contained verification for the forward-only event
-- capture restoration. Run only in the disposable PostgreSQL replay harness.
\set ON_ERROR_STOP on

begin;

do $test$
declare
  v_user_id uuid := extensions.gen_random_uuid();
  v_order_id uuid := extensions.gen_random_uuid();
  v_coupon_id uuid := extensions.gen_random_uuid();
  v_branch_id uuid;
  v_event_count integer;
  v_event marketing.events%rowtype;
begin
  v_branch_id := extensions.gen_random_uuid();
  insert into core.branches (
    id, brand_id, code, name_ar, name_en, address, is_active, settings
  ) values (
    v_branch_id, '00000000-0000-4000-8000-000000000001',
    'MKTTEST' || upper(substr(replace(v_branch_id::text, '-', ''), 1, 10)),
    'Synthetic test', 'Synthetic test', 'Isolated replay fixture', false, '{}'::jsonb
  );

  insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
  values (v_user_id, 'marketing-event-test-' || v_user_id || '@example.invalid', '{}'::jsonb, '{}'::jsonb);

  select count(*) into v_event_count from marketing.events
   where user_id = v_user_id and event_type = 'registration_completed' and source = 'server';
  if v_event_count <> 1 then
    raise exception 'expected one server registration event, received %', v_event_count;
  end if;

  insert into orders.orders (
    id, order_number, user_id, branch_id, fulfillment_type, status,
    subtotal, grand_total, idempotency_key
  ) values (
    v_order_id, 'MKT-TEST-' || v_order_id, v_user_id, v_branch_id, 'pickup', 'pending',
    12.50, 12.50, 'mkt-event-test-' || v_order_id
  );

  insert into marketing.coupons (id, code, title_ar, title_en, discount_type, discount_value)
  values (v_coupon_id, 'MKT' || upper(substr(replace(v_coupon_id::text, '-', ''), 1, 12)), 'اختبار', 'Synthetic test', 'fixed_amount', 1.25);

  insert into marketing.coupon_redemptions (coupon_id, user_id, order_id, amount)
  values (v_coupon_id, v_user_id, v_order_id, 1.25);

  select * into v_event from marketing.events
   where order_id = v_order_id and event_type = 'coupon_redeemed' and source = 'server';
  if not found or v_event.user_id <> v_user_id or v_event.branch_id <> v_branch_id
     or v_event.properties->>'coupon_id' <> v_coupon_id::text
     or (v_event.properties->>'discount_amount')::numeric <> 1.25 then
    raise exception 'coupon redemption event fields do not match the synthetic source rows';
  end if;

  if has_function_privilege('anon', 'marketing.capture_profile_registration()', 'EXECUTE')
     or has_function_privilege('authenticated', 'marketing.capture_profile_registration()', 'EXECUTE')
     or has_function_privilege('anon', 'marketing.capture_coupon_redemption()', 'EXECUTE')
     or has_function_privilege('authenticated', 'marketing.capture_coupon_redemption()', 'EXECUTE') then
    raise exception 'internal trigger capture routine is executable by an API client role';
  end if;
  if has_table_privilege('anon', 'marketing.coupon_redemptions', 'INSERT')
     or has_table_privilege('authenticated', 'marketing.coupon_redemptions', 'INSERT') then
    raise exception 'coupon redemption rows are directly insertable by an API client role';
  end if;
end;
$test$;

rollback;

select 'PASS registration and coupon events are captured from synthetic server-side rows and trigger routines stay private' as result;
