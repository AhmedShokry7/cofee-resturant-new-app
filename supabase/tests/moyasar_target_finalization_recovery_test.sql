-- Rollback-only failure injection: a provider-confirmed subscription payment
-- must remain pending if activation fails, then finalize exactly once.
\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values
 ('8f920000-0000-4000-8000-000000000001','moyasar-target-recovery@test.local');
insert into identity.profiles(id,full_name,email) values
 ('8f920000-0000-4000-8000-000000000001','Moyasar Target Recovery','moyasar-target-recovery@test.local')
 on conflict (id) do update set full_name=excluded.full_name,email=excluded.email;
insert into subscriptions.plans(id,code,name_ar,name_en,price,is_active,is_for_sale)
 values ('8f920000-0000-4000-8000-000000000002','MOYASAR_TARGET_RECOVERY','اختبار','Test',10,false,true);
insert into subscriptions.subscriptions(id,user_id,plan_id,status,ends_at,idempotency_key)
 values ('8f920000-0000-4000-8000-000000000003',
 '8f920000-0000-4000-8000-000000000001',
 '8f920000-0000-4000-8000-000000000002','pending_payment',now()+interval '30 days','moyasar-target-recovery');
insert into payments.payment_transactions(subscription_id,provider,provider_reference,
 amount,currency_code,status,verified_by_server)
 values ('8f920000-0000-4000-8000-000000000003','moyasar',
 '8f920000-0000-4000-8000-000000000004',10,'SAR','pending',false);
set local "request.jwt.claim.role" = 'service_role';
do $test$
begin
  begin
    perform public.reserve_moyasar_target_attempt(
      '8f920000-0000-4000-8000-000000000001', gen_random_uuid(), null,
      '8f920000-0000-4000-8000-000000000003', 1, 'SAR');
    raise exception 'FAIL: reservation did not recheck subscription price under lock';
  exception when check_violation then null;
  end;
end;
$test$;
do $test$
declare v_status text; v_verified boolean; v_sub_status text; v_events integer;
begin
  begin
    perform public.finalize_moyasar_target_attempt(
      '8f920000-0000-4000-8000-000000000004','paid');
    raise exception 'FAIL: inactive plan unexpectedly activated';
  exception when SQLSTATE 'P0002' then null;
  end;
  select status,verified_by_server into v_status,v_verified
    from payments.payment_transactions
   where provider_reference='8f920000-0000-4000-8000-000000000004';
  select status into v_sub_status from subscriptions.subscriptions
   where id='8f920000-0000-4000-8000-000000000003';
  if v_status <> 'pending' or v_verified or v_sub_status <> 'pending_payment' then
    raise exception 'FAIL: failed activation partially captured money';
  end if;
  update subscriptions.plans set is_active=true
   where id='8f920000-0000-4000-8000-000000000002';
  perform public.finalize_moyasar_target_attempt(
    '8f920000-0000-4000-8000-000000000004','paid');
  perform public.finalize_moyasar_target_attempt(
    '8f920000-0000-4000-8000-000000000004','paid');
  select status,verified_by_server into v_status,v_verified
    from payments.payment_transactions
   where provider_reference='8f920000-0000-4000-8000-000000000004';
  select status into v_sub_status from subscriptions.subscriptions
   where id='8f920000-0000-4000-8000-000000000003';
  select count(*) into v_events from subscriptions.subscription_events
   where subscription_id='8f920000-0000-4000-8000-000000000003'
     and event_type='activated';
  if v_status <> 'captured' or not v_verified or v_sub_status <> 'active'
     or v_events <> 1 then
    raise exception 'FAIL: retry did not activate exactly once';
  end if;
end;
$test$;
rollback;
