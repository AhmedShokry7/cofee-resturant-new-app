begin;
set local lock_timeout='2s';
set local statement_timeout='15s';

insert into identity.permissions(code,name_ar,name_en,description) values
 ('payments.methods.configure','ضبط طرق الدفع','Configure payment methods',
  'Enable or disable supported Moyasar payment methods in the database.'),
 ('payments.suspension.manage','إيقاف الدفع الإلكتروني','Suspend electronic payments',
  'Suspend or resume new Moyasar payment reservations.'),
 ('payments.config.read','قراءة إعداد الدفع','Read payment runtime configuration',
  'Read non-sensitive global payment runtime configuration.')
on conflict(code) do nothing;

create table payments.moyasar_payment_control (
 singleton boolean primary key default true check(singleton),
 suspended boolean not null default false,
 reason text,
 changed_by uuid references auth.users(id) on delete set null,
 changed_at timestamptz not null default now(),
 check (suspended is false or (reason is not null and length(btrim(reason)) between 10 and 500))
);
insert into payments.moyasar_payment_control(singleton,suspended)
 values(true,false) on conflict(singleton) do nothing;
alter table payments.moyasar_payment_control enable row level security;
revoke all on payments.moyasar_payment_control from public,anon,authenticated,service_role;

create table payments.moyasar_payment_control_audit (
 id bigint generated always as identity primary key,
 action text not null check(action in ('suspended','resumed','method_enabled','method_disabled')),
 actor_id uuid references auth.users(id) on delete set null,
 reason text not null check(length(btrim(reason)) between 10 and 500),
 method_code text,
 before_state jsonb not null,
 after_state jsonb not null,
 recorded_at timestamptz not null default now()
);
create index ix_moyasar_control_audit_time
 on payments.moyasar_payment_control_audit(recorded_at desc,id desc);
alter table payments.moyasar_payment_control_audit enable row level security;
revoke all on payments.moyasar_payment_control_audit from public,anon,authenticated,service_role;

