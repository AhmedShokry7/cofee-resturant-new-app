-- Rollback-only branch and remaining-balance contract for the admin partial
-- refund preparation RPC. No provider request or production row is touched.
\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values
 ('8f930000-0000-4000-8000-000000000001','partial-customer@test.local'),
 ('8f930000-0000-4000-8000-000000000002','partial-staff@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
 ('8f930000-0000-4000-8000-000000000003',
  '8f930000-0000-4000-8000-000000000002','active','Partial Staff','partial-staff@test.local');
insert into identity.roles(code,name_ar,name_en,is_system) values
 ('moyasar_partial_test','اختبار','Partial Test',false);
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings)
 values ('8f930000-0000-4000-8000-000000000004',
 '00000000-0000-4000-8000-000000000001',
 'MOYASAR_PARTIAL_TEST','اختبار','Partial Test','TEST ONLY',true,'{}'::jsonb);
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select '8f930000-0000-4000-8000-000000000003',id,
   '8f930000-0000-4000-8000-000000000004'
 from identity.roles where code='moyasar_partial_test';
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r join identity.permissions p
   on p.code in ('orders.cancel','payments.read')
   where r.code='moyasar_partial_test';
insert into orders.orders(id,order_number,user_id,branch_id,fulfillment_type,
 status,payment_status,subtotal,grand_total,idempotency_key)
 values ('8f930000-0000-4000-8000-000000000005','MOYASAR-PARTIAL-TEST',
 '8f930000-0000-4000-8000-000000000001',
 '8f930000-0000-4000-8000-000000000004','pickup',
 'completed','paid',10,10,'moyasar-partial-test');
insert into payments.payment_transactions(id,order_id,provider,provider_reference,
 amount,currency_code,status,verified_by_server)
 values ('8f930000-0000-4000-8000-000000000006',
 '8f930000-0000-4000-8000-000000000005','moyasar',
 '8f930000-0000-4000-8000-000000000007',10,'SAR','captured',true);
set local "request.jwt.claim.sub"='8f930000-0000-4000-8000-000000000001';
set local "request.jwt.claim.role"='authenticated';
do $unauthorized$
begin
  begin
    perform public.admin_prepare_moyasar_partial_refund(
      '8f930000-0000-4000-8000-000000000005');
    raise exception 'FAIL: customer could prepare a refund';
  exception when SQLSTATE '42501' then null;
  end;
end;
$unauthorized$;
set local "request.jwt.claim.sub"='8f930000-0000-4000-8000-000000000002';
do $authorized$
declare v_result jsonb;
begin
  v_result := public.admin_prepare_moyasar_partial_refund(
    '8f930000-0000-4000-8000-000000000005');
  if (v_result->>'remaining_amount')::numeric <> 10 or
     (v_result->>'prior_refunded')::numeric <> 0 then
    raise exception 'FAIL: incorrect initial refundable balance';
  end if;
  if jsonb_typeof(public.admin_moyasar_reliability_queue()) <> 'array' then
    raise exception 'FAIL: staff reliability queue did not return an array';
  end if;
end;
$authorized$;
reset role;
insert into payments.payment_refunds(payment_transaction_id,order_id,provider,
 idempotency_key,requested_amount,confirmed_amount,currency_code,reason,status)
 values ('8f930000-0000-4000-8000-000000000006',
 '8f930000-0000-4000-8000-000000000005','moyasar',
 'moyasar-partial-fixture-1',3,3,'SAR','fixture','succeeded');
set local "request.jwt.claim.sub"='8f930000-0000-4000-8000-000000000002';
do $remaining$
declare v_result jsonb;
begin
  v_result := public.admin_prepare_moyasar_partial_refund(
    '8f930000-0000-4000-8000-000000000005');
  if (v_result->>'remaining_amount')::numeric <> 7 or
     (v_result->>'prior_refunded')::numeric <> 3 then
    raise exception 'FAIL: confirmed partial refund did not reduce balance';
  end if;
end;
$remaining$;
do $report$
declare r jsonb;
begin
 r:=public.admin_payment_report(now()-interval '1 day',now()+interval '1 day',
   '8f930000-0000-4000-8000-000000000004',null,null,'MOYASAR-PARTIAL-TEST',0);
 if r#>>'{summary,0,gross_minor}' is distinct from '1000' or
    r#>>'{summary,0,refunded_minor}' is distinct from '300' or
    jsonb_array_length(r->'rows')<>1 then raise exception 'report totals mismatch'; end if;
