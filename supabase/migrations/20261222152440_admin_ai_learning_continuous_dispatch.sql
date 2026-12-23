-- Durable, bounded background dispatch for Admin AI synthetic learning.
-- Scheduler configuration contains only Vault secret names in pg_cron SQL;
-- actual URL, publishable key, and random dispatcher credential stay in Vault.

alter table ai.admin_ai_learning_generation_jobs
  add column if not exists retry_count smallint not null default 0
    check (retry_count between 0 and 5),
  add column if not exists failure_class text
    check (failure_class is null or failure_class in
      ('transient','rate_limit','upstream_5xx','timeout','permanent','cancelled')),
  add column if not exists next_attempt_at timestamptz,
  add column if not exists last_batch_at timestamptz;

create table if not exists ai.admin_ai_learning_dispatch_state (
  singleton boolean primary key default true check (singleton),
  enabled boolean not null default false,
  max_database_bytes bigint not null default 471859200
    check (max_database_bytes between 104857600 and 1073741824),
  max_batches_per_dispatch smallint not null default 2
    check (max_batches_per_dispatch between 1 and 4),
  dispatcher_auth_hash bytea,
  dispatch_generation bigint not null default 0,
  dispatch_token_hash bytea,
  dispatch_lease_expires_at timestamptz,
  dispatch_heartbeat_at timestamptz,
  suspended_reason text,
  last_dispatch_at timestamptz,
  updated_at timestamptz not null default now()
);
insert into ai.admin_ai_learning_dispatch_state(singleton)
values (true) on conflict (singleton) do nothing;
alter table ai.admin_ai_learning_dispatch_state
  add column if not exists dispatcher_auth_hash bytea;

create table if not exists ai.admin_ai_learning_batch_events (
  id bigint generated always as identity primary key,
  job_id uuid not null references ai.admin_ai_learning_generation_jobs(id) on delete cascade,
  generated_count bigint not null check (generated_count > 0),
  inserted_count bigint not null check (inserted_count >= 0),
  duplicate_count bigint not null check (duplicate_count >= 0),
  happened_at timestamptz not null default now()
);
create index if not exists ix_admin_ai_learning_batch_events_time
  on ai.admin_ai_learning_batch_events(happened_at desc);

alter table ai.admin_ai_learning_dispatch_state enable row level security;
alter table ai.admin_ai_learning_batch_events enable row level security;
revoke all on ai.admin_ai_learning_dispatch_state from public, anon, authenticated, service_role;
revoke all on ai.admin_ai_learning_batch_events from public, anon, authenticated, service_role;

create or replace function ai.admin_ai_learning_batch_event_trigger()
returns trigger language plpgsql set search_path = '' as $fn$
begin
  if new.generated_count > old.generated_count then
    insert into ai.admin_ai_learning_batch_events(
      job_id, generated_count, inserted_count, duplicate_count
    ) values (
      new.id,
      new.generated_count - old.generated_count,
      new.inserted_count - old.inserted_count,
      new.duplicate_count - old.duplicate_count
    );
    update ai.admin_ai_learning_generation_jobs
       set last_batch_at = now() where id = new.id;
  end if;
  return new;
end;
$fn$;
revoke all on function ai.admin_ai_learning_batch_event_trigger()
  from public, anon, authenticated, service_role;
drop trigger if exists trg_admin_ai_learning_batch_event on ai.admin_ai_learning_generation_jobs;
create trigger trg_admin_ai_learning_batch_event
after update of generated_count on ai.admin_ai_learning_generation_jobs
for each row execute function ai.admin_ai_learning_batch_event_trigger();

