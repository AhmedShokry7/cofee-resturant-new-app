-- Resume interrupted read-only plans by re-reading authorized business data.
-- Arguments and result payloads remain absent; each attempt stores only its
-- state, bounded outcome code and result hash.

alter table public.admin_ai_agent_task_steps
  add column if not exists attempt_count integer not null default 0
    check (attempt_count between 0 and 100);

create table if not exists public.admin_ai_agent_task_step_attempts (
  id uuid primary key default extensions.gen_random_uuid(),
  step_id uuid not null references public.admin_ai_agent_task_steps(id)
    on delete cascade,
  attempt_number integer not null check (attempt_number between 0 and 100),
  state text not null check (state in (
    'running', 'pending_confirmation', 'completed', 'failed', 'blocked', 'cancelled'
  )),
  outcome_code text check (outcome_code is null or outcome_code ~ '^[a-z0-9_]{1,80}$'),
  result_hash text check (result_hash is null or result_hash ~ '^[a-f0-9]{64}$'),
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  unique (step_id, attempt_number)
);
create index if not exists ix_admin_ai_agent_step_attempts_step
  on public.admin_ai_agent_task_step_attempts(step_id, attempt_number);
alter table public.admin_ai_agent_task_step_attempts enable row level security;
revoke all on public.admin_ai_agent_task_step_attempts from public, anon, authenticated, service_role;

create or replace function public.admin_ai_agent_step_attempt_before_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.state = 'running' and old.state is distinct from 'running' then
    new.attempt_count := old.attempt_count + 1;
  end if;
  return new;
end;
$$;

create or replace function public.admin_ai_agent_step_attempt_after_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.state is distinct from new.state and new.attempt_count > 0 then
    if new.state = 'running' then
      insert into public.admin_ai_agent_task_step_attempts (
        step_id, attempt_number, state, outcome_code, result_hash,
        started_at, finished_at
      ) values (
        new.id, new.attempt_count, 'running', null, null,
        now(), null
      ) on conflict (step_id, attempt_number) do nothing;
    else
      update public.admin_ai_agent_task_step_attempts attempt
         set state = new.state,
             outcome_code = new.outcome_code,
             result_hash = new.result_hash,
             finished_at = case when new.state in (
               'pending_confirmation', 'completed', 'failed', 'blocked', 'cancelled'
             ) then now() else null end
       where attempt.step_id = new.id
         and attempt.attempt_number = new.attempt_count;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_admin_ai_agent_step_attempt_before
  on public.admin_ai_agent_task_steps;
create trigger trg_admin_ai_agent_step_attempt_before
before update of state on public.admin_ai_agent_task_steps
for each row execute function public.admin_ai_agent_step_attempt_before_update();
drop trigger if exists trg_admin_ai_agent_step_attempt_after
  on public.admin_ai_agent_task_steps;
create trigger trg_admin_ai_agent_step_attempt_after
after update of state on public.admin_ai_agent_task_steps
for each row execute function public.admin_ai_agent_step_attempt_after_update();