end $report$;
reset role;
do $events$
declare o uuid:='8f930000-0000-4000-8000-000000000005'; n int;
begin
 if jsonb_array_length(public.admin_moyasar_order_events(o))<2 then raise exception 'missing timeline'; end if;
 if payments.deliver_moyasar_events()<>0 then raise exception 'sandbox delivered'; end if;
 perform set_config('request.jwt.claim.sub','8f930000-0000-4000-8000-000000000001',true);
 if public.admin_moyasar_order_events(o)<>'[]'::jsonb then raise exception 'staff timeline leaked'; end if;
 insert into payments.moyasar_notification_activation(live_since) values(now()-interval '1 day');
 if payments.deliver_moyasar_events()<2 then raise exception 'delivery missing'; end if;
 select count(*) into n from engagement.notifications where user_id='8f930000-0000-4000-8000-000000000001'
   and dedupe_key like 'moyasar:%';
 if n<2 or payments.deliver_moyasar_events()<>0 then raise exception 'notification replay'; end if;
 if public.admin_moyasar_alerts()<>'[]'::jsonb then raise exception 'staff alerts leaked'; end if;
 perform set_config('request.jwt.claim.sub','8f930000-0000-4000-8000-000000000002',true);
 if jsonb_array_length(public.admin_moyasar_alerts())<1 then raise exception 'staff alert missing'; end if;
end $events$;
insert into payments.payment_refunds(payment_transaction_id,order_id,provider,
 idempotency_key,requested_amount,currency_code,reason,status)
 values ('8f930000-0000-4000-8000-000000000006',
 '8f930000-0000-4000-8000-000000000005','moyasar',
 'moyasar-partial-fixture-2',2,'SAR','fixture','unknown');
set local "request.jwt.claim.sub"='8f930000-0000-4000-8000-000000000002';
do $unknown$
begin
  begin
    perform public.admin_prepare_moyasar_partial_refund(
      '8f930000-0000-4000-8000-000000000005');
    raise exception 'FAIL: unknown refund did not block a new claim';
  exception when SQLSTATE '23514' then null;
  end;
end;
$unknown$;
set local role authenticated;
set local "request.jwt.claim.role"='authenticated';
do $privacy$
begin
  if exists(select from public.customer_refund_history('8f930000-0000-4000-8000-000000000005')) then
    raise exception 'non-owner saw customer refunds';
  end if;
end;
$privacy$;
set local "request.jwt.claim.sub"='8f930000-0000-4000-8000-000000000001';
do $receipts$
begin
  if (select count(*) from public.customer_refund_history('8f930000-0000-4000-8000-000000000005')) <> 2
     or not exists(select from public.customer_refund_history('8f930000-0000-4000-8000-000000000005')
                   where status='succeeded' and amount::numeric=3 and currency='SAR') then
    raise exception 'owner refund history invalid';
  end if;
end;
$receipts$;
reset role;
set local "request.jwt.claim.role"='service_role';
do $lease$
declare first_batch jsonb; second_batch jsonb; target uuid;
begin
  select id into strict target from payments.payment_refunds
   where idempotency_key='moyasar-partial-fixture-2';
  first_batch := public.moyasar_reconciliation_candidates(100);
  second_batch := public.moyasar_reconciliation_candidates(100);
  if not exists(select from jsonb_array_elements(first_batch) x where x->>'entity_id'=target::text)
    or exists(select from jsonb_array_elements(second_batch) x where x->>'entity_id'=target::text)
    then raise exception 'refund lease failure'; end if;
  update payments.moyasar_recovery_schedule set attempts=8, lease_until=now(), due_at=now()
    where entity_id=target;
  perform public.moyasar_reconciliation_candidates(100);
  if not exists(select from public.moyasar_reconciliation_issues i
    join payments.moyasar_recovery_schedule s using(payment_id)
    where s.entity_id=target and i.kind='retry_exhausted') then
    raise exception 'retry exhaustion not visible'; end if;
end;
$lease$;
rollback;
