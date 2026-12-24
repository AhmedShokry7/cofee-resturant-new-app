-- Rollback-only regression for applying a coupon to a versioned checkout quote.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email, email_confirmed_at)
values (
  '8f910000-0000-4000-8000-000000000001',
  'checkout-coupon-quote@test.local',
  now()
);

insert into identity.profiles (id, full_name, email, contact_phone)
values (
  '8f910000-0000-4000-8000-000000000001',
  'Checkout Coupon Quote Test',
  'checkout-coupon-quote@test.local',
  '+966500000001'
)
on conflict (id) do update
set full_name = excluded.full_name,
    email = excluded.email,
    contact_phone = excluded.contact_phone;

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
  v_breakdown_count integer;
  v_breakdown_discount numeric;
  v_revision_before_breakdown bigint;
  v_revision_after_breakdown bigint;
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

  -- A quote is a pricing operation, not a cart edit. Reusing the same revision
  -- must work for a second quote and for the coupon request that follows it.
  if v_quote.cart_revision <> v_revision then
    raise exception 'FAIL: unchanged quote advanced cart revision from % to %',
      v_revision, v_quote.cart_revision;
  end if;
  perform public.quote_checkout(
    '8f910000-0000-4000-8000-000000000002', v_lines, 'pickup',
    null, null, null, v_revision);
  if not exists (select 1 from public.validate_coupon_for_cart(
    '8f910000-0000-4000-8000-000000000002', 'QUOTE-FIX10', v_lines, v_revision
  ) v where v.discount = 2 and v.cart_revision = v_revision) then
    raise exception 'FAIL: quote invalidated the following coupon validation';
  end if;
  begin
    perform public.quote_checkout(
      '8f910000-0000-4000-8000-000000000002',
      jsonb_set(v_lines, '{0,quantity}', '1'), 'pickup',
      null, null, null, v_revision);
    raise exception 'FAIL: a quote overwrote different server cart lines';
  exception when sqlstate 'PGRST' then
    if sqlerrm::jsonb->>'code' <> '40001' then raise; end if;
  end;

  select revision into strict v_revision_before_breakdown
    from orders.carts
   where user_id = '8f910000-0000-4000-8000-000000000001'
     and branch_id = '8f910000-0000-4000-8000-000000000002'
     and status = 'active';

  select count(*)::integer, coalesce(sum(discount), 0)
    into v_breakdown_count, v_breakdown_discount
    from public.coupon_line_breakdown(
      '8f910000-0000-4000-8000-000000000002', 'QUOTE-FIX10', v_lines
    );

  if v_breakdown_count <> 1 or v_breakdown_discount <> 2 then
    raise exception
      'FAIL: expected one read-only line breakdown totaling 2, got % rows and %',
      v_breakdown_count, v_breakdown_discount;
  end if;

  select revision into strict v_revision_after_breakdown
    from orders.carts
   where user_id = '8f910000-0000-4000-8000-000000000001'
     and branch_id = '8f910000-0000-4000-8000-000000000002'
     and status = 'active';

  if v_revision_after_breakdown <> v_revision_before_breakdown then
    raise exception
      'FAIL: line breakdown mutated the cart revision from % to %',
      v_revision_before_breakdown, v_revision_after_breakdown;
  end if;
end;
$$;

select 'PASS: versioned quote and read-only coupon breakdown preserve the cart' as result;

