-- Isolated, rollback-only coverage of the payment entry gate and control ACLs.
\set ON_ERROR_STOP on
begin;
do $test$
begin
 if to_regprocedure('public.admin_moyasar_control_status_v2()') is null or
    to_regprocedure('public.admin_moyasar_worker_health()') is null or
    to_regprocedure('public.record_moyasar_webhook_receipt(text,text,text,uuid)') is null or
    to_regprocedure('public.start_moyasar_worker_run(text)') is null then
   raise exception 'operational control RPC missing';
 end if;
 if not has_function_privilege('authenticated','public.admin_moyasar_control_status_v2()','execute') or
    has_function_privilege('anon','public.admin_moyasar_control_status_v2()','execute') or
    has_function_privilege('authenticated','public.admin_set_moyasar_suspension(boolean,text,boolean)','execute') is false or
    has_function_privilege('anon','public.admin_set_moyasar_suspension(boolean,text,boolean)','execute') then
   raise exception 'control RPC permissions are not least-privilege';
 end if;
 if has_function_privilege('authenticated','public.record_moyasar_webhook_receipt(text,text,text,uuid)','execute') or
    has_function_privilege('authenticated','public.start_moyasar_worker_run(text)','execute') or
    has_function_privilege('authenticated','public.finish_moyasar_webhook_receipt_v2(bigint,uuid,text,text,text,integer)','execute') then
   raise exception 'service-only operational writer is exposed';
 end if;
 if has_table_privilege('authenticated','payments.moyasar_payment_control','select') or
    has_table_privilege('authenticated','payments.moyasar_payment_control_audit','select') or
    has_table_privilege('authenticated','payments.moyasar_webhook_receipts','select') or
    has_table_privilege('authenticated','payments.moyasar_worker_runs','select') or
    has_table_privilege('anon','payments.moyasar_webhook_receipts','select') or
    has_table_privilege('service_role','payments.moyasar_webhook_receipts','select') or
    exists(select from pg_class c where c.oid in (
      'payments.moyasar_payment_control'::regclass,
      'payments.moyasar_payment_control_audit'::regclass,
      'payments.moyasar_webhook_receipts'::regclass,
      'payments.moyasar_worker_runs'::regclass) and not c.relrowsecurity) then
   raise exception 'operational tables are directly readable';
 end if;
 if exists(select from information_schema.columns
   where table_schema='payments' and table_name='moyasar_webhook_receipts'
     and column_name in ('payload','request_body','secret_token','card_number','cvc','customer_id')) then
   raise exception 'webhook receipt table stores prohibited sensitive fields';
 end if;
 if not exists(select from pg_trigger where tgrelid='public.moyasar_checkout_intents'::regclass
      and tgname='moyasar_checkout_suspension_guard' and not tgisinternal) or
    not exists(select from pg_trigger where tgrelid='payments.payment_transactions'::regclass
      and tgname='moyasar_target_suspension_guard' and not tgisinternal) then
   raise exception 'entry suspension guard missing';
 end if;
end
$test$;

insert into auth.users(id,email) values
 ('b8200000-0000-4000-8000-000000000001','control-customer@test.local');
update payments.moyasar_payment_control set suspended=true,reason='isolated suspension test'
 where singleton;
set local "request.jwt.claim.role"='service_role';
do $gate$
declare gate jsonb;
begin
 gate:=public.moyasar_payment_entry_gate();
 if gate->>'suspended'<>'true' then raise exception 'suspension gate did not report state'; end if;
 begin
  insert into public.moyasar_checkout_intents(payment_id,user_id,checkout_payload,
    checkout_key,amount,currency_code)
  values('b8200000-0000-4000-8000-000000000002',
    'b8200000-0000-4000-8000-000000000001','{}','control-test',1,'SAR');
  raise exception 'suspended checkout reservation was accepted';
 exception when sqlstate 'PT423' then null; end;
