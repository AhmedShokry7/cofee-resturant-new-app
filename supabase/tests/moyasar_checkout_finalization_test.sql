-- moyasar_checkout_finalization_test.sql
-- Rollback-only behavior contract for the customer payment finalizer.
-- It creates synthetic Auth/catalog/payment fixtures and verifies that repeat
-- finalization returns one paid order and one captured transaction.

\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email, phone, phone_confirmed_at)
values (
  '8f900000-0000-4000-8000-000000000001',
  'moyasar-finalize@test.local',
  '+966500000901',
  now()
);

insert into identity.profiles (id, full_name, email, phone, phone_verified_at)
values (
  '8f900000-0000-4000-8000-000000000001',
  'Moyasar Finalize Test',
  'moyasar-finalize@test.local',
  '+966500000901',
  now()
)
on conflict (id) do update
set full_name = excluded.full_name,
    email = excluded.email,
    phone = excluded.phone,
    phone_verified_at = excluded.phone_verified_at;

insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active, settings
)
values (
  '8f900000-0000-4000-8000-000000000002',
  '00000000-0000-4000-8000-000000000001',
  'MOYASAR_FINALIZE_TEST', 'اختبار الدفع', 'Payment Finalize Test',
  'TEST ONLY', true, '{}'::jsonb
);

insert into catalog.categories (id, name_ar, name_en, slug)
values (
  '8f900000-0000-4000-8000-000000000003',
  'اختبار فقط', 'Test Only', 'moyasar-finalize-test-only'
);

insert into catalog.products (
  id, category_id, sku, slug, name_ar, name_en, base_price, is_active
)
values (
  '8f900000-0000-4000-8000-000000000004',
  '8f900000-0000-4000-8000-000000000003',
  'MOYASAR-FINALIZE-1', 'moyasar-finalize-product',
  'منتج اختبار الدفع', 'Payment Finalize Product', 10.00, true
);

insert into inventory.branch_stock (
  branch_id, product_id, variant_key, quantity_on_hand, allow_negative
)
values (
  '8f900000-0000-4000-8000-000000000002',
  '8f900000-0000-4000-8000-000000000004',
  '00000000-0000-0000-0000-000000000000', 10, false
);

do $$
declare
  v_lines jsonb := jsonb_build_array(jsonb_build_object(
    'product_id', '8f900000-0000-4000-8000-000000000004',
    'quantity', 1,
    'note', '',
    'option_value_ids', '[]'::jsonb
  ));
  v_quote record;
  v_first jsonb;
  v_retry jsonb;
  v_order_id uuid;
  v_payment_id uuid := '8f900000-0000-4000-8000-000000000005';
  v_revision bigint;
begin
  perform set_config(
    'request.jwt.claim.sub',
    '8f900000-0000-4000-8000-000000000001',
    true
  );

  perform orders.replace_customer_cart(
    '8f900000-0000-4000-8000-000000000002',v_lines);
  select revision into v_revision from orders.carts
    where user_id='8f900000-0000-4000-8000-000000000001'
      and branch_id='8f900000-0000-4000-8000-000000000002'
      and status='active';

  select * into v_quote
    from public.quote_checkout(
      '8f900000-0000-4000-8000-000000000002',
      v_lines,
      'pickup',
      null,
      null,
      null
    );
  if v_quote.grand_total is null or v_quote.grand_total <= 0 then
    raise exception 'FAIL: synthetic checkout quote is not payable';
  end if;

  insert into public.moyasar_checkout_intents (
    payment_id, user_id, checkout_payload, checkout_key, amount,
    currency_code, status
  ) values (
    v_payment_id,
    '8f900000-0000-4000-8000-000000000001',
    jsonb_build_object(
      'branch_id', '8f900000-0000-4000-8000-000000000002',
      'lines', v_lines,
      'cart_revision',v_revision,
      'idempotency_key', 'moyasar-finalize-contract-1',
      'fulfillment_type', 'pickup',
      'payment_method_code', 'card'
    ),
    'moyasar-finalize-contract-1',
    v_quote.grand_total,
    v_quote.currency_code,
    'captured'
  );

  execute 'set local role authenticated';
  v_first := public.finalize_moyasar_checkout(v_payment_id, null);
  v_retry := public.finalize_moyasar_checkout(v_payment_id, null);
  execute 'reset role';

  if v_first->>'order_id' is null
     or v_first->>'order_id' is distinct from v_retry->>'order_id' then
    raise exception 'FAIL: repeat finalization did not return the same order';
  end if;
  v_order_id := (v_first->>'order_id')::uuid;

  if (select count(*) from orders.orders
       where user_id = '8f900000-0000-4000-8000-000000000001'
         and idempotency_key = 'moyasar-finalize-contract-1') <> 1 then
    raise exception 'FAIL: finalization did not create exactly one order';
  end if;
  if (select count(*) from payments.payment_transactions
       where provider = 'moyasar'
         and provider_reference = v_payment_id::text
         and order_id = v_order_id
         and status = 'captured') <> 1 then
    raise exception 'FAIL: finalization did not create exactly one captured transaction';
  end if;
  if not exists (
    select 1 from public.moyasar_checkout_intents
     where payment_id = v_payment_id
       and status = 'finalized'
       and order_id = v_order_id
  ) then
    raise exception 'FAIL: payment intent is not finalized against the returned order';
  end if;
  if not exists (
    select 1 from orders.orders
     where id = v_order_id and payment_status = 'paid'
       and grand_total = v_quote.grand_total
  ) then
    raise exception 'FAIL: finalized order is not paid at the quoted total';
  end if;

  raise notice 'PASS: finalization retry preserves one paid order and one captured transaction';
end;
$$;

rollback;