-- Full private fixture. The roles below exercise the same RPC grants as the
-- Customer and Admin apps. No service-role payment or provider call is used.
insert into auth.users (id, email, email_confirmed_at)
values ('8f910000-0000-4000-8000-000000000005','coupon-admin@test.local',now());
insert into identity.staff_members (id,user_id,status,full_name,email)
values ('8f910000-0000-4000-8000-000000000006','8f910000-0000-4000-8000-000000000005',
        'active','Coupon Admin','coupon-admin@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '8f910000-0000-4000-8000-000000000006',id,null from identity.roles where code='owner';

insert into core.delivery_zones(id,brand_id,name_ar,name_en,delivery_fee,min_order_amount,
                                center_latitude,center_longitude,radius_km)
values ('8f910000-0000-4000-8000-000000000007','00000000-0000-4000-8000-000000000001',
        'منطقة اختبار','Test Zone',4,12,24.7,46.7,5);
insert into core.delivery_zone_branches(zone_id,branch_id)
values ('8f910000-0000-4000-8000-000000000007','8f910000-0000-4000-8000-000000000002');
insert into identity.customer_addresses(id,user_id,label,details,latitude,longitude)
values ('8f910000-0000-4000-8000-000000000008','8f910000-0000-4000-8000-000000000001',
        'Test','Test delivery address',24.701,46.701),
       ('8f910000-0000-4000-8000-000000000009','8f910000-0000-4000-8000-000000000001',
        'Outside','Outside coverage',25.7,47.7);

insert into catalog.categories(id,name_ar,name_en,slug)
values ('8f910000-0000-4000-8000-000000000010','فئة أخرى','Other','checkout-coupon-other');
insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,base_price,is_active)
values ('8f910000-0000-4000-8000-000000000011','8f910000-0000-4000-8000-000000000010',
        'QUOTE-OTHER','quote-other','منتج آخر','Other',5,true);
insert into inventory.branch_stock(branch_id,product_id,variant_key,quantity_on_hand,allow_negative)
values ('8f910000-0000-4000-8000-000000000002','8f910000-0000-4000-8000-000000000011',
        '00000000-0000-0000-0000-000000000000',10,false);

insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings)
values ('8f910000-0000-4000-8000-000000000012','00000000-0000-4000-8000-000000000001',
        'QUOTE_OTHER_BRANCH','فرع آخر','Other Branch','Other',true,'{}'::jsonb);
insert into catalog.branch_product_pricing(branch_id,product_id,price_override,is_available)
values ('8f910000-0000-4000-8000-000000000012','8f910000-0000-4000-8000-000000000004',15,true);
insert into inventory.branch_stock(branch_id,product_id,variant_key,quantity_on_hand,allow_negative)
values ('8f910000-0000-4000-8000-000000000012','8f910000-0000-4000-8000-000000000004',
        '00000000-0000-0000-0000-000000000000',10,false);
insert into catalog.bundles(id,name_ar,name_en,bundle_price,is_active)
values ('8f910000-0000-4000-8000-000000000013','باقة اختبار','Fixture bundle',12,true);
insert into catalog.bundle_items(bundle_id,product_id,quantity,sort_order)
values ('8f910000-0000-4000-8000-000000000013','8f910000-0000-4000-8000-000000000004',1,0),
       ('8f910000-0000-4000-8000-000000000013','8f910000-0000-4000-8000-000000000011',1,1);

-- Use a deterministic VAT fixture. Only this transaction sees these settings.
update core.brands set tax_rate=15,tax_included=false,delivery_fee_taxable=true
 where id='00000000-0000-4000-8000-000000000001';
select set_config('request.jwt.claim.role','authenticated',true);
select set_config('request.jwt.claim.sub','8f910000-0000-4000-8000-000000000005',true);
set local role authenticated;
do $$
declare
  draft jsonb := '{"code":"  q-fixed  ","title_ar":"خصم ثابت","title_en":"Fixed",
    "discount_type":"fixed_amount","discount_value":3,"usage_limit":1,"per_user_limit":1,
    "applies_to":"product","product_ids":["8f910000-0000-4000-8000-000000000004"]}';
  result jsonb;
  coupon uuid;
