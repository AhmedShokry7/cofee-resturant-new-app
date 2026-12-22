-- Server-owned checkpoints for the Admin Agent's multi-step execution loop.
-- Client conversation task traces remain a separate diagnostic source and
-- cannot create or update these rows.

create table if not exists public.admin_ai_agent_task_runs (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_user_id uuid not null,
  conversation_id text not null,
  request_message_ordinal integer not null check (request_message_ordinal between 1 and 100),
  request_message_hash text not null
    check (request_message_hash ~ '^[a-f0-9]{64}$'),
  state text not null default 'running' check (state in (
    'running', 'pending_confirmation', 'completed', 'partially_completed',
    'blocked', 'cancelled'
  )),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (staff_user_id, conversation_id)
    references public.admin_ai_conversations(staff_user_id, id) on delete cascade,
  unique (staff_user_id, conversation_id, request_message_ordinal)
);

create table if not exists public.admin_ai_agent_task_steps (
  id uuid primary key default extensions.gen_random_uuid(),
  task_run_id uuid not null references public.admin_ai_agent_task_runs(id)
    on delete cascade,
  step_key text not null check (step_key ~ '^step_[a-z0-9_]{1,72}$'),
  tool_name text not null check (tool_name ~ '^[a-z][a-z0-9_]{1,79}$'),
  risk text not null check (risk in ('read_only', 'write_preview')),
  depends_on text[] not null default '{}',
  state text not null default 'planned' check (state in (
    'planned', 'running', 'pending_confirmation', 'completed', 'failed',
    'blocked', 'cancelled'
  )),
  outcome_code text check (outcome_code is null or outcome_code ~ '^[a-z0-9_]{1,80}$'),
  result_hash text check (result_hash is null or result_hash ~ '^[a-f0-9]{64}$'),
  action_task_id uuid references public.admin_ai_tasks(id) on delete set null,
  created_at timestamptz not null default now(),
  started_at timestamptz,
  finished_at timestamptz,
  updated_at timestamptz not null default now(),
  unique (task_run_id, step_key),
  check (cardinality(depends_on) <= 6)
);

create index if not exists ix_admin_ai_agent_task_runs_owner
  on public.admin_ai_agent_task_runs
  (staff_user_id, conversation_id, created_at desc);
create index if not exists ix_admin_ai_agent_task_steps_run
  on public.admin_ai_agent_task_steps (task_run_id, created_at);
create unique index if not exists uq_admin_ai_agent_step_action_task
  on public.admin_ai_agent_task_steps (action_task_id)
  where action_task_id is not null;
alter table public.admin_ai_agent_task_runs enable row level security;
alter table public.admin_ai_agent_task_steps enable row level security;
revoke all on public.admin_ai_agent_task_runs from public, anon, authenticated;
revoke all on public.admin_ai_agent_task_steps from public, anon, authenticated;

