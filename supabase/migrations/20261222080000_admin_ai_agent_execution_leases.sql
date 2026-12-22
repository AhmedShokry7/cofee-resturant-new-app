-- Fenced leases for server-owned Admin AI Agent task execution.
-- Conversation traces remain client-reported and are not worker state.
begin;

alter table public.admin_ai_agent_task_runs
  add column if not exists lease_owner_id uuid,
  add column if not exists lease_token_hash text,
  add column if not exists lease_generation bigint not null default 0,
  add column if not exists lease_expires_at timestamptz,
  add column if not exists lease_heartbeat_at timestamptz,
  add column if not exists lease_acquired_at timestamptz,
  add column if not exists lease_released_at timestamptz,
  add column if not exists lease_attempt_count integer not null default 0;

alter table public.admin_ai_agent_task_steps
  add column if not exists lease_generation bigint;

do $$
begin
  if not exists (select 1 from pg_constraint
      where conname = 'admin_ai_agent_run_lease_hash_check'
        and conrelid = 'public.admin_ai_agent_task_runs'::regclass) then
    alter table public.admin_ai_agent_task_runs
      add constraint admin_ai_agent_run_lease_hash_check
      check (lease_token_hash is null or lease_token_hash ~ '^[a-f0-9]{64}$');
  end if;
  if not exists (select 1 from pg_constraint
      where conname = 'admin_ai_agent_run_lease_generation_check'
        and conrelid = 'public.admin_ai_agent_task_runs'::regclass) then
    alter table public.admin_ai_agent_task_runs
      add constraint admin_ai_agent_run_lease_generation_check
      check (lease_generation >= 0 and lease_attempt_count between 0 and 5);
  end if;
end;
$$;

create index if not exists ix_admin_ai_agent_task_run_expired_lease
  on public.admin_ai_agent_task_runs (lease_expires_at)
  where state in ('running', 'partially_completed', 'blocked')
    and lease_expires_at is not null;

