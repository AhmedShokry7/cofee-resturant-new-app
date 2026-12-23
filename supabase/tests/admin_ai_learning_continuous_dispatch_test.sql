-- Rollback-only scheduler, Vault, dispatch fencing, and retry contract.
-- Run on the isolated loopback PostgreSQL replay only.
\set ON_ERROR_STOP on
begin;
-- The canonical replay applies every migration first; this contract tests
-- behavior on those already-installed objects inside a rollback boundary.

insert into auth.users(id,email) values
  ('98f80000-0000-4000-8000-000000000031','ai-dispatch-owner@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
  ('98f90000-0000-4000-8000-000000000031',
   '98f80000-0000-4000-8000-000000000031','active','Dispatch Owner','ai-dispatch-owner@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '98f90000-0000-4000-8000-000000000031', id, null
  from identity.roles where code='owner';

do $$ begin
  if has_function_privilege('anon','public.admin_ai_learning_dispatch_claim(uuid,boolean)','execute')
     or has_function_privilege('authenticated','public.admin_ai_learning_dispatch_claim(uuid,boolean)','execute') then
    raise exception 'untrusted role can claim a learning dispatch';
  end if;
  if not has_function_privilege('service_role','public.admin_ai_learning_dispatch_claim(uuid,boolean)','execute') then
    raise exception 'service role is missing the narrow dispatch claim';
  end if;
  if has_table_privilege('authenticated','ai.admin_ai_learning_dispatch_state','select')
     or has_table_privilege('service_role','ai.admin_ai_learning_dispatch_state','select') then
    raise exception 'dispatch state can be read directly';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f80000-0000-4000-8000-000000000031","role":"authenticated","aud":"authenticated"}',true);
do $$ declare v_denied boolean := false;
begin
  begin
    perform public.admin_ai_learning_scheduler_set_enabled(
      true,'https://attacker.supabase.co','sb_publishable_synthetic_contract_key_0000000000000000');
  exception when sqlstate '22023' then v_denied := true;
  end;
  if not v_denied then raise exception 'scheduler accepted a different Supabase project URL'; end if;
end $$;
select public.admin_ai_learning_scheduler_set_limits(471859200::bigint,2::smallint);
select public.admin_ai_learning_scheduler_set_enabled(
  true,'https://webzzasosevzymftgszn.supabase.co','sb_publishable_synthetic_contract_key_0000000000000000');
select public.admin_ai_learning_scheduler_set_enabled(
  true,'https://webzzasosevzymftgszn.supabase.co','sb_publishable_synthetic_contract_key_0000000000000000');
select public.admin_ai_learning_generation_job_create(
  'dispatch-contract-v1','admin-ai-learning-seeds-v1') as dispatch_job \gset
select public.admin_ai_learning_scheduler_status() as scheduler_status \gset
select set_config('ai_test.scheduler_status', :'scheduler_status', true);
select set_config('ai_test.dispatch_job', :'dispatch_job', true);
reset role;

do $$
declare v_status jsonb := current_setting('ai_test.scheduler_status',true)::jsonb;
begin
  if v_status is null then
    raise exception 'scheduler status RPC did not return state';
  end if;
end $$;

-- No credentials are embedded in the cron command or exposed by the status.
do $$
declare v_command text; v_status jsonb;
begin
  select command into v_command from cron.job where jobname='admin-ai-learning-dispatcher';
  v_status := public.admin_ai_learning_scheduler_status();
  if v_command is null or position('vault.decrypted_secrets' in v_command)=0
     or position('sb_publishable_synthetic_contract_key' in v_command)>0
     or position('admin_ai_learning_dispatch_token' in v_command)=0
     or v_status::text like '%sb_publishable_synthetic_contract_key%' then
    raise exception 'scheduled request leaked a credential or omitted Vault lookup';
  end if;
  if (select count(*) from cron.job where jobname='admin-ai-learning-dispatcher') <> 1 then
    raise exception 'scheduler enable was not idempotent';
  end if;
end $$;

select decrypted_secret as dispatcher_token
  from vault.decrypted_secrets where name='admin_ai_learning_dispatch_token' \gset

set local role service_role;
select public.admin_ai_learning_dispatch_authorize(:'dispatcher_token');
with claim as (
  select public.admin_ai_learning_dispatch_claim(:'dispatch_job'::uuid,false) as result
)
select result->>'lease_token' as job_token,
       result->>'lease_generation' as job_generation,
       result->>'dispatch_token' as dispatch_lease_token,
       result->>'dispatch_generation' as dispatch_generation
  from claim \gset
do $$ declare v_second jsonb;
begin
  v_second := public.admin_ai_learning_dispatch_claim(
    current_setting('ai_test.dispatch_job',true)::uuid,false);
  if v_second is not null then
    raise exception 'a second dispatcher obtained a concurrent global lease';
  end if;
end $$;
select public.admin_ai_learning_dispatch_heartbeat(
  :'dispatch_lease_token'::uuid,:'dispatch_generation'::bigint);
select public.admin_ai_learning_generation_job_yield(
  :'dispatch_job'::uuid,:'job_token'::uuid,:'job_generation'::bigint);
select public.admin_ai_learning_dispatch_release(
  :'dispatch_lease_token'::uuid,:'dispatch_generation'::bigint);
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f80000-0000-4000-8000-000000000031","role":"authenticated","aud":"authenticated"}',true);
select public.admin_ai_learning_scheduler_set_enabled(false,null,null);
select public.admin_ai_learning_scheduler_status() as disabled_status \gset
select set_config('ai_test.disabled_status', :'disabled_status', true);
reset role;

do $$
declare v_state jsonb := current_setting('ai_test.disabled_status',true)::jsonb;
begin
  if exists(select 1 from cron.job where jobname='admin-ai-learning-dispatcher') then
    raise exception 'scheduler disable left an active cron job';
  end if;
  if (select count(*) from vault.secrets where name in (
       'admin_ai_learning_project_url','admin_ai_learning_publishable_key',
       'admin_ai_learning_dispatch_token')) <> 3 then
    raise exception 'scheduler configuration was not stored in Vault';
  end if;
end $$;
rollback;