create or replace function public.admin_ai_agent_task_run_refresh(p_task_run_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_state text;
  v_count integer;
  v_pending integer;
  v_active integer;
  v_success integer;
  v_failure integer;
  v_cancelled integer;
begin
  select count(*),
         count(*) filter (where step.state = 'pending_confirmation'),
         count(*) filter (where step.state in ('planned', 'running')),
         count(*) filter (where step.state = 'completed'),
         count(*) filter (where step.state in ('failed', 'blocked')),
         count(*) filter (where step.state = 'cancelled')
    into v_count, v_pending, v_active, v_success, v_failure, v_cancelled
    from public.admin_ai_agent_task_steps step
   where step.task_run_id = p_task_run_id;
  if v_count = 0 then return; end if;
  v_state := case
    when v_pending > 0 then 'pending_confirmation'
    when v_active > 0 then 'running'
    when v_failure > 0 and v_success > 0 then 'partially_completed'
    when v_failure > 0 then 'blocked'
    when v_cancelled = v_count then 'cancelled'
    when v_cancelled > 0 then 'partially_completed'
    else 'completed'
  end;
  update public.admin_ai_agent_task_runs
     set state = v_state, updated_at = now()
   where id = p_task_run_id;
end;
$$;

-- This function is only callable by the Edge Function's service role. It
-- verifies the active staff owner and binds the checkpoint to the last saved
-- user message, while persisting tool/step metadata only (never arguments or
-- business result payloads).
create or replace function public.admin_ai_agent_task_plan_checkpoint(
  p_staff_user_id uuid,
  p_conversation_id text,
  p_request_message_hash text,
  p_steps jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_messages jsonb;
  v_last_message jsonb;
  v_message_ordinal integer;
  v_existing_hash text;
  v_task_run_id uuid;
  v_step jsonb;
  v_step_key text;
  v_tool_name text;
  v_risk text;
  v_depends_on text[];
  v_existing public.admin_ai_agent_task_steps%rowtype;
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
  if not exists (
    select 1 from identity.staff_members staff
     where staff.user_id = p_staff_user_id and staff.status = 'active'
  ) then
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
     or encode(extensions.digest(
       convert_to(coalesce(v_last_message->>'text', ''), 'UTF8'), 'sha256'
     ), 'hex') is distinct from p_request_message_hash then
    raise exception 'request message is not the saved conversation turn'
      using errcode = '42501';
  end if;
  v_message_ordinal := jsonb_array_length(v_messages);

  insert into public.admin_ai_agent_task_runs (
    staff_user_id, conversation_id, request_message_ordinal, request_message_hash
  ) values (p_staff_user_id, p_conversation_id, v_message_ordinal,
            p_request_message_hash)
  on conflict (staff_user_id, conversation_id, request_message_ordinal) do nothing;
  select task.id into v_task_run_id
    from public.admin_ai_agent_task_runs task
   where task.staff_user_id = p_staff_user_id
     and task.conversation_id = p_conversation_id
       and task.request_message_ordinal = v_message_ordinal;
  select task.request_message_hash into v_existing_hash
    from public.admin_ai_agent_task_runs task where task.id = v_task_run_id;
  if v_existing_hash is distinct from p_request_message_hash then
    raise exception 'idempotent task request mismatch' using errcode = '23505';
  end if;

  for v_step in select value from jsonb_array_elements(p_steps)
  loop
    if jsonb_typeof(v_step) is distinct from 'object'
       or v_step->>'step_key' is null
       or v_step->>'step_key' !~ '^step_[a-z0-9_]{1,72}$'
       or v_step->>'tool_name' is null
       or v_step->>'tool_name' !~ '^[a-z][a-z0-9_]{1,79}$'
       or v_step->>'risk' is null
       or v_step->>'risk' not in ('read_only', 'write_preview')
       or (v_step ? 'depends_on' and
           (jsonb_typeof(v_step->'depends_on') is distinct from 'array'
            or jsonb_array_length(v_step->'depends_on') > 6)) then
      raise exception 'invalid task step' using errcode = '22023';
    end if;
    v_step_key := v_step->>'step_key';
    v_tool_name := v_step->>'tool_name';
    v_risk := v_step->>'risk';
    select coalesce(array_agg(dependency.value), '{}') into v_depends_on
      from jsonb_array_elements_text(coalesce(v_step->'depends_on', '[]'::jsonb))
        as dependency(value);
    if exists (
      select 1 from unnest(v_depends_on) dependency
       where dependency !~ '^step_[a-z0-9_]{1,72}$'
          or dependency = v_step_key
    ) then
      raise exception 'invalid task dependency' using errcode = '22023';
    end if;

    insert into public.admin_ai_agent_task_steps (
      task_run_id, step_key, tool_name, risk, depends_on
    ) values (
      v_task_run_id, v_step_key, v_tool_name, v_risk, v_depends_on
    ) on conflict (task_run_id, step_key) do nothing;
    select step.* into v_existing
      from public.admin_ai_agent_task_steps step
     where step.task_run_id = v_task_run_id and step.step_key = v_step_key;
    if v_existing.tool_name is distinct from v_tool_name
       or v_existing.risk is distinct from v_risk
       or v_existing.depends_on is distinct from v_depends_on then
      raise exception 'idempotent task step mismatch' using errcode = '23505';
    end if;
  end loop;
  perform public.admin_ai_agent_task_run_refresh(v_task_run_id);
  return jsonb_build_object(
    'task_id', v_task_run_id,
    'state', (select task.state from public.admin_ai_agent_task_runs task
      where task.id = v_task_run_id),
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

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
    if p_state = 'completed' and v_step.result_hash is not distinct from p_result_hash then
      return jsonb_build_object('step_key', p_step_key, 'state', v_step.state,
        'idempotent_replay', true, 'provenance', 'server_agent_task_execution');
    end if;
    raise exception 'completed task step is immutable' using errcode = '23505';
  end if;
  if not (
    (v_step.state = 'planned' and p_state in ('running', 'blocked', 'cancelled'))
    or (v_step.state = 'running' and p_state in (
      'running', 'pending_confirmation', 'completed', 'failed', 'blocked', 'cancelled'
    ))
    or (v_step.state = 'failed' and v_step.risk = 'read_only' and p_state = 'running')
  ) then
    raise exception 'task step transition denied' using errcode = '23514';
  end if;
  if p_state = 'running' and exists (
    select 1
      from unnest(v_step.depends_on) dependency(step_key)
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
  if p_state = 'pending_confirmation' and v_step.risk <> 'write_preview' then
    raise exception 'read step cannot await confirmation' using errcode = '23514';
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
  select task.state into v_next from public.admin_ai_agent_task_steps task
   where task.id = v_step.id;
  return jsonb_build_object('step_key', p_step_key, 'state', v_next,
    'provenance', 'server_agent_task_execution');
end;
$$;

create or replace function public.admin_ai_agent_task_runs_list(
  p_conversation_id text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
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
      'state', task.state,
      'provenance', 'server_agent_task_execution',
      'created_at', task.created_at,
      'updated_at', task.updated_at,
      'steps', coalesce((
        select jsonb_agg(jsonb_build_object(
          'step_key', step.step_key,
          'tool', step.tool_name,
          'risk', step.risk,
          'depends_on', to_jsonb(step.depends_on),
          'state', step.state,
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

create or replace function public.admin_ai_agent_task_activity_summary(
  p_conversation_limit integer default 30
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
  if p_conversation_limit is null or p_conversation_limit not between 1 and 100 then
    raise exception 'invalid conversation limit' using errcode = '22023';
  end if;
  return (
    with recent_conversations as (
      select conversation.id
        from public.admin_ai_conversations conversation
       where conversation.staff_user_id = v_uid
       order by conversation.updated_at desc limit p_conversation_limit
    ), owned_runs as (
      select run.* from public.admin_ai_agent_task_runs run
       join recent_conversations conversation
         on conversation.id = run.conversation_id
       where run.staff_user_id = v_uid
    ), run_counts as (
      select count(*) as total,
        count(*) filter (where run.state = 'completed') as completed,
        count(*) filter (where run.state = 'partially_completed') as partial,
        count(*) filter (where run.state = 'blocked') as blocked,
        count(*) filter (where run.state = 'pending_confirmation') as pending,
        count(*) filter (where run.state = 'running') as running
      from owned_runs run
    ), step_counts as (
      select count(*) as total,
        count(*) filter (where step.state = 'completed') as completed,
        count(*) filter (where step.state in ('failed', 'blocked')) as failed,
        count(*) filter (where step.state = 'pending_confirmation') as pending
      from public.admin_ai_agent_task_steps step
      join owned_runs run on run.id = step.task_run_id
    )
    select jsonb_build_object(
      'provenance', 'server_agent_task_execution',
      'conversations', (select count(*) from recent_conversations),
      'runs', run_counts.total,
      'completed', run_counts.completed,
      'partial', run_counts.partial,
      'blocked', run_counts.blocked,
      'pending', run_counts.pending,
      'running', run_counts.running,
      'steps', step_counts.total,
      'completed_steps', step_counts.completed,
      'failed_steps', step_counts.failed,
      'pending_steps', step_counts.pending
    ) from run_counts cross join step_counts
  );
end;
$$;

create or replace function public.admin_ai_agent_task_receipt_sync()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_run_id uuid;
begin
  update public.admin_ai_agent_task_steps step
     set state = 'completed',
         outcome_code = 'verified_receipt',
         result_hash = encode(extensions.digest(convert_to(
           jsonb_build_object('operation', new.operation, 'record_id', new.record_id,
             'status', new.status, 'branch_id', new.branch_id)::text, 'UTF8'
         ), 'sha256'), 'hex'),
         finished_at = now(), updated_at = now()
   where step.action_task_id = new.task_id
     and step.state = 'pending_confirmation'
  returning step.task_run_id into v_run_id;
  if v_run_id is not null then
    perform public.admin_ai_agent_task_run_refresh(v_run_id);
  end if;
  return new;
end;
$$;

drop trigger if exists trg_admin_ai_agent_task_receipt_sync
  on public.admin_ai_execution_receipts;
create trigger trg_admin_ai_agent_task_receipt_sync
after insert on public.admin_ai_execution_receipts
for each row execute function public.admin_ai_agent_task_receipt_sync();

create or replace function public.admin_ai_agent_task_cancel_sync()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_run_id uuid;
begin
  if new.state = 'cancelled' and old.state is distinct from new.state then
    update public.admin_ai_agent_task_steps step
       set state = 'cancelled', outcome_code = 'action_cancelled',
           finished_at = now(), updated_at = now()
     where step.action_task_id = new.id and step.state = 'pending_confirmation'
    returning step.task_run_id into v_run_id;
    if v_run_id is not null then
      perform public.admin_ai_agent_task_run_refresh(v_run_id);
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_admin_ai_agent_task_cancel_sync on public.admin_ai_tasks;
create trigger trg_admin_ai_agent_task_cancel_sync
after update of state on public.admin_ai_tasks
for each row execute function public.admin_ai_agent_task_cancel_sync();

revoke all on function public.admin_ai_agent_task_run_refresh(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_plan_checkpoint(uuid, text, text, jsonb)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_step_checkpoint(uuid, text, text, text, text, uuid)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_runs_list(text)
  from public, anon;
revoke all on function public.admin_ai_agent_task_activity_summary(integer)
  from public, anon;
revoke all on function public.admin_ai_agent_task_receipt_sync()
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_cancel_sync()
  from public, anon, authenticated;
grant execute on function public.admin_ai_agent_task_plan_checkpoint(uuid, text, text, jsonb)
  to service_role;
grant execute on function public.admin_ai_agent_task_step_checkpoint(uuid, text, text, text, text, uuid)
  to service_role;
grant execute on function public.admin_ai_agent_task_runs_list(text)
  to authenticated;
grant execute on function public.admin_ai_agent_task_activity_summary(integer)
  to authenticated;