end
$gate$;
reset "request.jwt.claim.role";
update payments.moyasar_payment_control set suspended=false,reason=null where singleton;
insert into public.moyasar_checkout_intents(payment_id,user_id,checkout_payload,
  checkout_key,amount,currency_code)
values('b8200000-0000-4000-8000-000000000003',
  'b8200000-0000-4000-8000-000000000001','{}','control-test',1,'SAR');
do $live$
begin
 if not exists(select from public.moyasar_checkout_intents
   where payment_id='b8200000-0000-4000-8000-000000000003') then
   raise exception 'resumption did not permit a new reservation';
 end if;
end
$live$;

-- Receipt leases serialize event work, allow a recoverable failure to retry,
-- and make terminal outcomes immutable against stale workers.
set local role service_role;
set local "request.jwt.claim.role"='service_role';
do $webhook$
declare first_claim jsonb; concurrent_claim jsonb; retry_claim jsonb; terminal_claim jsonb;
begin
 first_claim:=public.record_moyasar_webhook_receipt('sandbox','control-test-event','payment_paid',null);
 concurrent_claim:=public.record_moyasar_webhook_receipt('sandbox','control-test-event','payment_paid',null);
 if concurrent_claim->>'in_progress'<>'true' or concurrent_claim->>'claim_token' is not null then
   raise exception 'concurrent webhook duplicate was not fenced'; end if;
 perform public.finish_moyasar_webhook_receipt_v2((first_claim->>'id')::bigint,
   (first_claim->>'claim_token')::uuid,'failed','provider_unavailable','unknown',10);
 retry_claim:=public.record_moyasar_webhook_receipt('sandbox','control-test-event','payment_paid',null);
 if retry_claim->>'in_progress'<>'false' or retry_claim->>'already_complete'<>'false' or
    retry_claim->>'claim_token' is null or retry_claim->>'claim_token'=first_claim->>'claim_token' then
   raise exception 'failed webhook did not receive a fresh retry lease'; end if;
 perform public.finish_moyasar_webhook_receipt_v2((retry_claim->>'id')::bigint,
   (retry_claim->>'claim_token')::uuid,'processed',null,'verified',12);
 terminal_claim:=public.record_moyasar_webhook_receipt('sandbox','control-test-event','payment_paid',null);
 if terminal_claim->>'already_complete'<>'true' or terminal_claim->>'claim_token' is not null then
   raise exception 'terminal webhook was not immutable'; end if;
 begin
   perform public.finish_moyasar_webhook_receipt((first_claim->>'id')::bigint,
     'failed','processing_error','unknown',20);
   raise exception 'stale legacy completion overwrote a terminal webhook';
 exception when sqlstate 'P0002' then null; end;
end
$webhook$;

-- Scheduling is derived from each cron expression rather than worker name.
reset "request.jwt.claim.role";
reset role;
do $schedule$
begin
 if payments.next_cron_occurrence('*/5 * * * *','2026-12-15 12:02:00+00') <>'2026-12-15 12:05:00+00'::timestamptz or
    payments.next_cron_occurrence('17 * * * *','2026-12-15 12:18:00+00') <>'2026-12-15 13:17:00+00'::timestamptz or
    payments.next_cron_occurrence('invalid','2026-12-15 12:00:00+00') is not null then
   raise exception 'worker expected time did not follow the stored cron expression'; end if;
end
$schedule$;
do $webhook_state$
begin
 if not exists(select from payments.moyasar_webhook_receipts
   where environment='sandbox' and provider_event_id='control-test-event'
     and processing_outcome='processed' and completed_at is not null
     and attempt_count=2 and duplicate_count=3) then
   raise exception 'successful webhook receipt was changed by stale completion'; end if;
end
$webhook_state$;

-- Owner's implicit permission contract and branch-reader isolation.
insert into auth.users(id,email) values
 ('b8200000-0000-4000-8000-000000000010','control-owner@test.local'),
 ('b8200000-0000-4000-8000-000000000011','control-branch@test.local');
