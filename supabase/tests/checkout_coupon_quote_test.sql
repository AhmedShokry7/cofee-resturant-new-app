-- Rollback-only regression for applying a coupon to a versioned checkout quote.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email, email_confirmed_at)
values (
  '8f910000-0000-4000-8000-000000000001',
  'checkout-coupon-quote@test.local',
  now()
);

insert into identity.profiles (id, full_name, email)
values (
  '8f910000-0000-4000-8000-000000000001',
  'Checkout Coupon Quote Test',
  'checkout-coupon-quote@test.local'
)
on conflict (id) do update
set full_name = excluded.full_name,
    email = excluded.email;

insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active, settings
)
values (
  '8f910000-0000-4000-8000-000000000002',
  '00000000-0000-4000-8000-000000000001',
  'CHECKOUT_COUPON_QUOTE_TEST', 'فرع اختبار الكوبون', 'Coupon Quote Test',
  'TEST ONLY', true, '{}'::jsonb
);

insert into catalog.categories (id, name_ar, name_en, slug)
values (
  '8f910000-0000-4000-8000-000000000003',
  'اختبار فقط', 'Test Only', 'checkout-coupon-quote-test'
);

insert into catalog.products (
  id, category_id, sku, slug, name_ar, name_en, base_price, is_active
)
values (
  '8f910000-0000-4000-8000-000000000004',
  '8f910000-0000-4000-8000-000000000003',
  'CHECKOUT-COUPON-QUOTE-1', 'checkout-coupon-quote-test-product',
  'منتج اختبار الكوبون', 'Coupon Quote Test Product', 10.00, true
);

insert into inventory.branch_stock (
  branch_id, product_id, variant_key, quantity_on_hand, allow_negative
)
values (
  '8f910000-0000-4000-8000-000000000002',
  '8f910000-0000-4000-8000-000000000004',
  '00000000-0000-0000-0000-000000000000', 10, false
);

insert into marketing.coupons (
  code, title_ar, title_en, discount_type, discount_value, is_active
)
values (
  'QUOTE-FIX10', 'خصم اختبار', 'Quote regression coupon',
  'percentage', 10, true
);

do $$
declare
  v_lines jsonb := jsonb_build_array(jsonb_build_object(
    'product_id', '8f910000-0000-4000-8000-000000000004',
    'quantity', 2,
    'note', '',
    'option_value_ids', '[]'::jsonb
  ));
  v_revision bigint;
  v_quote record;
begin
  perform set_config(
    'request.jwt.claim.sub',
    '8f910000-0000-4000-8000-000000000001',
    true
  );

  perform orders.replace_customer_cart(
    '8f910000-0000-4000-8000-000000000002', v_lines
  );
  select revision into strict v_revision
    from orders.carts
   where user_id = '8f910000-0000-4000-8000-000000000001'
     and branch_id = '8f910000-0000-4000-8000-000000000002'
     and status = 'active';

  select * into strict v_quote
    from public.quote_checkout(
      '8f910000-0000-4000-8000-000000000002',
      v_lines,
      'pickup',
      null,
      'QUOTE-FIX10',
      null,
      v_revision
    );

  if v_quote.subtotal <> 20 or v_quote.discount_total <> 2 then
    raise exception
      'FAIL: expected subtotal 20 and coupon discount 2, got % and %',
      v_quote.subtotal, v_quote.discount_total;
  end if;
end;
$$;

select 'PASS: versioned quote applied the coupon discount' as result;
rollback;
