-- Synthetic transaction only. Never run acceptance fixtures against Production.
\set ON_ERROR_STOP on
begin;
create function pg_temp.check_ok(ok boolean, message text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'Assertion: %',message; end if; end $$;
create function pg_temp.denied(command text, codes text[]) returns void language plpgsql as $$
begin
 begin execute command; exception when others then
  if sqlstate=any(codes) then return; end if; raise;
 end;
 raise exception 'Unexpected acceptance: %',command;
end $$;

insert into auth.users(id,email) values
 ('b0240000-0000-4000-8000-000000000001','pickup-owner@example.invalid'),
 ('b0240000-0000-4000-8000-000000000002','pickup-other@example.invalid'),
 ('b0240000-0000-4000-8000-000000000003','pickup-staff@example.invalid'),
 ('b0240000-0000-4000-8000-000000000004','pickup-foreign-staff@example.invalid');
insert into core.branches(id,brand_id,code,name_ar,name_en,address,time_zone) values
 ('b0240000-0000-4000-8000-000000000101','00000000-0000-4000-8000-000000000001','PICKUP24-A','فرع أ','Pickup A','Synthetic','Pacific/Kiritimati'),
 ('b0240000-0000-4000-8000-000000000102','00000000-0000-4000-8000-000000000001','PICKUP24-B','فرع ب','Pickup B','Synthetic','Pacific/Honolulu');
insert into identity.staff_members(id,user_id,status,full_name,email) values
 ('b0240000-0000-4000-8000-000000000201','b0240000-0000-4000-8000-000000000003','active','Pickup staff','pickup-staff@example.invalid'),
 ('b0240000-0000-4000-8000-000000000202','b0240000-0000-4000-8000-000000000004','active','Other branch','pickup-foreign-staff@example.invalid');
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select 'b0240000-0000-4000-8000-000000000201',id,'b0240000-0000-4000-8000-000000000101' from identity.roles where code='branch_manager';
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select 'b0240000-0000-4000-8000-000000000202',id,'b0240000-0000-4000-8000-000000000102' from identity.roles where code='branch_manager';
insert into catalog.categories(id,slug,name_ar,name_en,is_active)
 values('b0240000-0000-4000-8000-000000000301','pickup24','اختبار','Pickup test',true);
insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,base_price,is_active) values
 ('b0240000-0000-4000-8000-000000000401','b0240000-0000-4000-8000-000000000301','PICKUP24-1','pickup24-1','منتج ١','Drink one',20,true),
 ('b0240000-0000-4000-8000-000000000402','b0240000-0000-4000-8000-000000000301','PICKUP24-2','pickup24-2','منتج ٢','Drink two',30,true),
 ('b0240000-0000-4000-8000-000000000403','b0240000-0000-4000-8000-000000000301','PICKUP24-3','pickup24-3','خارج الباقة','Not included',40,true);
insert into subscriptions.plans(id,code,name_ar,name_en,price,cups_per_cycle,all_branches,product_scope)
 values('b0240000-0000-4000-8000-000000000501','PICKUP24','باقة اختبار','Pickup test plan',100,5,false,'selected');
insert into subscriptions.plan_branches(plan_id,branch_id)
 values('b0240000-0000-4000-8000-000000000501','b0240000-0000-4000-8000-000000000101');
insert into subscriptions.plan_products(plan_id,product_id) values
 ('b0240000-0000-4000-8000-000000000501','b0240000-0000-4000-8000-000000000401'),
 ('b0240000-0000-4000-8000-000000000501','b0240000-0000-4000-8000-000000000402');
insert into subscriptions.subscriptions(id,user_id,plan_id,status,starts_at,ends_at,cups_entitled,idempotency_key) values
 ('b0240000-0000-4000-8000-000000000601','b0240000-0000-4000-8000-000000000001','b0240000-0000-4000-8000-000000000501','active',now()-interval '1 day',now()+interval '30 days',5,'pickup24-sub'),
 ('b0240000-0000-4000-8000-000000000602','b0240000-0000-4000-8000-000000000002','b0240000-0000-4000-8000-000000000501','active',now()-interval '1 day',now()+interval '30 days',5,'pickup24-other');
create temp table before_finance as select
 (select count(*) from orders.orders) orders,
 (select count(*) from payments.payment_transactions) payments,
 (select count(*) from subscriptions.subscription_usage) usage,
 (select count(*) from inventory.stock_movements) stock;
create temp table pickup_subscription_qr(code text not null);