begin
  result := public.admin_save_coupon(draft);
  if result->'created' is distinct from 'true'::jsonb then raise exception 'create coupon failed %',result; end if;
  coupon := (result->>'id')::uuid;
  if public.admin_save_coupon(draft)->>'reason' is distinct from 'duplicate_code' then
    raise exception 'normalized duplicate accepted';
  end if;
  result := public.admin_save_coupon(draft || jsonb_build_object('id',coupon,'discount_value',6));
  if result->'created' is distinct from 'false'::jsonb or (result->>'id')::uuid is distinct from coupon then
    raise exception 'coupon edit failed %',result;
  end if;
  if public.admin_set_coupon_active(coupon,false)->'ok' is distinct from 'true'::jsonb then
    raise exception 'coupon pause failed';
  end if;
  perform set_config('test.fixed_coupon',coupon::text,true);
  perform set_config('test.metrics',public.admin_coupon_metrics()::text,true);
  result := public.admin_save_coupon('{"code":"Q-PCT","title_ar":"خصم","title_en":"Percent",
    "discount_type":"percentage","discount_value":10,"max_discount":2.5,"min_order_amount":10,
    "applies_to":"category","category_ids":["8f910000-0000-4000-8000-000000000003"]}'::jsonb);
  if result->'created' is distinct from 'true'::jsonb then raise exception 'category create failed %',result; end if;
end $$;

select set_config('request.jwt.claim.sub','8f910000-0000-4000-8000-000000000001',true);
do $$
declare
  branch constant uuid := '8f910000-0000-4000-8000-000000000002';
  cart record;
  result record;
begin
  select * into strict cart from public.get_my_cart_snapshot(branch);
  select * into strict result from public.validate_coupon_for_cart(branch,'q-fixed',cart.lines,cart.revision);
  if result.reason_code is distinct from 'not_found' or result.discount is distinct from 0 then
    raise exception 'disabled coupon approved';
  end if;
  begin
    perform public.admin_set_coupon_active(current_setting('test.fixed_coupon')::uuid,true);
    raise exception 'unprivileged user reactivated coupon';
  exception when insufficient_privilege then null;
  end;
end $$;
select set_config('request.jwt.claim.sub','8f910000-0000-4000-8000-000000000005',true);
do $$
begin
  if public.admin_set_coupon_active(current_setting('test.fixed_coupon')::uuid,true)->'ok' is distinct from 'true'::jsonb then
    raise exception 'coupon reactivation failed';
  end if;
end $$;
select set_config('request.jwt.claim.sub','8f910000-0000-4000-8000-000000000001',true);
reset role;


insert into marketing.coupons(code,title_ar,title_en,discount_type,discount_value,starts_at,ends_at)
values ('Q-EXPIRED','منتهي','Expired','percentage',10,null,now()-interval '1 second'),
       ('Q-END','انتهى','At end','percentage',10,null,now()),
       ('Q-FUTURE','لاحق','Future','percentage',10,now()+interval '1 day',null);

set local role authenticated;
do $$
declare
  branch constant uuid := '8f910000-0000-4000-8000-000000000002';
  other_branch constant uuid := '8f910000-0000-4000-8000-000000000012';
  zone constant uuid := '8f910000-0000-4000-8000-000000000007';
  address_id constant uuid := '8f910000-0000-4000-8000-000000000008';
  first_line constant jsonb := '{"product_id":"8f910000-0000-4000-8000-000000000004","quantity":1,"unit_price":0.01,"line_total":0.01}';
  second_line constant jsonb := '{"product_id":"8f910000-0000-4000-8000-000000000011","quantity":1}';
  bundle constant jsonb := '{"bundle_id":"8f910000-0000-4000-8000-000000000013"}';
  cart record;
  result record;
  code_to_test text;