-- A token is never persisted in clear text. A new token and generation fence
-- off all responses from an expired worker. Reacquisition is allowed only for
-- explicit recovery of read-only plans.
create or replace function public.admin_ai_agent_task_lease_claim(
  p_task_run_id uuid,
  p_lease_owner_id uuid,
  p_lease_token text,
  p_explicit_read_resume boolean default false
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_token_hash text;
  v_generation bigint;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  if p_task_run_id is null or p_lease_owner_id is null
     or p_lease_token is null
     or p_lease_token !~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then
    raise exception 'invalid execution lease' using errcode = '22023';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id
   for update;
  if not found then
    raise exception 'agent task run not found' using errcode = 'P0002';
  end if;
  if v_run.state in ('cancelled', 'completed', 'pending_confirmation') then
    raise exception 'agent task run is terminal or awaiting confirmation'
      using errcode = '23514';
  end if;
  v_token_hash := encode(extensions.digest(
    convert_to(p_lease_token, 'UTF8'), 'sha256'), 'hex');

  if v_run.lease_owner_id = p_lease_owner_id
     and v_run.lease_token_hash = v_token_hash then
    update public.admin_ai_agent_task_runs run
       set lease_expires_at = now() + interval '90 seconds',
           lease_heartbeat_at = now(),
           updated_at = now()
     where run.id = p_task_run_id;
    return jsonb_build_object(
      'task_id', p_task_run_id,
      'lease_generation', v_run.lease_generation,
      'lease_expires_at', now() + interval '90 seconds',
      'provenance', 'server_agent_task_execution'
    );
  end if;

  if v_run.lease_expires_at > now() then
    raise exception 'agent task run lease is active' using errcode = '55P03';
  end if;
  if not p_explicit_read_resume and (
    v_run.lease_generation > 0 or exists (
      select 1 from public.admin_ai_agent_task_steps step
       where step.task_run_id = p_task_run_id
    )
  ) then
    raise exception 'expired task requires explicit recovery'
      using errcode = '23514';
  end if;
  if p_explicit_read_resume and (
    exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = p_task_run_id and step.risk <> 'read_only')
    or not exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = p_task_run_id
        and step.state in ('planned', 'running', 'failed', 'blocked'))
  ) then
    raise exception 'only incomplete read-only plans can be recovered'
      using errcode = '23514';
  end if;
  if v_run.lease_attempt_count >= 5 then
    raise exception 'agent task recovery attempt limit reached'
      using errcode = '23514';
  end if;

  v_generation := v_run.lease_generation + 1;
  update public.admin_ai_agent_task_runs run
     set lease_owner_id = p_lease_owner_id,
         lease_token_hash = v_token_hash,
         lease_generation = v_generation,
         lease_expires_at = now() + interval '90 seconds',
         lease_heartbeat_at = now(),
         lease_acquired_at = now(),
         lease_released_at = null,
         lease_attempt_count = run.lease_attempt_count + 1,
         updated_at = now()
   where run.id = p_task_run_id;
  return jsonb_build_object(
    'task_id', p_task_run_id,
    'lease_generation', v_generation,
    'lease_expires_at', now() + interval '90 seconds',
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

-- Acquire the run lease before any plan rows can be added or changed.
create or replace function public.admin_ai_agent_task_plan_checkpoint(
  p_staff_user_id uuid,
  p_conversation_id text,
  p_request_message_hash text,
  p_steps jsonb,
  p_lease_owner_id uuid,
  p_lease_token text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_messages jsonb;
  v_last_message jsonb;
  v_message_ordinal integer;
  v_task_run_id uuid;
  v_existing_hash text;
  v_lease jsonb;
  v_result jsonb;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  if p_staff_user_id is null or p_conversation_id is null
     or length(p_conversation_id) not between 1 and 80
     or p_request_message_hash is null
     or p_request_message_hash !~ '^[a-f0-9]{64}$'
     or jsonb_typeof(p_steps) is distinct from 'array'
     or jsonb_array_length(p_steps) not between 1 and 6 then
    raise exception 'invalid task checkpoint' using errcode = '22023';
  end if;
  if not exists (select 1 from identity.staff_members staff
      where staff.user_id = p_staff_user_id and staff.status = 'active') then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select conversation.messages into v_messages
    from public.admin_ai_conversations conversation
   where conversation.staff_user_id = p_staff_user_id
     and conversation.id = p_conversation_id;
  if v_messages is null or jsonb_array_length(v_messages) = 0 then
    raise exception 'owned conversation not found' using errcode = '42501';
  end if;
  v_last_message := v_messages->(jsonb_array_length(v_messages) - 1);
  if v_last_message->>'role' is distinct from 'user'
     or encode(extensions.digest(convert_to(
       coalesce(v_last_message->>'text', ''), 'UTF8'), 'sha256'), 'hex')
       is distinct from p_request_message_hash then
    raise exception 'request message is not the saved conversation turn'
      using errcode = '42501';
  end if;
  v_message_ordinal := jsonb_array_length(v_messages);

  insert into public.admin_ai_agent_task_runs (
    staff_user_id, conversation_id, request_message_ordinal,
    request_message_hash
  ) values (
    p_staff_user_id, p_conversation_id, v_message_ordinal,
    p_request_message_hash
  ) on conflict (staff_user_id, conversation_id, request_message_ordinal)
    do nothing;
  select run.id, run.request_message_hash
    into v_task_run_id, v_existing_hash
    from public.admin_ai_agent_task_runs run
   where run.staff_user_id = p_staff_user_id
     and run.conversation_id = p_conversation_id
     and run.request_message_ordinal = v_message_ordinal;
  if v_existing_hash is distinct from p_request_message_hash then
    raise exception 'idempotent task request mismatch' using errcode = '23505';
  end if;
  v_lease := public.admin_ai_agent_task_lease_claim(
    v_task_run_id, p_lease_owner_id, p_lease_token, false);
  v_result := public.admin_ai_agent_task_plan_checkpoint(
    p_staff_user_id, p_conversation_id, p_request_message_hash, p_steps);
  return v_result || jsonb_build_object(
    'lease_generation', v_lease->'lease_generation');
end;
$$;

-- Resume preparation validates the saved turn and plan first, then atomically
-- claims the expired run with a new fencing generation before reopening steps.
create or replace function public.admin_ai_agent_task_run_resume_prepare(
  p_staff_user_id uuid,
  p_task_run_id uuid,
  p_conversation_id text,
  p_request_message_hash text,
  p_lease_owner_id uuid,
  p_lease_token text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_messages jsonb;
  v_request jsonb;
  v_lease jsonb;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  if p_staff_user_id is null or p_task_run_id is null
     or p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or p_request_message_hash is null
     or p_request_message_hash !~ '^[a-f0-9]{64}$'
     or not exists (select 1 from identity.staff_members staff
       where staff.user_id = p_staff_user_id and staff.status = 'active') then
    raise exception 'active task owner required' using errcode = '42501';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id
     and run.staff_user_id = p_staff_user_id
     and run.conversation_id = p_conversation_id
   for update;
  if not found then
    raise exception 'agent task run not found' using errcode = '42501';
  end if;
  if v_run.state not in ('running', 'partially_completed', 'blocked') then
    raise exception 'agent task run is not resumable' using errcode = '23514';
  end if;
  if v_run.request_message_hash is distinct from p_request_message_hash then
    raise exception 'saved task request hash mismatch' using errcode = '42501';
  end if;
  if exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = v_run.id and step.risk <> 'read_only') then
    raise exception 'write plans require their confirmation lifecycle' using errcode = '23514';
  end if;
  if not exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = v_run.id
        and step.state in ('planned', 'running', 'failed', 'blocked')) then
    raise exception 'agent task has no incomplete read steps' using errcode = '23514';
  end if;

  select conversation.messages into v_messages
    from public.admin_ai_conversations conversation
   where conversation.staff_user_id = p_staff_user_id
     and conversation.id = p_conversation_id;
  if v_messages is null
     or jsonb_array_length(v_messages) < v_run.request_message_ordinal then
    raise exception 'saved task request is unavailable' using errcode = '42501';
  end if;
  v_request := v_messages->(v_run.request_message_ordinal - 1);
  if v_request->>'role' is distinct from 'user'
     or encode(extensions.digest(convert_to(
       coalesce(v_request->>'text', ''), 'UTF8'), 'sha256'), 'hex')
       is distinct from v_run.request_message_hash then
    raise exception 'saved task request provenance changed' using errcode = '42501';
  end if;

  v_lease := public.admin_ai_agent_task_lease_claim(
    v_run.id, p_lease_owner_id, p_lease_token, true);

  -- Preserve legacy completion hashes as attempt zero before rerunning reads.
  insert into public.admin_ai_agent_task_step_attempts (
    step_id, attempt_number, state, outcome_code, result_hash,
    started_at, finished_at
  )
  select step.id, 0, step.state, step.outcome_code, step.result_hash,
         coalesce(step.started_at, step.created_at), step.finished_at
    from public.admin_ai_agent_task_steps step
   where step.task_run_id = v_run.id
     and step.risk = 'read_only'
     and step.state in ('completed', 'failed', 'blocked')
     and step.attempt_count = 0
  on conflict (step_id, attempt_number) do nothing;
  update public.admin_ai_agent_task_steps step
     set state = 'failed', outcome_code = 'resume_read_rebuild',
         finished_at = now(), updated_at = now()
   where step.task_run_id = v_run.id
     and step.risk = 'read_only'
     and step.state in ('running', 'blocked');
  perform public.admin_ai_agent_task_run_refresh(v_run.id);
  return jsonb_build_object(
    'task_id', v_run.id,
    'conversation_id', v_run.conversation_id,
    'request_message_ordinal', v_run.request_message_ordinal,
    'request_message_hash', v_run.request_message_hash,
    'lease_generation', v_lease->'lease_generation',
    'state', (select run.state from public.admin_ai_agent_task_runs run
      where run.id = v_run.id),
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

-- Fence every resumed-plan write before it reaches the existing validator.
create or replace function public.admin_ai_agent_task_plan_resume_checkpoint(
  p_staff_user_id uuid,
  p_conversation_id text,
  p_request_message_hash text,
  p_task_run_id uuid,
  p_steps jsonb,
  p_lease_owner_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_lease jsonb;
  v_result jsonb;
begin
  v_lease := public.admin_ai_agent_task_lease_claim(
    p_task_run_id, p_lease_owner_id, p_lease_token, false);
  if (v_lease->>'lease_generation')::bigint is distinct from p_lease_generation then
    raise exception 'stale agent task lease generation' using errcode = '40001';
  end if;
  v_result := public.admin_ai_agent_task_plan_resume_checkpoint(
    p_staff_user_id, p_conversation_id, p_request_message_hash,
    p_task_run_id, p_steps);
  return v_result || jsonb_build_object('lease_generation', p_lease_generation);
end;
$$;

-- A step transition must present the current owner, secret token and monotonic
-- generation. Read retries stop after three starts; writes still cannot replay.
drop function if exists public.admin_ai_agent_task_step_checkpoint(
  uuid, text, text, text, text, uuid, uuid, text, bigint);
create or replace function public.admin_ai_agent_task_step_checkpoint(
  p_task_run_id uuid,
  p_step_key text,
  p_state text,
  p_outcome_code text,
  p_result_hash text,
  p_action_task_id uuid,
  p_lease_owner_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_step public.admin_ai_agent_task_steps%rowtype;
  v_lease jsonb;
  v_result jsonb;
begin
  v_lease := public.admin_ai_agent_task_lease_claim(
    p_task_run_id, p_lease_owner_id, p_lease_token, false);
  if (v_lease->>'lease_generation')::bigint is distinct from p_lease_generation then
    raise exception 'stale agent task lease generation' using errcode = '40001';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id
   for update;
  if not found or v_run.state = 'cancelled'
     or v_run.lease_owner_id is distinct from p_lease_owner_id
     or v_run.lease_generation is distinct from p_lease_generation then
    raise exception 'agent task step was superseded or cancelled'
      using errcode = '40001';
  end if;
  select step.* into v_step
    from public.admin_ai_agent_task_steps step
   where step.task_run_id = p_task_run_id and step.step_key = p_step_key
   for update;
  if not found then
    raise exception 'task step not found' using errcode = 'P0002';
  end if;
  if p_state = 'running' and v_step.state in ('planned', 'failed', 'blocked')
     and v_step.risk = 'read_only' and v_step.attempt_count >= 3 then
    raise exception 'read task step retry limit reached' using errcode = '23514';
  end if;
  v_result := public.admin_ai_agent_task_step_checkpoint(
    p_task_run_id, p_step_key, p_state, p_outcome_code,
    p_result_hash, p_action_task_id);
  if p_state = 'running' then
    update public.admin_ai_agent_task_steps step
       set lease_generation = p_lease_generation
     where step.task_run_id = p_task_run_id and step.step_key = p_step_key;
  end if;
  return v_result || jsonb_build_object('lease_generation', p_lease_generation);
end;
$$;

create or replace function public.admin_ai_agent_task_lease_heartbeat(
  p_task_run_id uuid,
  p_lease_owner_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_run public.admin_ai_agent_task_runs%rowtype;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id
   for update;
  if not found or v_run.state in ('cancelled', 'completed', 'pending_confirmation')
     or v_run.lease_owner_id is distinct from p_lease_owner_id
     or v_run.lease_generation is distinct from p_lease_generation
     or v_run.lease_token_hash is distinct from encode(extensions.digest(
       convert_to(coalesce(p_lease_token, ''), 'UTF8'), 'sha256'), 'hex')
     or v_run.lease_expires_at <= now() then
    raise exception 'agent task lease was lost' using errcode = '40001';
  end if;
  update public.admin_ai_agent_task_runs run
     set lease_expires_at = now() + interval '90 seconds',
         lease_heartbeat_at = now(), updated_at = now()
   where run.id = p_task_run_id;
  return jsonb_build_object(
    'task_id', p_task_run_id,
    'lease_generation', p_lease_generation,
    'lease_expires_at', now() + interval '90 seconds',
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

create or replace function public.admin_ai_agent_task_lease_release(
  p_task_run_id uuid,
  p_lease_owner_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_released boolean := false;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  update public.admin_ai_agent_task_runs run
     set lease_owner_id = null, lease_token_hash = null,
         lease_expires_at = null, lease_released_at = now(), updated_at = now()
   where run.id = p_task_run_id
     and run.state <> 'cancelled'
     and run.lease_owner_id = p_lease_owner_id
     and run.lease_generation = p_lease_generation
     and run.lease_token_hash = encode(extensions.digest(
       convert_to(coalesce(p_lease_token, ''), 'UTF8'), 'sha256'), 'hex');
  v_released := found;
  return jsonb_build_object(
    'task_id', p_task_run_id, 'released', v_released,
    'provenance', 'server_agent_task_execution');
end;
$$;

create or replace function public.admin_ai_agent_task_revoke_lease_on_cancel()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.state is distinct from 'cancelled' and new.state = 'cancelled' then
    new.lease_owner_id := null;
    new.lease_token_hash := null;
    new.lease_expires_at := null;
    new.lease_released_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists trg_admin_ai_agent_task_revoke_lease_on_cancel
  on public.admin_ai_agent_task_runs;
create trigger trg_admin_ai_agent_task_revoke_lease_on_cancel
before update of state on public.admin_ai_agent_task_runs
for each row execute function public.admin_ai_agent_task_revoke_lease_on_cancel();

-- Revoked legacy overloads prevent service-role callers from bypassing fencing.
revoke all on function public.admin_ai_agent_task_plan_checkpoint(uuid, text, text, jsonb)
  from public, anon, authenticated, service_role;
revoke all on function public.admin_ai_agent_task_step_checkpoint(uuid, text, text, text, text, uuid)
  from public, anon, authenticated, service_role;
revoke all on function public.admin_ai_agent_task_run_resume_prepare(uuid, uuid, text, text)
  from public, anon, authenticated, service_role;
revoke all on function public.admin_ai_agent_task_plan_resume_checkpoint(uuid, text, text, uuid, jsonb)
  from public, anon, authenticated, service_role;

revoke all on function public.admin_ai_agent_task_lease_claim(uuid, uuid, text, boolean)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_plan_checkpoint(uuid, text, text, jsonb, uuid, text)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_run_resume_prepare(uuid, uuid, text, text, uuid, text)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_plan_resume_checkpoint(uuid, text, text, uuid, jsonb, uuid, text, bigint)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_step_checkpoint(uuid, text, text, text, text, uuid, uuid, text, bigint)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_lease_heartbeat(uuid, uuid, text, bigint)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_lease_release(uuid, uuid, text, bigint)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_revoke_lease_on_cancel()
  from public, anon, authenticated, service_role;
grant execute on function public.admin_ai_agent_task_lease_claim(uuid, uuid, text, boolean)
  to service_role;
grant execute on function public.admin_ai_agent_task_plan_checkpoint(uuid, text, text, jsonb, uuid, text)
  to service_role;
grant execute on function public.admin_ai_agent_task_run_resume_prepare(uuid, uuid, text, text, uuid, text)
  to service_role;
grant execute on function public.admin_ai_agent_task_plan_resume_checkpoint(uuid, text, text, uuid, jsonb, uuid, text, bigint)
  to service_role;
grant execute on function public.admin_ai_agent_task_step_checkpoint(uuid, text, text, text, text, uuid, uuid, text, bigint)
  to service_role;
grant execute on function public.admin_ai_agent_task_lease_heartbeat(uuid, uuid, text, bigint)
  to service_role;
grant execute on function public.admin_ai_agent_task_lease_release(uuid, uuid, text, bigint)
  to service_role;

commit;