create or replace function public.admin_ai_learning_generation_job_claim(p_job_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_job ai.admin_ai_learning_generation_jobs%rowtype;
  v_token uuid := extensions.gen_random_uuid();
begin
  select * into v_job from ai.admin_ai_learning_generation_jobs
   where id = p_job_id for update;
  if not found then raise exception 'learning generation job not found' using errcode = 'P0002'; end if;
  if v_job.status = 'running' and v_job.lease_expires_at > now() then
    raise exception 'learning generation job lease is active' using errcode = '55P03';
  end if;
  if v_job.status not in ('pending','running') or v_job.claim_count >= 5
     or (v_job.next_attempt_at is not null and v_job.next_attempt_at > now()) then
    raise exception 'learning generation job cannot be claimed' using errcode = '22023';
  end if;
  update ai.admin_ai_learning_generation_jobs
     set status = 'running', claim_count = claim_count + 1,
         lease_generation = lease_generation + 1,
         lease_token_hash = extensions.digest(convert_to(v_token::text, 'UTF8'), 'sha256'),
         lease_expires_at = now() + interval '90 seconds', heartbeat_at = now(),
         started_at = coalesce(started_at, now()), updated_at = now()
   where id = p_job_id returning * into v_job;
  return jsonb_build_object(
    'job_id', v_job.id, 'lease_token', v_token,
    'lease_generation', v_job.lease_generation, 'cursor', v_job.cursor,
    'lease_expires_at', v_job.lease_expires_at
  );
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_fail(
  p_job_id uuid,
  p_lease_token uuid,
  p_lease_generation bigint,
  p_error_code text,
  p_failure_class text
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_job ai.admin_ai_learning_generation_jobs%rowtype; v_retry boolean;
begin
  if p_error_code is null or p_error_code !~ '^[a-z][a-z0-9_]{0,79}$'
     or p_failure_class not in ('transient','rate_limit','upstream_5xx','timeout','permanent','cancelled') then
    raise exception 'invalid learning worker failure' using errcode = '22023';
  end if;
  select * into v_job from ai.admin_ai_learning_generation_jobs
   where id = p_job_id and status = 'running'
     and lease_generation = p_lease_generation and lease_expires_at > now()
     and lease_token_hash = extensions.digest(convert_to(p_lease_token::text, 'UTF8'), 'sha256')
   for update;
  if not found then raise exception 'learning generation lease is stale' using errcode = '40001'; end if;
  v_retry := p_failure_class in ('transient','rate_limit','upstream_5xx','timeout')
    and v_job.retry_count < 4 and v_job.claim_count < 5;
  update ai.admin_ai_learning_generation_jobs
     set status = case when v_retry then 'pending' else 'failed' end,
         retry_count = retry_count + case when v_retry then 1 else 0 end,
         next_attempt_at = case when v_retry then
           now() + least(interval '30 minutes', interval '30 seconds' *
             power(2::numeric, least(retry_count, 5))) else null end,
         failure_class = p_failure_class, last_error_code = p_error_code,
         lease_token_hash = null, lease_expires_at = null,
         finished_at = case when v_retry then null else now() end, updated_at = now()
   where id = p_job_id returning * into v_job;
  return jsonb_build_object('id',v_job.id,'status',v_job.status,
    'retry_count',v_job.retry_count,'next_attempt_at',v_job.next_attempt_at,
    'failure_class',v_job.failure_class,'last_error_code',v_job.last_error_code);
end;
$fn$;

-- Keep the original exact-arity RPC for older callers and avoid a PostgREST
-- overload where a default fifth argument could make four-argument calls
-- ambiguous. New workers send the explicit failure class.
create or replace function public.admin_ai_learning_generation_job_fail(
  p_job_id uuid,
  p_lease_token uuid,
  p_lease_generation bigint,
  p_error_code text
)
returns jsonb language sql security definer set search_path = '' as $fn$
  select public.admin_ai_learning_generation_job_fail(
    p_job_id,p_lease_token,p_lease_generation,p_error_code,'permanent')
$fn$;

create or replace function public.admin_ai_learning_dispatch_authorize(p_token text)
returns boolean language sql stable security definer set search_path = '' as $fn$
  select coalesce(
    (select enabled and dispatcher_auth_hash is not null
       and dispatcher_auth_hash = extensions.digest(convert_to(coalesce(p_token,''), 'UTF8'),'sha256')
       and suspended_reason is null
     from ai.admin_ai_learning_dispatch_state where singleton), false)
$fn$;

create or replace function public.admin_ai_learning_dispatch_claim(
  p_job_id uuid default null,
  p_require_enabled boolean default false
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_state ai.admin_ai_learning_dispatch_state%rowtype;
  v_job_id uuid;
  v_dispatch_token uuid := extensions.gen_random_uuid();
  v_job_claim jsonb;
  v_size bigint;
begin
  select * into v_state from ai.admin_ai_learning_dispatch_state where singleton for update;
  if p_require_enabled and not v_state.enabled then return null; end if;
  v_size := pg_database_size(current_database());
  if v_size >= v_state.max_database_bytes then
    update ai.admin_ai_learning_dispatch_state
       set enabled = false, suspended_reason = 'database_size_limit',
           dispatch_generation = dispatch_generation + 1, dispatch_token_hash = null,
           dispatch_lease_expires_at = null, updated_at = now()
     where singleton;
    return null;
  end if;
  if v_state.suspended_reason is not null or
     (v_state.dispatch_lease_expires_at is not null and v_state.dispatch_lease_expires_at > now()) then
    return null;
  end if;
  if p_job_id is null then
    select id into v_job_id from ai.admin_ai_learning_generation_jobs
     where status in ('pending','running') and claim_count < 5
       and (next_attempt_at is null or next_attempt_at <= now())
       and (status <> 'running' or lease_expires_at is null or lease_expires_at <= now())
     order by created_at, id limit 1 for update skip locked;
  else
    v_job_id := p_job_id;
  end if;
  if v_job_id is null then return null; end if;
  update ai.admin_ai_learning_dispatch_state
     set dispatch_generation = dispatch_generation + 1,
         dispatch_token_hash = extensions.digest(convert_to(v_dispatch_token::text,'UTF8'),'sha256'),
         dispatch_lease_expires_at = now() + interval '120 seconds',
         dispatch_heartbeat_at = now(), last_dispatch_at = now(), updated_at = now()
   where singleton returning * into v_state;
  v_job_claim := public.admin_ai_learning_generation_job_claim(v_job_id);
  return v_job_claim || jsonb_build_object(
    'dispatch_token', v_dispatch_token,
    'dispatch_generation', v_state.dispatch_generation,
    'max_batches', v_state.max_batches_per_dispatch
  );
exception when others then
  update ai.admin_ai_learning_dispatch_state
     set dispatch_token_hash = null, dispatch_lease_expires_at = null,
         updated_at = now() where singleton
       and dispatch_token_hash = extensions.digest(convert_to(v_dispatch_token::text,'UTF8'),'sha256');
  raise;
end;
$fn$;

create or replace function public.admin_ai_learning_dispatch_heartbeat(
  p_token uuid, p_generation bigint
)
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  update ai.admin_ai_learning_dispatch_state
     set dispatch_heartbeat_at = now(), dispatch_lease_expires_at = now() + interval '120 seconds', updated_at = now()
   where singleton and dispatch_generation = p_generation
     and dispatch_lease_expires_at > now()
     and dispatch_token_hash = extensions.digest(convert_to(p_token::text,'UTF8'),'sha256');
  return found;
end;
$fn$;

create or replace function public.admin_ai_learning_dispatch_release(
  p_token uuid, p_generation bigint
)
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  update ai.admin_ai_learning_dispatch_state
     set dispatch_token_hash = null, dispatch_lease_expires_at = null, updated_at = now()
   where singleton and dispatch_generation = p_generation
     and dispatch_token_hash = extensions.digest(convert_to(p_token::text,'UTF8'),'sha256');
  return found;
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_yield(
  p_job_id uuid, p_lease_token uuid, p_lease_generation bigint
)
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  update ai.admin_ai_learning_generation_jobs
     set status = 'pending', lease_token_hash = null, lease_expires_at = null,
         next_attempt_at = null, updated_at = now()
   where id = p_job_id and status = 'running'
     and lease_generation = p_lease_generation and lease_expires_at > now()
     and lease_token_hash = extensions.digest(convert_to(p_lease_token::text,'UTF8'),'sha256');
  return found;
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_list(p_limit integer default 50)
returns setof jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  return query
  select jsonb_build_object(
    'id',j.id,'dataset_version',j.dataset_version,
    'generator_version',j.generator_version,'status',j.status,
    'cursor',j.cursor,'generated_count',j.generated_count,
    'inserted_count',j.inserted_count,'duplicate_count',j.duplicate_count,
    'claim_count',j.claim_count,'retry_count',j.retry_count,
    'next_attempt_at',j.next_attempt_at,'failure_class',j.failure_class,
    'last_batch_at',j.last_batch_at,'lease_generation',j.lease_generation,
    'heartbeat_at',j.heartbeat_at,'last_error_code',j.last_error_code,
    'created_at',j.created_at,'updated_at',j.updated_at
  )
  from ai.admin_ai_learning_generation_jobs j
  order by j.created_at desc,j.id desc
  limit greatest(1,least(coalesce(p_limit,50),100));
end;
$fn$;

create or replace function public.admin_ai_learning_scheduler_set_enabled(
  p_enabled boolean, p_project_url text default null, p_publishable_key text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_state ai.admin_ai_learning_dispatch_state%rowtype;
  v_url text := regexp_replace(coalesce(p_project_url,''), '/+$', '');
  v_job_id bigint;
  v_command text;
  v_token text;
  v_secret_id uuid;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  select * into v_state from ai.admin_ai_learning_dispatch_state where singleton for update;
  select jobid into v_job_id from cron.job where jobname = 'admin-ai-learning-dispatcher';
  if not p_enabled then
    if v_job_id is not null then perform cron.unschedule(v_job_id); end if;
    update ai.admin_ai_learning_dispatch_state
       set enabled = false, dispatch_generation = dispatch_generation + 1,
           dispatcher_auth_hash = null, dispatch_token_hash = null, dispatch_lease_expires_at = null,
           updated_at = now() where singleton;
    return jsonb_build_object('enabled',false,'scheduled',false);
  end if;
  if v_url !~ '^https://[a-z0-9-]+\.supabase\.co$'
     or p_publishable_key is null or length(p_publishable_key) not between 20 and 8192
     or p_publishable_key ~ '[[:space:]]' then
    raise exception 'invalid Supabase project configuration' using errcode = '22023';
  end if;
  if v_state.suspended_reason is not null then
    raise exception 'scheduler is suspended: %', v_state.suspended_reason using errcode = '55000';
  end if;
  v_token := encode(extensions.gen_random_bytes(32),'hex');
  select id into v_secret_id from vault.secrets where name = 'admin_ai_learning_project_url' limit 1;
  if v_secret_id is null then
    perform vault.create_secret(v_url,'admin_ai_learning_project_url','Admin AI learning dispatcher URL');
  else
    perform vault.update_secret(v_secret_id,v_url,'admin_ai_learning_project_url','Admin AI learning dispatcher URL');
  end if;
  select id into v_secret_id from vault.secrets where name = 'admin_ai_learning_publishable_key' limit 1;
  if v_secret_id is null then
    perform vault.create_secret(p_publishable_key,'admin_ai_learning_publishable_key','Public API key used only by the scheduled Edge request');
  else
    perform vault.update_secret(v_secret_id,p_publishable_key,'admin_ai_learning_publishable_key','Public API key used only by the scheduled Edge request');
  end if;
  select id into v_secret_id from vault.secrets where name = 'admin_ai_learning_dispatch_token' limit 1;
  if v_secret_id is null then
    perform vault.create_secret(v_token,'admin_ai_learning_dispatch_token','Rotating internal Admin AI dispatcher credential');
  else
    perform vault.update_secret(v_secret_id,v_token,'admin_ai_learning_dispatch_token','Rotating internal Admin AI dispatcher credential');
  end if;
  update ai.admin_ai_learning_dispatch_state
     set enabled = true,
         dispatcher_auth_hash = extensions.digest(convert_to(v_token,'UTF8'),'sha256'),
         dispatch_token_hash = null, dispatch_lease_expires_at = null,
         suspended_reason = null, updated_at = now() where singleton;
  v_command := $sql$select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'admin_ai_learning_project_url') || '/functions/v1/admin-ai-learning-dispatcher',
    headers := jsonb_build_object('Content-Type','application/json',
      'apikey',(select decrypted_secret from vault.decrypted_secrets where name = 'admin_ai_learning_publishable_key'),
      'x-admin-ai-dispatch-token',(select decrypted_secret from vault.decrypted_secrets where name = 'admin_ai_learning_dispatch_token')),
    body := '{}'::jsonb, timeout_milliseconds := 5000);$sql$;
  if v_job_id is not null then perform cron.unschedule(v_job_id); end if;
  perform cron.schedule('admin-ai-learning-dispatcher','* * * * *',v_command);
  return jsonb_build_object('enabled',true,'scheduled',true,'schedule','* * * * *');
end;
$fn$;

create or replace function public.admin_ai_learning_scheduler_set_limits(
  p_max_database_bytes bigint, p_max_batches_per_dispatch smallint
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_max_database_bytes not between 104857600 and 1073741824
     or p_max_batches_per_dispatch not between 1 and 4 then
    raise exception 'learning resource limits are out of range' using errcode = '22023';
  end if;
  update ai.admin_ai_learning_dispatch_state
     set max_database_bytes = p_max_database_bytes,
         max_batches_per_dispatch = p_max_batches_per_dispatch,
         suspended_reason = null, updated_at = now() where singleton;
  return jsonb_build_object('max_database_bytes',p_max_database_bytes,
    'max_batches_per_dispatch',p_max_batches_per_dispatch);
end;
$fn$;

create or replace function public.admin_ai_learning_scheduler_status()
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_state ai.admin_ai_learning_dispatch_state%rowtype; v_bytes bigint;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  select * into v_state from ai.admin_ai_learning_dispatch_state where singleton;
  v_bytes := pg_database_size(current_database());
  return jsonb_build_object(
    'enabled',v_state.enabled,'suspended_reason',v_state.suspended_reason,
    'database_bytes',v_bytes,'max_database_bytes',v_state.max_database_bytes,
    'database_limit_percent',round(100.0 * v_bytes / nullif(v_state.max_database_bytes,0),2),
    'max_batches_per_dispatch',v_state.max_batches_per_dispatch,
    'dispatch_lease_expires_at',v_state.dispatch_lease_expires_at,
    'dispatch_heartbeat_at',v_state.dispatch_heartbeat_at,
    'scheduled',exists(select 1 from cron.job where jobname='admin-ai-learning-dispatcher'),
    'scenarios_bytes',pg_total_relation_size('ai.admin_ai_learning_scenarios'::regclass),
    'utterances_bytes',pg_total_relation_size('ai.admin_ai_learning_utterances'::regclass),
    'batch_events_last_hour',(select count(*) from ai.admin_ai_learning_batch_events where happened_at >= now()-interval '1 hour'),
    'generated_last_hour',(select coalesce(sum(generated_count),0) from ai.admin_ai_learning_batch_events where happened_at >= now()-interval '1 hour'),
    'inserted_last_hour',(select coalesce(sum(inserted_count),0) from ai.admin_ai_learning_batch_events where happened_at >= now()-interval '1 hour'),
    'duplicates_last_hour',(select coalesce(sum(duplicate_count),0) from ai.admin_ai_learning_batch_events where happened_at >= now()-interval '1 hour'),
    'due_jobs',(select count(*) from ai.admin_ai_learning_generation_jobs where status in ('pending','running') and (next_attempt_at is null or next_attempt_at <= now()))
  );
end;
$fn$;

do $acl$
declare v_name text;
begin
  foreach v_name in array array[
    'admin_ai_learning_dispatch_authorize(text)',
    'admin_ai_learning_dispatch_claim(uuid,boolean)',
    'admin_ai_learning_dispatch_heartbeat(uuid,bigint)',
    'admin_ai_learning_dispatch_release(uuid,bigint)',
    'admin_ai_learning_generation_job_yield(uuid,uuid,bigint)',
    'admin_ai_learning_generation_job_claim(uuid)',
    'admin_ai_learning_generation_job_heartbeat(uuid,uuid,bigint)',
    'admin_ai_learning_generation_job_fail(uuid,uuid,bigint,text,text)'
    ,'admin_ai_learning_generation_job_fail(uuid,uuid,bigint,text)'
  ] loop
    execute format('revoke all on function public.%s from public, anon, authenticated',v_name);
    execute format('grant execute on function public.%s to service_role',v_name);
  end loop;
  revoke all on function public.admin_ai_learning_scheduler_set_enabled(boolean,text,text) from public,anon;
  revoke all on function public.admin_ai_learning_scheduler_set_limits(bigint,smallint) from public,anon;
  revoke all on function public.admin_ai_learning_scheduler_status() from public,anon;
  revoke all on function public.admin_ai_learning_generation_job_list(integer) from public,anon;
  grant execute on function public.admin_ai_learning_scheduler_set_enabled(boolean,text,text) to authenticated;
  grant execute on function public.admin_ai_learning_scheduler_set_limits(bigint,smallint) to authenticated;
  grant execute on function public.admin_ai_learning_scheduler_status() to authenticated;
  grant execute on function public.admin_ai_learning_generation_job_list(integer) to authenticated;
end;
$acl$;