begin
  select * into strict cart from public.get_my_cart_snapshot(branch);
  foreach code_to_test in array array['Q-EXPIRED','Q-FUTURE','Q-END'] loop
    select * into strict result from public.validate_coupon_for_cart(branch,code_to_test,cart.lines,cart.revision);
    if result.reason_code is distinct from 'expired' or result.discount is distinct from 0 then
      raise exception 'FAIL: out-of-window coupon approved %',code_to_test;
    end if;
  end loop;
  select * into strict result from public.validate_coupon_for_cart(branch,' q-pct ',cart.lines,cart.revision);
  if result.discount is distinct from 2 or result.code is distinct from 'Q-PCT' then
    raise exception 'FAIL: category approval or normalization %',result;
  end if;
  select * into strict cart from public.replace_cart_versioned(
    branch,jsonb_build_array(first_line,second_line),cart.revision,gen_random_uuid());
  select * into strict result from public.validate_coupon_for_cart(
    branch,'Q-PCT',jsonb_build_array(second_line,first_line),cart.revision);
  if result.discount is distinct from 1 or result.cart_subtotal is distinct from 15 then
    raise exception 'FAIL: price manipulation or category scope after quantity change %',result;
  end if;
  begin
    perform public.validate_coupon_for_cart(branch,'Q-PCT',jsonb_build_array(first_line,first_line),cart.revision);
    raise exception 'FAIL: duplicated input line concealed a different cart line';
  exception when sqlstate 'PGRST' then
    if sqlerrm::jsonb->>'code' <> '40001' then raise; end if;
  end;
  select * into strict cart from public.replace_cart_versioned(
    branch,jsonb_build_array(second_line),cart.revision,gen_random_uuid());
  select * into strict result from public.validate_coupon_for_cart(branch,'Q-PCT',cart.lines,cart.revision);
  if result.reason_code is distinct from 'min_order_not_met' or result.discount is distinct from 0 then
    raise exception 'FAIL: minimum bypassed by removal %',result;
  end if;
  select * into strict result from public.validate_coupon_for_cart(branch,'Q-FIXED',cart.lines,cart.revision);
  if result.reason_code is distinct from 'scope_product_no_match' or result.discount is distinct from 0 then
    raise exception 'FAIL: product restriction bypassed by removal %',result;
  end if;
  begin
    perform public.quote_checkout(branch,cart.lines,'delivery',zone,null,address_id,cart.revision);
    raise exception 'FAIL: delivery minimum bypassed';
  exception when check_violation then
    if sqlerrm not like '%below delivery minimum%' then raise; end if;
  end;
  select * into strict cart from public.replace_cart_versioned(
    other_branch,jsonb_build_array(first_line || '{"quantity":2}'::jsonb),0,gen_random_uuid());
  select * into strict result from public.validate_coupon_for_cart(other_branch,'Q-PCT',cart.lines,cart.revision);
  if result.discount is distinct from 2.50 or result.cart_subtotal is distinct from 30 then
    raise exception 'FAIL: branch price override or percentage cap %',result;
  end if;
  select * into strict cart from public.get_my_cart_snapshot(branch);
  select * into strict cart from public.replace_cart_versioned(
    branch,jsonb_build_array(first_line || bundle,second_line || bundle),cart.revision,gen_random_uuid());
  select * into strict result from public.quote_checkout(branch,cart.lines,'pickup',null,'Q-PCT',null,cart.revision);
  if result.subtotal is distinct from 12 or result.discount_total is distinct from 0.80
     or result.product_discount_total is distinct from 0 or result.grand_total is distinct from 12.88 then
    raise exception 'FAIL: bundle allocation or coupon %',result;
  end if;
  select * into strict cart from public.replace_cart_versioned(
    branch,jsonb_build_array(first_line),result.cart_revision,gen_random_uuid());
end $$;
reset role;


-- The catalogue changes after the cart is persisted. A validation must not
-- approve a stale amount for a cart that has not been quoted again.
update catalog.products set discount_percentage=20 where id='8f910000-0000-4000-8000-000000000004';
set local role authenticated;
do $$
declare
  branch constant uuid := '8f910000-0000-4000-8000-000000000002';
  cart record;
  result record;
