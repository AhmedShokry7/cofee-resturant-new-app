-- Isolated/rollback-only regression for NULL automatic bundle prices.
\set ON_ERROR_STOP on
begin;

insert into auth.users(id,email,email_confirmed_at) values
 ('afc00000-0000-4000-8000-000000000001','automatic-bundle@test.local',now());
insert into identity.profiles(id,full_name,email,contact_phone) values
 ('afc00000-0000-4000-8000-000000000001','Automatic bundle test',
  'automatic-bundle@test.local','+966500000001')
 on conflict(id) do update set contact_phone=excluded.contact_phone;
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active) values
 ('afc00000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001',
  'AUTO_BUNDLE_TEST','اختبار','Automatic bundle test','TEST ONLY',true);
insert into catalog.categories(id,name_ar,name_en,slug) values
 ('afc00000-0000-4000-8000-000000000003','اختبار','Test','automatic-bundle-test');
insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,base_price,is_active) values
 ('afc00000-0000-4000-8000-000000000004','afc00000-0000-4000-8000-000000000003',
  'AUTO-BUNDLE-A','automatic-bundle-a','أ','A',23,true),
 ('afc00000-0000-4000-8000-000000000005','afc00000-0000-4000-8000-000000000003',
  'AUTO-BUNDLE-B','automatic-bundle-b','ب','B',23,true),
 ('afc00000-0000-4000-8000-000000000006','afc00000-0000-4000-8000-000000000003',
  'AUTO-BUNDLE-C','automatic-bundle-c','ج','C',20,true);
insert into inventory.branch_stock(branch_id,product_id,variant_key,quantity_on_hand,allow_negative)
 select 'afc00000-0000-4000-8000-000000000002',p.id,
  '00000000-0000-0000-0000-000000000000',100,false
 from catalog.products p where p.id in
  ('afc00000-0000-4000-8000-000000000004','afc00000-0000-4000-8000-000000000005',
   'afc00000-0000-4000-8000-000000000006');
insert into catalog.bundles(id,name_ar,name_en,bundle_price,is_active) values
 ('afc00000-0000-4000-8000-000000000007','آلي','Automatic',null,true),
 ('afc00000-0000-4000-8000-000000000008','محدد','Explicit',35,true),
 ('afc00000-0000-4000-8000-000000000009','متوقف','Inactive',null,false);
insert into catalog.bundle_items(bundle_id,product_id,quantity,allow_options,sort_order)
 select b.id,p.id,1,false,row_number() over(partition by b.id order by p.id)::integer
 from catalog.bundles b cross join catalog.products p
 where b.id in ('afc00000-0000-4000-8000-000000000007',
  'afc00000-0000-4000-8000-000000000008','afc00000-0000-4000-8000-000000000009')
 and p.id in ('afc00000-0000-4000-8000-000000000004','afc00000-0000-4000-8000-000000000005');
insert into marketing.coupons(code,title_ar,title_en,discount_type,discount_value,is_active)
 values('AUTO-BUNDLE-10','اختبار','Test','percentage',10,true);
update core.brands set tax_included=true,tax_rate=15;
select set_config('request.jwt.claim.sub','afc00000-0000-4000-8000-000000000001',true);

create function pg_temp.expect_rejected(statement text) returns void language plpgsql as $$
begin
  begin
    execute statement;
    raise exception 'FAIL: invalid bundle request accepted';
  exception when check_violation or no_data_found then null;
  end;
end;
$$;

do $$
declare
  branch constant uuid := 'afc00000-0000-4000-8000-000000000002';
  bundle constant uuid := 'afc00000-0000-4000-8000-000000000007';
  op constant uuid := 'afc00000-0000-4000-8000-000000000010';
  lines jsonb := '[
    {"product_id":"afc00000-0000-4000-8000-000000000004","quantity":1,"note":"","option_value_ids":[]},
    {"product_id":"afc00000-0000-4000-8000-000000000004","quantity":1,"note":"","option_value_ids":[],"bundle_id":"afc00000-0000-4000-8000-000000000007"},
    {"product_id":"afc00000-0000-4000-8000-000000000005","quantity":1,"note":"","option_value_ids":[],"bundle_id":"afc00000-0000-4000-8000-000000000007"}
  ]';
  snapshot record;
  quote record;
  coupon record;
  saved_revision bigint;
  total numeric;