-- Owner branch/product eligibility, authoritative date, and immutable replay.
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000001',true);
set local role authenticated;
select pg_temp.check_ok((select count(*)=1 from public.subscription_pickup_branches('b0240000-0000-4000-8000-000000000601')),'eligible branch');
select pg_temp.check_ok((select count(*)=2 from public.subscription_pickup_products('b0240000-0000-4000-8000-000000000601','b0240000-0000-4000-8000-000000000101')),'included products');
select pg_temp.check_ok(not exists(select 1 from public.subscription_pickup_branches('b0240000-0000-4000-8000-000000000602')),'foreign subscription');
do $$ declare response jsonb; replay jsonb; command text; item jsonb; qr_token text; today date:=(now() at time zone 'Pacific/Kiritimati')::date; begin
 response:=public.place_subscription_pickup_request('b0240000-0000-4000-8000-000000000601','b0240000-0000-4000-8000-000000000101',
  '[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1},{"product_id":"b0240000-0000-4000-8000-000000000402","quantity":2}]','pickup24-main',today,'Less ice');
 perform pg_temp.check_ok(response->>'status'='pending' and (response->>'quantity')::int=3 and (response->>'remaining_cups')::int=2 and (response->>'cups_reserved')::int=3,'reservation response');
 perform pg_temp.check_ok(length(response->>'pickup_code')=8 and (response->>'pickup_date')::date=today,'owner code and branch date');
 qr_token:=public.generate_subscription_qr('b0240000-0000-4000-8000-000000000601');
 insert into pickup_subscription_qr values(public.subscription_qr_numeric_code(qr_token));
 replay:=public.place_subscription_pickup_request('b0240000-0000-4000-8000-000000000601','b0240000-0000-4000-8000-000000000101',
  '[{"quantity":2,"product_id":"b0240000-0000-4000-8000-000000000402"},{"quantity":1,"product_id":"b0240000-0000-4000-8000-000000000401"}]','pickup24-main',today,' Less ice ');
 perform pg_temp.check_ok(replay->>'id'=response->>'id','canonical replay');
 command:=format('select public.place_subscription_pickup_request(%L,%L,%%L,%%L,%%L,%%L)','b0240000-0000-4000-8000-000000000601','b0240000-0000-4000-8000-000000000101');
 perform pg_temp.denied(format(command,'[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1}]','pickup24-main',today,'Less ice'),array['40001']);
 for item in select value from jsonb_array_elements('[[],[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":0}],[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1.5}],[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1},{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1}],[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1,"price":0}]]') loop
  perform pg_temp.denied(format(command,item,'pickup24-bad',today,''),array['22023']);
 end loop;
 perform pg_temp.denied(format(command,'[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1}]','pickup24-tomorrow',today+1,''),array['22023']);
 perform pg_temp.denied(format(command,'[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":1}]','pickup24-longnote',today,repeat('x',501)),array['22023']);
 perform pg_temp.denied(format(command,'[{"product_id":"b0240000-0000-4000-8000-000000000403","quantity":1}]','pickup24-outside',today,''),array['23514']);
 perform pg_temp.denied(format(command,'[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":3}]','pickup24-overspend',today,''),array['23514']);
 perform pg_temp.denied(format('update public.subscription_pickup_requests set status=''completed'' where id=%L',response->>'id'),array['42501']);
 perform pg_temp.denied('select * from subscriptions.pickup_request_secrets',array['42501']);
 perform pg_temp.denied(format('select public.update_subscription_pickup_request(%L,''preparing'')',response->>'id'),array['42501']);
end $$;
reset role;
select pg_temp.check_ok((select cups_reserved=3 and cups_used=0 from subscriptions.subscriptions where id='b0240000-0000-4000-8000-000000000601'),'reserved only');

-- Foreign customer and branch isolation, including direct RLS reads.
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000002',true);
set local role authenticated;
select pg_temp.check_ok(not exists(select 1 from public.subscription_pickup_requests),'foreign RLS');
select pg_temp.check_ok(public.my_subscription_pickup_request('pickup24-main') is null,'foreign key resolve');
reset role;
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000004',true);
set local role authenticated;
select pg_temp.check_ok(not exists(select 1 from public.staff_subscription_pickup_requests()),'foreign branch list');
select pg_temp.check_ok(not exists(select 1 from public.subscription_pickup_request_lines),'foreign branch lines RLS');
reset role;