begin
  select * into strict cart from public.get_my_cart_snapshot(branch);
  begin
    select * into strict result from public.validate_coupon_for_cart(branch,'Q-PCT',cart.lines,cart.revision);
    raise exception 'FAIL: stale coupon validation accepted after promotion %',result;
  exception when sqlstate 'PGRST' then
    if sqlerrm::jsonb->>'code' <> '40001'
       or sqlerrm::jsonb->>'message' <> 'cart_revision_conflict' then raise; end if;
  end;
end $$;
reset role;


-- A two-item delivery uses 2 x 8 after the promotion; a 6 coupon plus
-- taxable delivery of 4 leaves a VAT base of 14 and exactly 16.10 due.
set local role authenticated;
do $$
declare
  branch constant uuid := '8f910000-0000-4000-8000-000000000002';
  zone constant uuid := '8f910000-0000-4000-8000-000000000007';
  address_id constant uuid := '8f910000-0000-4000-8000-000000000008';
  outside_id constant uuid := '8f910000-0000-4000-8000-000000000009';
  lines constant jsonb := '[{"product_id":"8f910000-0000-4000-8000-000000000004","quantity":2,"unit_price":0.01,"line_total":0.02}]';
  cart record;
  approved record;
  pickup record;
  delivery record;
  placed record;
  retry record;
begin
  select * into strict cart from public.get_my_cart_snapshot(branch);
  select * into strict cart from public.replace_cart_versioned(branch,lines,cart.revision,gen_random_uuid());
  select * into strict approved from public.validate_coupon_for_cart(branch,'q-fixed',lines,cart.revision);
  if approved.discount is distinct from 6 or approved.cart_subtotal is distinct from 16
     or approved.cart_revision is distinct from cart.revision then
    raise exception 'FAIL: fixed discount on promoted product %',approved;
  end if;
  select * into strict pickup from public.quote_checkout(branch,lines,'pickup',null,'Q-FIXED',null,cart.revision);
  if pickup.grand_total is distinct from 11.50 or pickup.delivery_fee is distinct from 0
     or pickup.tax_total is distinct from 1.50 or pickup.discount_total is distinct from approved.discount then
    raise exception 'FAIL: pickup quote %',pickup;
  end if;
  begin
    perform public.quote_checkout(branch,lines,'delivery',zone,'Q-FIXED',outside_id,pickup.cart_revision);
    raise exception 'FAIL: wrong delivery zone accepted';
  exception when check_violation then
    if sqlerrm not like '%outside selected zone%' then raise; end if;
  end;
  select * into strict delivery from public.quote_checkout(
    branch,lines,'delivery',zone,'Q-FIXED',address_id,pickup.cart_revision);
  if delivery.grand_total is distinct from 16.10 or delivery.delivery_fee is distinct from 4
     or delivery.tax_total is distinct from 2.10 or delivery.discount_total is distinct from approved.discount
     or delivery.subtotal is distinct from 16 or delivery.product_discount_total is distinct from 4 then
    raise exception 'FAIL: delivery quote %',delivery;
  end if;
  begin
    perform public.place_order_with_quote(branch,lines,'q-tamper','delivery',
      0.01,zone,'Q-FIXED',null,address_id,null,delivery.cart_revision,'cash');
    raise exception 'FAIL: client total accepted';
  exception when sqlstate 'PGRST' then
    if sqlerrm::jsonb->>'code' <> '40001'
       or sqlerrm::jsonb->>'message' not like '%checkout total changed%' then raise; end if;
  end;
  select * into strict cart from public.get_my_cart_snapshot(branch);
  if cart.revision is distinct from delivery.cart_revision or jsonb_array_length(cart.lines)<>1 then
    raise exception 'FAIL: failed checkout changed the cart';
  end if;
  select * into strict placed from public.place_order_with_quote(branch,lines,'q-delivery','delivery',
    delivery.grand_total,zone,'Q-FIXED',null,address_id,null,delivery.cart_revision,'cash');
  select * into strict retry from public.place_order_with_quote(branch,lines,'q-delivery','delivery',
    delivery.grand_total,zone,'Q-FIXED',null,address_id,null,delivery.cart_revision,'cash');
  if retry.order_id is distinct from placed.order_id or retry.reused_existing_order is not true
     or placed.grand_total is distinct from delivery.grand_total
     or placed.tax_total is distinct from delivery.tax_total
     or placed.delivery_fee is distinct from delivery.delivery_fee
     or placed.discount_total is distinct from approved.discount
     or placed.product_discount_total is distinct from delivery.product_discount_total
     or placed.points_earned is distinct from 10 then
    raise exception 'FAIL: confirmed delivery differs from quote % / %',placed,retry;
  end if;
  select * into strict cart from public.get_my_cart_snapshot(branch);
  select * into strict cart from public.replace_cart_versioned(branch,lines,cart.revision,gen_random_uuid());
  select * into strict approved from public.validate_coupon_for_cart(branch,'Q-FIXED',lines,cart.revision);
  if approved.reason_code is distinct from 'fully_used' or approved.discount is distinct from 0 then
    raise exception 'FAIL: global usage limit bypassed %',approved;
  end if;