begin
  select * into strict snapshot from public.replace_cart_versioned(branch,lines,0,op);
  saved_revision := snapshot.revision;
  select sum(ci.line_total) into total from orders.cart_items ci where ci.cart_id=snapshot.cart_id;
  if total<>69 then raise exception 'FAIL: automatic bundle+standalone expected 69, got %',total; end if;
  perform orders.reprice_cart(snapshot.cart_id,true);
  select sum(ci.line_total) into total from orders.cart_items ci where ci.cart_id=snapshot.cart_id;
  if total<>69 then raise exception 'FAIL: repricing changed automatic bundle total: %',total; end if;
  -- Same operation after an unknown network result must not add quantities again.
  select * into strict snapshot from public.replace_cart_versioned(branch,lines,0,op);
  if snapshot.revision<>saved_revision then raise exception 'FAIL: receipt replay changed revision'; end if;
  if (select count(*) from orders.cart_mutation_receipts where operation_id=op)<>1 then
    raise exception 'FAIL: expected one durable receipt'; end if;
  select * into strict quote from public.quote_checkout(branch,lines,'pickup',null,null,null,snapshot.revision);
  if quote.subtotal<>69 or quote.grand_total<>69 then
    raise exception 'FAIL: automatic bundle quote is % / %',quote.subtotal,quote.grand_total; end if;
  select c.revision into saved_revision from orders.carts c where c.id=snapshot.cart_id;
  select * into strict coupon from public.validate_coupon_for_cart(branch,'AUTO-BUNDLE-10',lines,saved_revision);
  if coupon.reason_code<>'applied' or coupon.discount<>6.9 or coupon.cart_subtotal<>69 then
    raise exception 'FAIL: automatic bundle coupon is % / %',coupon.reason_code,coupon.discount; end if;
  -- Explicit configured bundle prices continue to override the component sum.
  lines := replace(lines::text,bundle::text,'afc00000-0000-4000-8000-000000000008')::jsonb;
  perform orders.replace_customer_cart(branch,lines);
  select sum(ci.line_total) into total from orders.cart_items ci where ci.cart_id=snapshot.cart_id;
  if total<>58 then raise exception 'FAIL: explicit bundle+standalone expected 58, got %',total; end if;
  -- Multiple complete automatic instances are priced once per instance.
  lines := replace(lines::text,'afc00000-0000-4000-8000-000000000008',bundle::text)::jsonb;
  lines := jsonb_set(jsonb_set(lines,'{1,quantity}','2'),'{2,quantity}','2');
  perform orders.replace_customer_cart(branch,lines);
  perform orders.reprice_cart(snapshot.cart_id,true);
  select sum(ci.line_total) into total from orders.cart_items ci where ci.cart_id=snapshot.cart_id;
  if total<>115 then raise exception 'FAIL: two automatic bundles+standalone expected 115, got %',total; end if;
  -- Automatic prices and component attribution follow the selected branch.
  insert into catalog.branch_product_pricing(branch_id,product_id,price_override)
    values(branch,'afc00000-0000-4000-8000-000000000004',18)
    on conflict(branch_id,product_id) do update set price_override=excluded.price_override;
  perform orders.reprice_cart(snapshot.cart_id,true);
  select sum(ci.line_total) into total from orders.cart_items ci where ci.cart_id=snapshot.cart_id;
  if total<>100 then raise exception 'FAIL: branch-priced automatic total expected 100, got %',total; end if;
  if exists(select 1 from orders.cart_items ci where ci.cart_id=snapshot.cart_id
      and ci.bundle_id=bundle and ci.product_id='afc00000-0000-4000-8000-000000000004'
      and ci.unit_price<>18) then
    raise exception 'FAIL: automatic component attribution ignored branch price'; end if;
  -- The patch retains existing availability, membership and completeness guards.
  perform pg_temp.expect_rejected(format('select * from orders.upsert_cart_item(%L,%L,1,'''',''{}'',%L)',
    branch,'afc00000-0000-4000-8000-000000000006',bundle));
  perform pg_temp.expect_rejected(format('select * from orders.upsert_cart_item(%L,%L,1,'''',''{}'',%L)',
    branch,'afc00000-0000-4000-8000-000000000004','afc00000-0000-4000-8000-000000000009'));
  update orders.cart_items set quantity=1,line_total=round(unit_price,2)
    where cart_id=snapshot.cart_id and bundle_id=bundle
    and product_id='afc00000-0000-4000-8000-000000000004';
  perform pg_temp.expect_rejected(format('select orders.reprice_cart(%L,true)',snapshot.cart_id));
  if exists(select 1 from orders.orders where user_id='afc00000-0000-4000-8000-000000000001') then
    raise exception 'FAIL: cart/quote/coupon test created an order'; end if;
end;
$$;

select 'PASS: automatic/explicit bundle cart pricing, receipt replay, quote, coupon and guards' as result;
rollback;