-- Completed read steps may be replayed only after an explicit resume
-- preparation. Attempt history preserves the prior result hash before the
-- same registered read is re-run against current authorized database state.
create or replace function public.admin_ai_agent_task_step_checkpoint(
  p_task_run_id uuid,
  p_step_key text,
  p_state text,
  p_outcome_code text default null,
  p_result_hash text default null,
  p_action_task_id uuid default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_step public.admin_ai_agent_task_steps%rowtype;
  v_run_id uuid;
  v_next text;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  if p_task_run_id is null or p_step_key is null or p_state is null
     or p_step_key !~ '^step_[a-z0-9_]{1,72}$'
     or p_state not in ('running', 'pending_confirmation', 'completed',
                        'failed', 'blocked', 'cancelled')
     or (p_outcome_code is not null and p_outcome_code !~ '^[a-z0-9_]{1,80}$')
     or (p_result_hash is not null and p_result_hash !~ '^[a-f0-9]{64}$') then
    raise exception 'invalid task step transition' using errcode = '22023';
  end if;
  select step.* into v_step
    from public.admin_ai_agent_task_steps step
   where step.task_run_id = p_task_run_id and step.step_key = p_step_key
   for update;
  if not found then
    raise exception 'task step not found' using errcode = 'P0002';
  end if;
  if p_action_task_id is not null and not exists (
    select 1 from public.admin_ai_tasks action_task
     where action_task.id = p_action_task_id
       and action_task.staff_user_id = (
         select task.staff_user_id from public.admin_ai_agent_task_runs task
          where task.id = p_task_run_id
       )
       and action_task.conversation_id = (
         select task.conversation_id from public.admin_ai_agent_task_runs task
          where task.id = p_task_run_id
       )
       and action_task.state = 'pending_confirmation'
  ) then
    raise exception 'pending action task scope mismatch' using errcode = '42501';
  end if;
  if v_step.state = 'completed' then
    if p_state = 'completed'
       and v_step.result_hash is not distinct from p_result_hash then
      return jsonb_build_object('step_key', p_step_key, 'state', v_step.state,
        'idempotent_replay', true, 'provenance', 'server_agent_task_execution');
    end if;
    if not (v_step.risk = 'read_only' and p_state = 'running') then
      raise exception 'completed task step is immutable' using errcode = '23505';
    end if;
    if v_step.attempt_count = 0 then
      insert into public.admin_ai_agent_task_step_attempts (
        step_id, attempt_number, state, outcome_code, result_hash,
        started_at, finished_at
      ) values (
        v_step.id, 0, 'completed', v_step.outcome_code, v_step.result_hash,
        coalesce(v_step.started_at, v_step.created_at), v_step.finished_at
      ) on conflict (step_id, attempt_number) do nothing;
    end if;
  end if;
  if not (
    (v_step.state = 'planned' and p_state in ('running', 'blocked', 'cancelled'))
    or (v_step.state = 'running' and p_state in (
      'running', 'pending_confirmation', 'completed', 'failed', 'blocked', 'cancelled'
    ))
    or (v_step.state in ('failed', 'blocked')
      and v_step.risk = 'read_only' and p_state = 'running')
    or (v_step.state = 'completed'
      and v_step.risk = 'read_only' and p_state = 'running')
  ) then
    raise exception 'task step transition denied' using errcode = '23514';
  end if;
  if p_state = 'running' and exists (
    select 1 from unnest(v_step.depends_on) dependency(step_key)
     where not exists (
       select 1 from public.admin_ai_agent_task_steps prerequisite
        where prerequisite.task_run_id = p_task_run_id
          and prerequisite.step_key = dependency.step_key
          and prerequisite.state = 'completed'
     )
  ) then
    raise exception 'task dependency is not complete' using errcode = '23514';
  end if;
  if v_step.state = 'running' and v_step.risk = 'write_preview'
     and p_state = 'running' then
    raise exception 'write preview step cannot be replayed while pending'
      using errcode = '23514';
  end if;
  if v_step.state = 'running' and p_state = 'running'
     and v_step.updated_at >= now() - interval '5 minutes' then
    raise exception 'task step is already claimed by an active invocation'
      using errcode = '23514';
  end if;
  if p_state = 'pending_confirmation' and v_step.risk <> 'write_preview' then
    raise exception 'read step cannot await confirmation' using errcode = '23514';
  end if;
  if p_state = 'running' and exists (
    select 1 from public.admin_ai_agent_task_runs run
     where run.id = p_task_run_id and run.state = 'cancelled'
  ) then
    raise exception 'agent task run was cancelled' using errcode = '23514';
  end if;
  update public.admin_ai_agent_task_steps step
     set state = p_state,
         outcome_code = p_outcome_code,
         result_hash = p_result_hash,
         action_task_id = coalesce(p_action_task_id, step.action_task_id),
         started_at = case when p_state = 'running'
           then coalesce(step.started_at, now()) else step.started_at end,
         finished_at = case when p_state in ('pending_confirmation', 'completed',
           'failed', 'blocked', 'cancelled') then now() else null end,
         updated_at = now()
   where step.id = v_step.id;
  select step.task_run_id into v_run_id
    from public.admin_ai_agent_task_steps step where step.id = v_step.id;
  perform public.admin_ai_agent_task_run_refresh(v_run_id);
  select step.state into v_next
    from public.admin_ai_agent_task_steps step where step.id = v_step.id;
  return jsonb_build_object('step_key', p_step_key, 'state', v_next,
    'provenance', 'server_agent_task_execution');
end;
$$;

-- Edge-only preparation verifies saved user-turn provenance, refuses all
-- write-preview plans, and reopens read steps so the same authorized tools can
-- rebuild context from current database state on a later invocation.
create or replace function public.admin_ai_agent_task_run_resume_prepare(
  p_staff_user_id uuid,
  p_task_run_id uuid,
  p_conversation_id text,
  p_request_message_hash text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_messages jsonb;
  v_request jsonb;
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
  if exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = v_run.id and step.state = 'running'
        and step.updated_at >= now() - interval '5 minutes') then
    raise exception 'agent task step is still active' using errcode = '23514';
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
  if not exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = v_run.id
        and step.state in ('planned', 'running', 'failed', 'blocked')) then
    raise exception 'agent task has no incomplete read steps' using errcode = '23514';
  end if;

  -- Preserve legacy completion hashes as attempt zero before replaying reads.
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
     and step.state = 'running'
     and step.updated_at < now() - interval '5 minutes';
  update public.admin_ai_agent_task_steps step
     set state = 'failed', outcome_code = 'resume_read_rebuild',
         finished_at = now(), updated_at = now()
   where step.task_run_id = v_run.id
     and step.risk = 'read_only'
     and step.state = 'blocked';

  perform public.admin_ai_agent_task_run_refresh(v_run.id);
  return jsonb_build_object(
    'task_id', v_run.id,
    'conversation_id', v_run.conversation_id,
    'request_message_ordinal', v_run.request_message_ordinal,
    'request_message_hash', v_run.request_message_hash,
    'state', (select run.state from public.admin_ai_agent_task_runs run
      where run.id = v_run.id),
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

-- A resumed model may only replay tool/dependency metadata already checkpointed
-- for this exact owner, saved user turn and task run. It cannot add a tool or
-- change a dependency while rebuilding read context.
create or replace function public.admin_ai_agent_task_plan_resume_checkpoint(
  p_staff_user_id uuid,
  p_conversation_id text,
  p_request_message_hash text,
  p_task_run_id uuid,
  p_steps jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_messages jsonb;
  v_request jsonb;
  v_step jsonb;
  v_existing public.admin_ai_agent_task_steps%rowtype;
  v_dependencies text[];
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  if p_staff_user_id is null or p_task_run_id is null
     or p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or p_request_message_hash is null
     or p_request_message_hash !~ '^[a-f0-9]{64}$'
     or jsonb_typeof(p_steps) is distinct from 'array'
     or jsonb_array_length(p_steps) not between 1 and 6 then
    raise exception 'invalid resumed plan' using errcode = '22023';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id
     and run.staff_user_id = p_staff_user_id
     and run.conversation_id = p_conversation_id
   for update;
  if not found or v_run.request_message_hash is distinct from p_request_message_hash
     or v_run.state = 'cancelled' then
    raise exception 'resumed task identity mismatch' using errcode = '42501';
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
       is distinct from p_request_message_hash then
    raise exception 'saved task request provenance changed' using errcode = '42501';
  end if;

  for v_step in select value from jsonb_array_elements(p_steps)
  loop
    if jsonb_typeof(v_step) is distinct from 'object'
       or v_step->>'step_key' !~ '^step_[a-z0-9_]{1,72}$'
       or v_step->>'tool_name' !~ '^[a-z][a-z0-9_]{1,79}$'
       or v_step->>'risk' is distinct from 'read_only'
       or (v_step ? 'depends_on' and
         (jsonb_typeof(v_step->'depends_on') is distinct from 'array'
           or jsonb_array_length(v_step->'depends_on') > 6)) then
      raise exception 'invalid resumed task step' using errcode = '22023';
    end if;
    select coalesce(array_agg(dependency.value), '{}') into v_dependencies
      from jsonb_array_elements_text(
        coalesce(v_step->'depends_on', '[]'::jsonb)
      ) as dependency(value);
    select step.* into v_existing
      from public.admin_ai_agent_task_steps step
     where step.task_run_id = v_run.id
       and step.step_key = v_step->>'step_key';
    if not found or v_existing.tool_name is distinct from v_step->>'tool_name'
       or v_existing.risk is distinct from 'read_only'
       or v_existing.depends_on is distinct from v_dependencies then
      raise exception 'resumed plan differs from saved server plan' using errcode = '23505';
    end if;
  end loop;
  return jsonb_build_object(
    'task_id', v_run.id, 'state', v_run.state,
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

create or replace function public.admin_ai_agent_task_runs_list(
  p_conversation_id text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80 then
    raise exception 'invalid conversation reference' using errcode = '22023';
  end if;
  if not exists (select 1 from public.admin_ai_conversations conversation
      where conversation.staff_user_id = v_uid
        and conversation.id = p_conversation_id) then
    raise exception 'conversation not found' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'task_id', task.id,
      'request_message_ordinal', task.request_message_ordinal,
      'state', task.state,
      'provenance', 'server_agent_task_execution',
      'created_at', task.created_at,
      'updated_at', task.updated_at,
      'cancelled_at', task.cancelled_at,
      'cancellation_reason', task.cancellation_reason,
      'steps', coalesce((
        select jsonb_agg(jsonb_build_object(
          'step_key', step.step_key,
          'tool', step.tool_name,
          'risk', step.risk,
          'depends_on', to_jsonb(step.depends_on),
          'state', step.state,
          'attempt_count', step.attempt_count,
          'outcome_code', step.outcome_code,
          'action_task_id', step.action_task_id,
          'receipt_verified', receipt.id is not null,
          'updated_at', step.updated_at
        ) order by step.created_at, step.step_key)
        from public.admin_ai_agent_task_steps step
        left join public.admin_ai_execution_receipts receipt
          on receipt.task_id = step.action_task_id
        where step.task_run_id = task.id
      ), '[]'::jsonb)
    ) order by task.created_at desc)
    from (
      select run.* from public.admin_ai_agent_task_runs run
       where run.staff_user_id = v_uid
         and run.conversation_id = p_conversation_id
       order by run.created_at desc limit 50
    ) task
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_ai_agent_step_attempt_before_update()
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_step_attempt_after_update()
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_run_resume_prepare(uuid, uuid, text, text)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_plan_resume_checkpoint(uuid, text, text, uuid, jsonb)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_runs_list(text)
  from public, anon;
grant execute on function public.admin_ai_agent_task_run_resume_prepare(uuid, uuid, text, text)
  to service_role;
grant execute on function public.admin_ai_agent_task_plan_resume_checkpoint(uuid, text, text, uuid, jsonb)
  to service_role;
grant execute on function public.admin_ai_agent_task_runs_list(text)
  to authenticated;