create or replace function public.admin_set_moyasar_suspension(
 p_suspended boolean,p_reason text,p_expected_suspended boolean default null
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare old_row payments.moyasar_payment_control; new_row payments.moyasar_payment_control;
begin
 if identity.is_staff() is not true or
    identity.has_permission('payments.suspension.manage') is not true then
   raise exception 'payment suspension permission required' using errcode='42501';
 end if;
 if p_suspended is null or p_reason is null or length(btrim(p_reason)) not between 10 and 500 then
   raise exception 'a reason of 10 to 500 characters is required' using errcode='22023';
 end if;
 select * into old_row from payments.moyasar_payment_control
   where singleton for update;
 if not found then raise exception 'payment control state unavailable' using errcode='55000'; end if;
 if p_expected_suspended is not null and old_row.suspended is distinct from p_expected_suspended then
   raise exception 'payment suspension state changed; reload before retrying' using errcode='PT409';
 end if;
 if old_row.suspended is distinct from p_suspended then
   update payments.moyasar_payment_control set suspended=p_suspended,
     reason=btrim(p_reason),changed_by=auth.uid(),changed_at=clock_timestamp()
    where singleton returning * into new_row;
   insert into payments.moyasar_payment_control_audit(
     action,actor_id,reason,before_state,after_state)
   values(case when p_suspended then 'suspended' else 'resumed' end,
     auth.uid(),btrim(p_reason),to_jsonb(old_row),to_jsonb(new_row));
   perform identity.audit(
     case when p_suspended then 'moyasar.payments_suspended' else 'moyasar.payments_resumed' end,
     'moyasar_payment_control',null,to_jsonb(old_row),to_jsonb(new_row),null);
 else
   raise exception 'payment state already matches request' using errcode='PT409';
 end if;
 return jsonb_build_object('suspended',new_row.suspended,'reason',new_row.reason,
   'changed_at',new_row.changed_at);
end $fn$;
revoke all on function public.admin_set_moyasar_suspension(boolean,text,boolean) from public,anon;
grant execute on function public.admin_set_moyasar_suspension(boolean,text,boolean) to authenticated;

create or replace function public.moyasar_payment_entry_gate()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare state payments.moyasar_payment_control;
begin
 if auth.role() is distinct from 'service_role' then
   raise exception 'service role required' using errcode='42501';
 end if;
 select * into state from payments.moyasar_payment_control where singleton;
 if not found then raise exception 'payment control state unavailable' using errcode='55000'; end if;
 return jsonb_build_object('suspended',state.suspended,'reason',state.reason,
   'changed_at',state.changed_at);
end $fn$;
revoke all on function public.moyasar_payment_entry_gate() from public,anon,authenticated;
grant execute on function public.moyasar_payment_entry_gate() to service_role;

create or replace function payments.guard_moyasar_payment_entry()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare is_suspended boolean;
begin
 if tg_table_name='payment_transactions' then
   if new.provider is distinct from 'moyasar' or
      new.status not in ('initiated','pending','authorized') then
     return new;
   end if;
 end if;
 select suspended into is_suspended from payments.moyasar_payment_control
   where singleton for share;
 if not found then raise exception 'payment control state unavailable' using errcode='55000'; end if;
 if is_suspended then
   raise exception 'new electronic payment attempts are suspended' using errcode='PT423';
 end if;
 return new;
end $fn$;
revoke all on function payments.guard_moyasar_payment_entry() from public,anon,authenticated,service_role;
create trigger moyasar_checkout_suspension_guard
 before insert on public.moyasar_checkout_intents
 for each row execute function payments.guard_moyasar_payment_entry();
create trigger moyasar_target_suspension_guard
 before insert on payments.payment_transactions
 for each row execute function payments.guard_moyasar_payment_entry();

create or replace function public.admin_set_moyasar_method(
 p_code text,p_enabled boolean,p_reason text,p_expected_enabled boolean default null
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare old_row payments.payment_methods; new_row payments.payment_methods;
begin
 if identity.is_staff() is not true or (
    identity.has_permission('payments.methods.configure')) is not true then
   raise exception 'payment method configuration permission required' using errcode='42501';
 end if;
 if p_enabled is null or p_reason is null or length(btrim(p_reason)) not between 10 and 500 then
   raise exception 'a reason of 10 to 500 characters is required' using errcode='22023';
 end if;
 if p_code not in ('card','mada','stc_pay','apple_pay','samsung_pay') then
   raise exception 'unsupported Moyasar method' using errcode='22023';
 end if;
 select * into old_row from payments.payment_methods where code=p_code for update;
 if not found or old_row.is_online is not true then
   raise exception 'payment method is unavailable' using errcode='P0002';
 end if;
 if p_expected_enabled is not null and old_row.is_active is distinct from p_expected_enabled then
   raise exception 'payment method state changed; reload before retrying' using errcode='PT409';
 end if;
 if old_row.is_active is distinct from p_enabled then
   update payments.payment_methods set is_active=p_enabled,updated_at=clock_timestamp()
    where id=old_row.id returning * into new_row;
   insert into payments.moyasar_payment_control_audit(
     action,actor_id,reason,method_code,before_state,after_state)
   values(case when p_enabled then 'method_enabled' else 'method_disabled' end,
     auth.uid(),btrim(p_reason),p_code,to_jsonb(old_row),to_jsonb(new_row));
   perform identity.audit('moyasar.payment_method_changed','payment_method',new_row.id,
     to_jsonb(old_row),to_jsonb(new_row),null);
 else
   raise exception 'payment method already matches request' using errcode='PT409';
 end if;
 return jsonb_build_object('code',new_row.code,'active',new_row.is_active,
   'online',new_row.is_online,'requires_saved_card',new_row.requires_saved_card);
end $fn$;
revoke all on function public.admin_set_moyasar_method(text,boolean,text,boolean) from public,anon;
grant execute on function public.admin_set_moyasar_method(text,boolean,text,boolean) to authenticated;

create or replace function public.admin_moyasar_control_audit(p_before bigint default null)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare rows jsonb;
begin
 if identity.is_staff() is not true or (
    identity.has_permission('payments.read') or
    identity.has_permission('audit.read')) is not true then
   raise exception 'payment audit permission required' using errcode='42501';
 end if;
 select coalesce(jsonb_agg(to_jsonb(a) order by a.id desc),'[]'::jsonb) into rows
 from (
   select a.id,a.action,a.actor_id,sm.full_name actor_name,a.method_code,
     a.reason,a.before_state,a.after_state,a.recorded_at
   from payments.moyasar_payment_control_audit a
   left join identity.staff_members sm on sm.user_id=a.actor_id
   where (p_before is null or a.id<p_before)
     and identity.manages_all_branches()
   order by a.id desc limit 51
 ) a;
 return rows;
end $fn$;
revoke all on function public.admin_moyasar_control_audit(bigint) from public,anon;
grant execute on function public.admin_moyasar_control_audit(bigint) to authenticated;

-- Sanitized webhook execution evidence. Provider payloads, bearer tokens and
-- card/customer data are deliberately not retained here.
create table payments.moyasar_webhook_receipts (
 id bigint generated always as identity primary key,
 environment text not null check(environment in ('sandbox','production')),
 provider_event_id text not null check(length(provider_event_id) between 1 and 160),
 event_type text not null check(length(event_type) between 1 and 100),
 payment_reference uuid,
 authentication_outcome text not null check(authentication_outcome='authenticated'),
 processing_outcome text not null default 'received'
   check(processing_outcome in ('received','processing','processed','ignored','rejected','failed')),
 claim_token uuid,
 processing_lease_until timestamptz,
 attempt_count integer not null default 0 check(attempt_count>=0),
 duplicate_count integer not null default 0 check(duplicate_count>=0),
 failure_class text check(failure_class is null or failure_class in
   ('provider_unavailable','payment_mismatch','storage_unavailable','processing_error')),
 reconciliation_status text not null default 'not_required'
   check(reconciliation_status in ('not_required','pending','verified','discrepancy','unknown')),
 received_at timestamptz not null default clock_timestamp(),
 last_received_at timestamptz not null default clock_timestamp(),
 completed_at timestamptz,
 processing_ms integer check(processing_ms is null or processing_ms>=0),
 unique(environment,provider_event_id)
);
create index ix_moyasar_webhook_receipts_recent
 on payments.moyasar_webhook_receipts(received_at desc,id desc);
alter table payments.moyasar_webhook_receipts enable row level security;
revoke all on payments.moyasar_webhook_receipts from public,anon,authenticated,service_role;

create or replace function public.record_moyasar_webhook_receipt(
 p_environment text,p_event_id text,p_event_type text,p_payment_reference uuid default null
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare receipt_id bigint; receipt_row payments.moyasar_webhook_receipts%rowtype;
        duplicate boolean; already_complete boolean:=false;
        in_progress boolean:=false; claim uuid:=extensions.gen_random_uuid();
begin
 if auth.role() is distinct from 'service_role' then
   raise exception 'service role required' using errcode='42501'; end if;
 if p_environment not in ('sandbox','production') or p_event_id is null or
    length(p_event_id) not between 1 and 160 or p_event_type is null or
    length(p_event_type) not between 1 and 100 then
   raise exception 'invalid webhook receipt metadata' using errcode='22023'; end if;
 insert into payments.moyasar_webhook_receipts(
   environment,provider_event_id,event_type,payment_reference,authentication_outcome,
   processing_outcome,claim_token,processing_lease_until,attempt_count)
 values(p_environment,p_event_id,p_event_type,p_payment_reference,'authenticated',
   'processing',claim,clock_timestamp()+interval '2 minutes',1)
 on conflict(environment,provider_event_id) do nothing returning id into receipt_id;
 duplicate:=receipt_id is null;
 if duplicate then
   select * into strict receipt_row from payments.moyasar_webhook_receipts
    where environment=p_environment and provider_event_id=p_event_id for update;
   receipt_id:=receipt_row.id;
   update payments.moyasar_webhook_receipts set last_received_at=clock_timestamp(),
     duplicate_count=duplicate_count+1 where id=receipt_id;
   select r.completed_at is not null and r.processing_outcome in ('processed','ignored','rejected'),
     r.processing_outcome='processing' and r.processing_lease_until>clock_timestamp()
     into already_complete,in_progress
     from payments.moyasar_webhook_receipts r where r.id=receipt_id;
   if not already_complete and not in_progress then
     claim:=extensions.gen_random_uuid();
     update payments.moyasar_webhook_receipts set processing_outcome='processing',
       claim_token=claim,processing_lease_until=clock_timestamp()+interval '2 minutes',
       completed_at=null,failure_class=null,attempt_count=attempt_count+1
       where id=receipt_id;
   else
     claim:=null;
   end if;
 end if;
 return jsonb_build_object('id',receipt_id,'duplicate',duplicate,
   'already_complete',already_complete,'in_progress',in_progress,
   'claim_token',claim);
end $fn$;
revoke all on function public.record_moyasar_webhook_receipt(text,text,text,uuid) from public,anon,authenticated;
grant execute on function public.record_moyasar_webhook_receipt(text,text,text,uuid) to service_role;

create or replace function public.finish_moyasar_webhook_receipt(
 p_id bigint,p_outcome text,p_failure_class text default null,
 p_reconciliation_status text default 'not_required',p_processing_ms integer default null
) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if auth.role() is distinct from 'service_role' then
   raise exception 'service role required' using errcode='42501'; end if;
 if p_outcome not in ('processed','ignored','rejected','failed') or
    (p_failure_class is not null and p_failure_class not in
      ('provider_unavailable','payment_mismatch','storage_unavailable','processing_error')) or
    p_reconciliation_status not in ('not_required','pending','verified','discrepancy','unknown') or
    (p_processing_ms is not null and p_processing_ms<0) then
   raise exception 'invalid webhook processing result' using errcode='22023'; end if;
 update payments.moyasar_webhook_receipts set processing_outcome=p_outcome,
   failure_class=p_failure_class,reconciliation_status=p_reconciliation_status,
   completed_at=case when p_outcome='failed' then null else clock_timestamp() end,
   processing_ms=p_processing_ms,claim_token=null,processing_lease_until=null
   where id=p_id and processing_outcome='processing'
     and processing_lease_until>clock_timestamp();
 if not found then raise exception 'webhook receipt not found' using errcode='P0002'; end if;
end $fn$;
revoke all on function public.finish_moyasar_webhook_receipt(bigint,text,text,text,integer) from public,anon,authenticated;
grant execute on function public.finish_moyasar_webhook_receipt(bigint,text,text,text,integer) to service_role;

create or replace function public.finish_moyasar_webhook_receipt_v2(
 p_id bigint,p_claim_token uuid,p_outcome text,p_failure_class text default null,
 p_reconciliation_status text default 'not_required',p_processing_ms integer default null
) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if auth.role() is distinct from 'service_role' then
   raise exception 'service role required' using errcode='42501'; end if;
 if p_claim_token is null or p_outcome not in ('processed','ignored','rejected','failed') or
    (p_failure_class is not null and p_failure_class not in
      ('provider_unavailable','payment_mismatch','storage_unavailable','processing_error')) or
    p_reconciliation_status not in ('not_required','pending','verified','discrepancy','unknown') or
    (p_processing_ms is not null and p_processing_ms<0) then
   raise exception 'invalid webhook processing result' using errcode='22023'; end if;
 update payments.moyasar_webhook_receipts set processing_outcome=p_outcome,
   failure_class=p_failure_class,reconciliation_status=p_reconciliation_status,
   completed_at=case when p_outcome='failed' then null else clock_timestamp() end,
   processing_ms=p_processing_ms,claim_token=null,processing_lease_until=null
   where id=p_id and claim_token=p_claim_token and processing_outcome='processing'
     and processing_lease_until>clock_timestamp();
 if not found then raise exception 'webhook claim expired or superseded' using errcode='PT409'; end if;
end $fn$;
revoke all on function public.finish_moyasar_webhook_receipt_v2(bigint,uuid,text,text,text,integer) from public,anon,authenticated;
grant execute on function public.finish_moyasar_webhook_receipt_v2(bigint,uuid,text,text,text,integer) to service_role;

create or replace function public.prune_moyasar_webhook_receipts()
returns integer language plpgsql security definer set search_path='' as $fn$
declare removed integer;
begin
 delete from payments.moyasar_webhook_receipts
  where received_at<clock_timestamp()-interval '90 days'
    and (processing_lease_until is null or processing_lease_until<clock_timestamp());
 get diagnostics removed=row_count;
 return removed;
end $fn$;
revoke all on function public.prune_moyasar_webhook_receipts() from public,anon,authenticated;
grant execute on function public.prune_moyasar_webhook_receipts() to service_role;
select cron.schedule('moyasar-webhook-receipt-retention','31 3 * * *',
 'select public.prune_moyasar_webhook_receipts()');

create table payments.moyasar_worker_runs (
 id uuid primary key default extensions.gen_random_uuid(),
 worker text not null check(worker in ('reconcile','settlement-reconcile')),
 outcome text not null default 'running' check(outcome in ('running','succeeded','failed')),
 started_at timestamptz not null default clock_timestamp(),
 finished_at timestamptz,
 item_count integer check(item_count is null or item_count>=0),
 failure_class text check(failure_class is null or failure_class in
   ('provider_unavailable','storage_unavailable','execution_error','partial_result')),
 check((outcome='running' and finished_at is null) or (outcome<>'running' and finished_at is not null))
);
create index ix_moyasar_worker_runs_recent
 on payments.moyasar_worker_runs(worker,started_at desc);
alter table payments.moyasar_worker_runs enable row level security;
revoke all on payments.moyasar_worker_runs from public,anon,authenticated,service_role;

create or replace function public.start_moyasar_worker_run(p_worker text)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare run_id uuid;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 if p_worker not in ('reconcile','settlement-reconcile') then raise exception 'unknown worker' using errcode='22023'; end if;
 insert into payments.moyasar_worker_runs(worker) values(p_worker) returning id into run_id;
 return run_id;
end $fn$;
revoke all on function public.start_moyasar_worker_run(text) from public,anon,authenticated;
grant execute on function public.start_moyasar_worker_run(text) to service_role;

create or replace function public.finish_moyasar_worker_run(
 p_id uuid,p_outcome text,p_item_count integer default null,p_failure_class text default null
) returns void language plpgsql security definer set search_path='' as $fn$
begin
 if auth.role() is distinct from 'service_role' then raise exception 'service role required' using errcode='42501'; end if;
 if p_outcome not in ('succeeded','failed') or (p_item_count is not null and p_item_count<0) or
    (p_failure_class is not null and p_failure_class not in ('provider_unavailable','storage_unavailable','execution_error','partial_result')) then
   raise exception 'invalid worker result' using errcode='22023'; end if;
 update payments.moyasar_worker_runs set outcome=p_outcome,finished_at=clock_timestamp(),
   item_count=p_item_count,failure_class=p_failure_class where id=p_id and outcome='running';
 if not found then raise exception 'worker run is not active' using errcode='PT409'; end if;
end $fn$;
revoke all on function public.finish_moyasar_worker_run(uuid,text,integer,text) from public,anon,authenticated;
grant execute on function public.finish_moyasar_worker_run(uuid,text,integer,text) to service_role;

create or replace function public.prune_moyasar_worker_runs()
returns integer language plpgsql security definer set search_path='' as $fn$
declare removed integer;
begin
 if auth.role() is distinct from 'service_role' then
   raise exception 'service role required' using errcode='42501'; end if;
 delete from payments.moyasar_worker_runs
  where started_at<clock_timestamp()-interval '180 days';
 get diagnostics removed=row_count;
 return removed;
end $fn$;
revoke all on function public.prune_moyasar_worker_runs() from public,anon,authenticated;
grant execute on function public.prune_moyasar_worker_runs() to service_role;
select cron.schedule('moyasar-worker-telemetry-retention','32 3 * * *',
 'select public.prune_moyasar_worker_runs()');

create or replace function payments.cron_field_matches(
 p_field text,p_value integer,p_min integer,p_max integer
) returns boolean language plpgsql immutable set search_path='' as $fn$
declare step_value integer; exact_value integer;
begin
 if p_field='*' then return true; end if;
 if p_field ~ '^\*/[1-9][0-9]*$' then
   step_value:=substring(p_field from 3)::integer;
   return p_value between p_min and p_max and mod(p_value-p_min,step_value)=0;
 end if;
 if p_field ~ '^[0-9]+$' then
   exact_value:=p_field::integer;
   if p_min=0 and p_max=7 and p_value=0 and exact_value=7 then return true; end if;
   return exact_value=p_value and exact_value between p_min and p_max;
 end if;
 return false;
end $fn$;
revoke all on function payments.cron_field_matches(text,integer,integer,integer) from public,anon,authenticated;

create or replace function payments.next_cron_occurrence(p_schedule text,p_after timestamptz)
returns timestamptz language plpgsql stable set search_path='' as $fn$
declare fields text[]; zone text; found_at timestamptz;
begin
 fields:=regexp_split_to_array(btrim(p_schedule),'\s+');
 if cardinality(fields)<>5 then return null; end if;
 zone:=coalesce(nullif(current_setting('cron.timezone',true),''),'UTC');
 select min(candidate) into found_at from generate_series(
   date_trunc('minute',p_after)+interval '1 minute',
   date_trunc('minute',p_after)+interval '32 days',interval '1 minute') as series(candidate)
 where payments.cron_field_matches(fields[1],extract(minute from (candidate at time zone zone))::integer,0,59)
   and payments.cron_field_matches(fields[2],extract(hour from (candidate at time zone zone))::integer,0,23)
   and payments.cron_field_matches(fields[3],extract(day from (candidate at time zone zone))::integer,1,31)
   and payments.cron_field_matches(fields[4],extract(month from (candidate at time zone zone))::integer,1,12)
   and payments.cron_field_matches(fields[5],extract(dow from (candidate at time zone zone))::integer,0,7);
 return found_at;
end $fn$;
revoke all on function payments.next_cron_occurrence(text,timestamptz) from public,anon,authenticated;

create or replace function public.admin_moyasar_worker_health()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare result jsonb;
begin
 if identity.is_staff() is not true or identity.has_permission('payments.read') is not true then
   raise exception 'payments.read required' using errcode='42501'; end if;
 if identity.manages_all_branches() is not true and
    identity.has_permission('payments.config.read') is not true then
   return '[]'::jsonb; end if;
 select coalesce(jsonb_agg(jsonb_build_object(
   'worker',x.worker,'enabled',x.enabled,'health',x.health,'schedule',x.schedule,
   'last_started_at',x.started_at,'last_succeeded_at',x.last_succeeded_at,
   'next_expected_at',x.next_expected_at,'last_duration_ms',x.duration_ms)
   order by x.worker),'[]'::jsonb) into result from (
   select w.worker,w.enabled,j.schedule,r.started_at,
     (select max(s.finished_at) from payments.moyasar_worker_runs s
       where s.worker=w.worker and s.outcome='succeeded') last_succeeded_at,
     case when r.finished_at is not null then
       (extract(epoch from r.finished_at-r.started_at)*1000)::integer end duration_ms,
     case when not w.enabled or j.active is not true then 'disabled'
       when r.outcome='running' and r.started_at>clock_timestamp()-interval '15 minutes' then 'running'
       when r.outcome='running' or r.outcome='failed' then 'failed'
       when r.outcome='succeeded' and payments.next_cron_occurrence(j.schedule,r.started_at)
         < clock_timestamp()-interval '1 minute' then 'delayed'
       when r.outcome='succeeded' then 'healthy'
       when w.issued_at is not null and w.consumed_at is null and
         w.issued_at>clock_timestamp()-interval '45 seconds' then 'pending'
       else 'unknown' end health,
     payments.next_cron_occurrence(j.schedule,clock_timestamp()) next_expected_at
   from payments.moyasar_worker_dispatch w
   left join cron.job j on j.jobname=case w.worker
     when 'reconcile' then 'moyasar-reconcile-every-five-minutes'
     else 'moyasar-settlement-scan-hourly' end
   left join lateral (select * from payments.moyasar_worker_runs a
     where a.worker=w.worker order by a.started_at desc limit 1) r on true
 ) x;
 return result;
end $fn$;
revoke all on function public.admin_moyasar_worker_health() from public,anon;
grant execute on function public.admin_moyasar_worker_health() to authenticated;

create or replace function public.admin_moyasar_webhook_health()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if identity.is_staff() is not true or identity.has_permission('payments.read') is not true then
   raise exception 'payments.read required' using errcode='42501'; end if;
 if identity.manages_all_branches() is not true and
    identity.has_permission('payments.config.read') is not true then
   return jsonb_build_object('visible',false); end if;
 return (select jsonb_build_object('visible',true,
   'receipts',count(*) filter(where received_at>=clock_timestamp()-interval '30 days'),
   'failures',count(*) filter(where processing_outcome='failed' and received_at>=clock_timestamp()-interval '30 days'),
   'duplicates',coalesce(sum(duplicate_count) filter(where received_at>=clock_timestamp()-interval '30 days'),0),
   'latest_received_at',max(received_at),
   'recent',coalesce((select jsonb_agg(jsonb_build_object(
     'environment',r.environment,'event_type',r.event_type,
     'provider_event_id',r.provider_event_id,'payment_reference',r.payment_reference,
     'authentication_outcome',r.authentication_outcome,
     'processing_outcome',r.processing_outcome,'duplicate_count',r.duplicate_count,
     'failure_class',r.failure_class,'reconciliation_status',r.reconciliation_status,
     'received_at',r.received_at,'completed_at',r.completed_at,
     'processing_ms',r.processing_ms) order by r.id desc)
    from (select * from payments.moyasar_webhook_receipts
      order by id desc limit 50) r),'[]'::jsonb))
  from payments.moyasar_webhook_receipts);
end $fn$;
revoke all on function public.admin_moyasar_webhook_health() from public,anon;
grant execute on function public.admin_moyasar_webhook_health() to authenticated;

create or replace function public.admin_moyasar_control_status_v2()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare base jsonb; control payments.moyasar_payment_control;
begin
 if identity.is_staff() is not true or identity.has_permission('payments.read') is not true then
   raise exception 'payments.read required' using errcode='42501'; end if;
 base:=public.admin_moyasar_control_status();
 select * into control from payments.moyasar_payment_control where singleton;
 return base || jsonb_build_object(
   'configuration',coalesce(base->'configuration','{}'::jsonb)||jsonb_build_object(
     'available_methods',case when identity.manages_all_branches() or
       identity.has_permission('payments.config.read') or
       identity.has_permission('payments.methods.configure') then
       coalesce(base#>'{configuration,available_methods}','[]'::jsonb) else null end),
   'permissions',jsonb_build_object(
     'view_global_config',identity.manages_all_branches() or identity.has_permission('payments.config.read'),
     'manage_methods',identity.has_permission('payments.methods.configure'),
     'manage_suspension',identity.has_permission('payments.suspension.manage'),
     'view_audit',identity.manages_all_branches()),
   'emergency_suspension',jsonb_build_object(
     'available',true,'suspended',control.suspended,'reason',control.reason,
     'changed_at',control.changed_at),
   'workers',public.admin_moyasar_worker_health(),
   'webhook',public.admin_moyasar_webhook_health());
end $fn$;
revoke all on function public.admin_moyasar_control_status_v2() from public,anon;
grant execute on function public.admin_moyasar_control_status_v2() to authenticated;

notify pgrst,'reload schema';
commit;