-- Staff progression; private code unavailable to operators; failed code atomic.
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000003',true);
set local role authenticated;
do $$ declare r jsonb; rid uuid; begin
 select x into r from public.staff_subscription_pickup_requests() x;
 rid:=(r->>'id')::uuid;
 perform pg_temp.check_ok(r->>'pickup_code' is null,'staff code hidden');
 perform pg_temp.denied(format('select public.update_subscription_pickup_request(%L,''ready'')',rid),array['23514']);
 perform public.update_subscription_pickup_request(rid,'preparing');
 perform public.update_subscription_pickup_request(rid,'ready');
 perform pg_temp.denied(format('select public.update_subscription_pickup_request(%L,''completed'',''WRONGCOD'')',rid),array['23514']);
 perform pg_temp.denied('select * from subscriptions.pickup_request_secrets',array['42501']);
end $$;
reset role;
select pg_temp.check_ok((select cups_reserved=3 and cups_used=0 from subscriptions.subscriptions where id='b0240000-0000-4000-8000-000000000601'),'wrong code unchanged');
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000001',true);
set local role authenticated;
select pg_temp.denied(format('select public.update_subscription_pickup_request(%L,''cancelled'')',public.my_subscription_pickup_request('pickup24-main')->>'id'),array['42501']);
reset role;
do $$ declare rid uuid; code text; begin
 select r.id into rid from public.subscription_pickup_requests r where r.idempotency_key='pickup24-main';
 select q.code into code from pickup_subscription_qr q;
 perform set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000003',true);
 perform public.update_subscription_pickup_request(rid,'completed',code);
 perform public.update_subscription_pickup_request(rid,'completed',code);
 perform pg_temp.denied(format('select public.update_subscription_pickup_request(%L,''cancelled'')',rid),array['23514']);
end $$;
select pg_temp.check_ok((select cups_reserved=0 and cups_used=3 from subscriptions.subscriptions where id='b0240000-0000-4000-8000-000000000601'),'complete exactly once');
select pg_temp.check_ok((select sum(quantity)=3 and count(*)=2 and bool_and(method='app_order' and order_id is null) from subscriptions.subscription_usage where subscription_id='b0240000-0000-4000-8000-000000000601'),'usage lines once');
select pg_temp.check_ok((select consumed_at is not null from subscriptions.qr_tokens where numeric_code=(select code from pickup_subscription_qr)),'subscription QR burned with pickup');

-- New pending request cancellation releases reservation once.
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000001',true);
set local role authenticated;
do $$ declare r jsonb; begin
 r:=public.place_subscription_pickup_request('b0240000-0000-4000-8000-000000000601','b0240000-0000-4000-8000-000000000101','[{"product_id":"b0240000-0000-4000-8000-000000000401","quantity":2}]','pickup24-cancel',(now() at time zone 'Pacific/Kiritimati')::date);
 perform public.update_subscription_pickup_request((r->>'id')::uuid,'cancelled');
 perform public.update_subscription_pickup_request((r->>'id')::uuid,'cancelled');
end $$;
reset role;
select pg_temp.check_ok((select cups_reserved=0 and cups_used=3 from subscriptions.subscriptions where id='b0240000-0000-4000-8000-000000000601'),'cancel release once');
select pg_temp.check_ok((select count(*)=6 from engagement.notifications where user_id='b0240000-0000-4000-8000-000000000001' and dedupe_key like 'subscription-pickup:%'),'six status notifications without replay duplicates');
select pg_temp.check_ok(not exists(select 1 from engagement.notifications where dedupe_key like 'subscription-pickup:%' and payload ? 'pickup_code'),'notification code private');
select pg_temp.check_ok((select orders=(select count(*) from orders.orders) and payments=(select count(*) from payments.payment_transactions) and stock=(select count(*) from inventory.stock_movements) from before_finance),'no new sales/payment/stock');
select pg_temp.check_ok(not has_function_privilege('anon','public.place_subscription_pickup_request(uuid,uuid,jsonb,text,date,text)','execute'),'anon denied');
select pg_temp.check_ok(not has_function_privilege('authenticated','subscriptions.pickup_request_json(uuid)','execute'),'private helper denied');
-- A reader without status permission can read but cannot fulfil or cancel.
delete from identity.role_permissions where role_id in(select id from identity.roles where code='branch_manager')
 and permission_id in(select id from identity.permissions where code='orders.status.update');
select set_config('pickup24.request_id',(select id::text from public.subscription_pickup_requests where idempotency_key='pickup24-main'),true);
select set_config('request.jwt.claim.sub','b0240000-0000-4000-8000-000000000003',true);
set local role authenticated;
select pg_temp.check_ok((select count(*)=2 from public.staff_subscription_pickup_requests()),'read-only operator sees own branch');
select pg_temp.denied(format('select public.update_subscription_pickup_request(%L,''preparing'')',current_setting('pickup24.request_id')),array['42501']);
reset role;
rollback;
\echo subscription_pickup_requests_test PASSED (rolled back)