end $$;
reset role;
do $$
declare
  saved orders.orders%rowtype;
begin
  select * into strict saved from orders.orders where idempotency_key='q-delivery';
  if saved.grand_total is distinct from 16.10 or saved.payment_status is distinct from 'unpaid'
     or saved.delivery_address_snapshot is null or saved.vat_amount is distinct from 2.10
     or saved.taxable_base is distinct from 14 or saved.loyalty_points_earned is distinct from 10
     or (select count(*) from marketing.coupon_redemptions where order_id=saved.id and amount=6)<>1
     or (select sum(discount_total) from orders.order_items where order_id=saved.id) is distinct from 6
     or (select sum(points) from loyalty.loyalty_transactions where reference_id=saved.id) is distinct from 10
     or exists (select 1 from orders.orders where idempotency_key='q-tamper') then
    raise exception 'FAIL: persisted order, redemption, loyalty, VAT or address mismatch';
  end if;
end $$;


-- Exercise included VAT separately. The quote displays VAT, while the order
-- records the added tax and embedded VAT in separate fields.
update core.brands set tax_included=true,delivery_fee_taxable=false
 where id='00000000-0000-4000-8000-000000000001';
set local role authenticated;
do $$
declare
  branch constant uuid := '8f910000-0000-4000-8000-000000000002';
  product constant uuid := '8f910000-0000-4000-8000-000000000004';
  cart record;
  quote record;
  placed record;
  approval record;
begin
  select * into strict cart from public.get_my_cart_snapshot(branch);
  select * into strict quote from public.quote_checkout(branch,cart.lines,'pickup',null,'Q-PCT',null,cart.revision);
  if quote.discount_total is distinct from 1.60 or quote.grand_total is distinct from 14.40
     or quote.tax_total is distinct from 1.88 then
    raise exception 'FAIL: included VAT or promotion %',quote;
  end if;
  execute 'reset role';
  update catalog.products set base_price=12 where id=product;
  execute 'set local role authenticated';
  begin
    perform public.place_order_with_quote(branch,cart.lines,'q-new-price','pickup',
      quote.grand_total,null,'Q-PCT',null,null,null,quote.cart_revision,'cash');
    raise exception 'FAIL: old price used';
  exception when sqlstate 'PGRST' then
    if sqlerrm::jsonb->>'code' <> '40001'
       or sqlerrm::jsonb->>'message' not like '%checkout total changed%' then raise; end if;
  end;
  execute 'reset role';
  update catalog.products set base_price=10,is_active=false where id=product;
  execute 'set local role authenticated';
  begin
    perform public.place_order_with_quote(branch,cart.lines,'q-inactive','pickup',
      quote.grand_total,null,'Q-PCT',null,null,null,quote.cart_revision,'cash');
    raise exception 'FAIL: inactive product was sold';
  exception when check_violation then
    if sqlerrm not like '%not available%' then raise; end if;
  end;
  execute 'reset role';
  update catalog.products set is_active=true where id=product;
  execute 'set local role authenticated';
  select * into strict placed from public.place_order_with_quote(branch,cart.lines,'q-pickup','pickup',
    quote.grand_total,null,'Q-PCT',null,null,null,quote.cart_revision,'cash');
  if placed.grand_total is distinct from quote.grand_total or placed.discount_total is distinct from quote.discount_total
     or placed.tax_total is distinct from 0 or placed.points_earned is distinct from 14 then
    raise exception 'FAIL: pickup payment or points %',placed;
  end if;
  select * into strict cart from public.replace_cart_versioned(
    branch,cart.lines,(select revision from public.get_my_cart_snapshot(branch)),gen_random_uuid());
  select * into strict approval from public.validate_coupon_for_cart(branch,'Q-PCT',cart.lines,cart.revision);
  if approval.reason_code is distinct from 'user_limit_reached' or approval.discount is distinct from 0 then
    raise exception 'FAIL: per-customer limit bypassed %',approval;
  end if;