insert into identity.staff_members(user_id,status,full_name,email) values
 ('b8200000-0000-4000-8000-000000000010','active','Control Owner','control-owner@test.local'),
 ('b8200000-0000-4000-8000-000000000011','active','Branch Auditor','control-branch@test.local');
insert into identity.roles(code,name_ar,name_en,is_system)
 values('control_branch_test','اختبار','Control branch test',true) on conflict(code) do nothing;
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r cross join identity.permissions p
 where r.code='control_branch_test' and p.code in ('payments.read','audit.read') on conflict do nothing;
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select sm.id,r.id,'b8200000-0000-4000-8000-000000000099'::uuid
 from identity.staff_members sm cross join identity.roles r
 where sm.user_id='b8200000-0000-4000-8000-000000000011' and r.code='control_branch_test';
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select sm.id,r.id,null from identity.staff_members sm cross join identity.roles r
 where sm.user_id='b8200000-0000-4000-8000-000000000010' and r.code='owner';
set local "request.jwt.claim.role"='authenticated';
select set_config('request.jwt.claim.sub','b8200000-0000-4000-8000-000000000010',true);
do $owner$
declare status jsonb; audit_rows jsonb;
        method_was_active boolean; method_is_active boolean;
begin
 if not identity.has_permission('payments.config.read') or
    not identity.has_permission('payments.methods.configure') or
    not identity.has_permission('payments.suspension.manage') or
    not identity.manages_all_branches() then
   raise exception 'owner did not inherit the new payment permissions'; end if;
 perform public.admin_set_moyasar_suspension(true,'isolated owner permission test',false);
 select is_active into method_was_active from payments.payment_methods where code='card' for update;
 if method_was_active is null then raise exception 'card method fixture is missing'; end if;
 perform public.admin_set_moyasar_method('card',not method_was_active,
   'isolated method state test',method_was_active);
 begin
   perform public.admin_set_moyasar_method('card',method_was_active,
     'stale configuration submission',method_was_active);
   raise exception 'stale method state was accepted';
 exception when sqlstate 'PT409' then null; end;
 select is_active into method_is_active from payments.payment_methods where code='card';
 if method_is_active is distinct from not method_was_active then
   raise exception 'stale method submission changed the effective state'; end if;
 perform public.admin_set_moyasar_method('card',method_was_active,
   'isolated method state restore',not method_was_active);
 status:=public.admin_moyasar_control_status_v2();
 if status#>>'{permissions,view_global_config}'<>'true' or
    status#>>'{permissions,manage_suspension}'<>'true' or
    status#>>'{emergency_suspension,suspended}'<>'true' then
   raise exception 'owner control status is incomplete'; end if;
 audit_rows:=public.admin_moyasar_control_audit();
 if jsonb_array_length(audit_rows)<1 or
    (audit_rows->0->>'actor_id')<>'b8200000-0000-4000-8000-000000000010' then
   raise exception 'owner action audit is missing its actor'; end if;
 perform public.admin_set_moyasar_suspension(false,'isolated owner test restore',true);
end
$owner$;
select set_config('request.jwt.claim.sub','b8200000-0000-4000-8000-000000000011',true);
do $branch$
declare status jsonb; audit_rows jsonb; workers jsonb; webhook jsonb;
begin
 status:=public.admin_moyasar_control_status_v2();
 workers:=public.admin_moyasar_worker_health();
 webhook:=public.admin_moyasar_webhook_health();
 audit_rows:=public.admin_moyasar_control_audit();
 if status#>>'{permissions,view_global_config}'<>'false' or
    status#>>'{permissions,view_audit}'<>'false' or
    status#>'{configuration,available_methods}'<>'null'::jsonb or
    jsonb_array_length(workers)<>0 or webhook->>'visible'<>'false' or
    jsonb_array_length(audit_rows)<>0 then
   raise exception 'branch-only staff received global configuration or audit data'; end if;
 begin
   perform public.admin_set_moyasar_suspension(true,'branch escalation attempt',false);
   raise exception 'branch-only staff changed global payment suspension';
 exception when sqlstate '42501' then null; end;
end
$branch$;
rollback;