end $$;
reset role;
do $$
begin
  if not exists (select 1 from orders.orders o join marketing.coupon_redemptions r on r.order_id=o.id
      where o.idempotency_key='q-pickup' and o.grand_total=14.40 and o.tax_total=0 and o.vat_amount=1.88
        and o.delivery_fee=0 and o.discount_total=r.amount and r.amount=1.60 and o.payment_status='unpaid')
     or exists (select 1 from orders.orders where idempotency_key in ('q-new-price','q-inactive')) then
    raise exception 'FAIL: inconsistent pickup records or failed checkout persisted';
  end if;
end $$;

select set_config('request.jwt.claim.sub','8f910000-0000-4000-8000-000000000005',true);
set local role authenticated;
do $$
declare
  before_metrics jsonb := current_setting('test.metrics')::jsonb;
  metrics jsonb := public.admin_coupon_metrics();
  coupon jsonb;
  delivery jsonb;
begin
  if (metrics->>'redemptions')::int - (before_metrics->>'redemptions')::int is distinct from 2
     or (metrics->>'discount_given')::numeric - (before_metrics->>'discount_given')::numeric is distinct from 7.60 then
    raise exception 'FAIL: incorrect coupon report %',metrics;
  end if;
  select value into strict coupon from jsonb_array_elements(public.admin_coupons()) where value->>'code'='Q-FIXED';
  if (coupon->>'discount_given')::numeric is distinct from 6 or (coupon->>'redemptions_count')::int is distinct from 1
     or (coupon->>'unique_customers')::int is distinct from 1
     or public.admin_delete_coupon((coupon->>'id')::uuid)->>'reason' is distinct from 'has_redemptions' then
    raise exception 'FAIL: redeemed coupon history missing or deletable';
  end if;
  select value into strict delivery from jsonb_array_elements(public.admin_orders())
   where value->>'user_id'='8f910000-0000-4000-8000-000000000001' and value->>'fulfillment_type'='delivery';
  if (delivery->>'grand_total')::numeric is distinct from 16.10 or (delivery->>'discount_total')::numeric is distinct from 6
     or (delivery->>'delivery_fee')::numeric is distinct from 4 or (delivery->>'tax_total')::numeric is distinct from 2.10
     or (delivery->>'product_discount_total')::numeric is distinct from 4
     or (delivery->'items'->0->>'quantity')::int is distinct from 2 or delivery->>'payment_status' is distinct from 'unpaid'
     or delivery->>'branch_id' is distinct from '8f910000-0000-4000-8000-000000000002' then
    raise exception 'FAIL: Admin projection disagrees with delivery order';
  end if;
end $$;
reset role;
select 'PASS: authenticated coupon lifecycle, VAT, pricing, delivery, pickup and Admin reports' as result;

rollback;
