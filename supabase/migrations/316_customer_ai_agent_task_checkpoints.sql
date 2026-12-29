-- Customer Agent durable, content-minimized plan checkpoints. Business reads
-- remain caller-JWT RPCs; a checkpoint never stores tool arguments or results.
create table if not exists public.customer_ai_agent_task_runs (
  id uuid primary key default extensions.gen_random_uuid(),
  customer_id uuid not null references auth.users(id) on delete cascade,
  branch_id uuid not null,
  conversation_id uuid not null references ai.assistant_conversations(id) on delete cascade,
  request_message_hash text not null check (request_message_hash ~ '^[a-f0-9]{64}$'),
  execution_id uuid not null,
  execution_generation bigint not null default 1 check (execution_generation > 0),
  state text not null default 'running' check (state in (
    'running', 'completed', 'partially_completed', 'blocked', 'cancelled'
  )),
  result_text text check (result_text is null or length(result_text) <= 4000),
  result_sources jsonb not null default '[]'::jsonb check (
    jsonb_typeof(result_sources) = 'array'
    and jsonb_array_length(result_sources) <= 12
  ),
  cancel_requested_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.customer_ai_agent_task_steps (
  id uuid primary key default extensions.gen_random_uuid(),
  task_run_id uuid not null references public.customer_ai_agent_task_runs(id)
    on delete cascade,
  step_key text not null check (step_key ~ '^step_[a-z0-9_]{1,72}$'),
  tool_name text not null check (tool_name in (
    'search_current_shop_knowledge', 'search_branch_products',
    'read_my_cart', 'compare_branch_products'
  )),
  depends_on text[] not null default '{}',
  state text not null default 'planned' check (state in (
    'planned', 'running', 'completed', 'failed', 'blocked', 'cancelled'
  )),
  outcome_code text check (
    outcome_code is null or outcome_code ~ '^[a-z0-9_]{1,80}$'
  ),
  result_hash text check (result_hash is null or result_hash ~ '^[a-f0-9]{64}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (task_run_id, step_key),
  check (cardinality(depends_on) <= 6)
);

create index if not exists ix_customer_ai_agent_task_runs_owner
  on public.customer_ai_agent_task_runs (customer_id, updated_at desc);
create index if not exists ix_customer_ai_agent_task_steps_run
  on public.customer_ai_agent_task_steps (task_run_id, created_at);
alter table public.customer_ai_agent_task_runs enable row level security;
alter table public.customer_ai_agent_task_steps enable row level security;
revoke all on public.customer_ai_agent_task_runs from public, anon, authenticated;
revoke all on public.customer_ai_agent_task_steps from public, anon, authenticated;

-- Turning memory off is an immediate deletion boundary for its task records.
create or replace function public.customer_ai_agent_task_clear_on_opt_out()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if old.memory_enabled and not new.memory_enabled then
    delete from public.customer_ai_agent_task_runs run
     where run.customer_id = new.customer_id;
  end if;
  return new;
end;
$fn$;
revoke all on function public.customer_ai_agent_task_clear_on_opt_out()
  from public, anon, authenticated;
drop trigger if exists trg_customer_ai_agent_task_clear_on_opt_out
  on ai.assistant_memory_consent;
create trigger trg_customer_ai_agent_task_clear_on_opt_out
after update of memory_enabled on ai.assistant_memory_consent
for each row execute function public.customer_ai_agent_task_clear_on_opt_out();

create or replace function public.customer_ai_agent_task_plan_checkpoint(
  p_task_run_id uuid,
  p_execution_id uuid,
  p_branch_id uuid,
  p_conversation_id uuid,
  p_request_message_hash text,
  p_steps jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_customer uuid := auth.uid();
  v_run public.customer_ai_agent_task_runs%rowtype;
  v_step jsonb;
  v_step_key text;
  v_tool text;
  v_depends text[];
begin
  if v_customer is null or auth.role() <> 'authenticated' then
    raise exception 'customer session required' using errcode = '42501';
  end if;
  if p_execution_id is null or p_branch_id is null or p_conversation_id is null
     or p_request_message_hash is null
     or p_request_message_hash !~ '^[a-f0-9]{64}$'
     or jsonb_typeof(p_steps) is distinct from 'array'
     or jsonb_array_length(p_steps) not between 1 and 6 then
    raise exception 'invalid customer task checkpoint' using errcode = '22023';
  end if;
  if not exists (
    select 1 from ai.assistant_memory_consent consent
     where consent.customer_id = v_customer
       and consent.memory_enabled = true
  ) then
    raise exception 'customer task persistence requires memory consent'
      using errcode = '42501';
  end if;
  if not exists (
    select 1 from core.branches branch
     where branch.id = p_branch_id and branch.is_active = true
  ) then
    raise exception 'customer branch is not active' using errcode = '22023';
  end if;
  if not exists (
    select 1 from ai.assistant_conversations conversation
     where conversation.id = p_conversation_id
       and conversation.customer_id = v_customer
  ) then
    raise exception 'customer conversation not found' using errcode = '42501';
  end if;

  if p_task_run_id is null then
    insert into public.customer_ai_agent_task_runs (
      customer_id, execution_id, branch_id, conversation_id,
      request_message_hash
    ) values (
      v_customer, p_execution_id, p_branch_id, p_conversation_id,
      p_request_message_hash
    ) returning * into v_run;
  else
    select run.* into v_run
      from public.customer_ai_agent_task_runs run
     where run.id = p_task_run_id and run.customer_id = v_customer
     for update;
    if not found or v_run.branch_id <> p_branch_id
       or v_run.request_message_hash <> p_request_message_hash
       or v_run.conversation_id is distinct from p_conversation_id
       or v_run.state = 'cancelled'
       or v_run.state = 'completed'
       or v_run.cancel_requested_at is not null then
      raise exception 'customer task resume not allowed' using errcode = '42501';
    end if;
    if v_run.state = 'running'
       and v_run.execution_id is distinct from p_execution_id
       and v_run.updated_at > clock_timestamp() - interval '120 seconds' then
      raise exception 'customer task execution is active' using errcode = '55P03';
    end if;
    update public.customer_ai_agent_task_runs run
       set state = 'running',
           result_text = null,
           result_sources = '[]'::jsonb,
           execution_id = p_execution_id,
           execution_generation = case
             when run.execution_id is distinct from p_execution_id
               then run.execution_generation + 1
             else run.execution_generation end,
           updated_at = clock_timestamp()
     where run.id = v_run.id returning * into v_run;
  end if;

  for v_step in select item.value from jsonb_array_elements(p_steps) as item(value)
  loop
    v_step_key := v_step->>'step_key';
    v_tool := v_step->>'tool_name';
    if v_step_key is null or v_step_key !~ '^step_[a-z0-9_]{1,72}$'
       or v_tool is null
       or v_tool not in (
         'search_current_shop_knowledge', 'search_branch_products',
         'read_my_cart', 'compare_branch_products'
       )
       or jsonb_typeof(v_step->'depends_on') is distinct from 'array'
       or jsonb_array_length(v_step->'depends_on') > 6 then
      raise exception 'invalid customer task step' using errcode = '22023';
    end if;
    select coalesce(array_agg(value), '{}'::text[])
      into v_depends
      from jsonb_array_elements_text(v_step->'depends_on');
    if exists (
      select 1
        from public.customer_ai_agent_task_steps existing
       where existing.task_run_id = v_run.id
         and existing.step_key = v_step_key
         and existing.state = 'completed'
         and (existing.tool_name <> v_tool or existing.depends_on <> v_depends)
    ) then
      raise exception 'completed customer task step cannot be replanned'
        using errcode = '22023';
    end if;
    insert into public.customer_ai_agent_task_steps (
      task_run_id, step_key, tool_name, depends_on
    ) values (v_run.id, v_step_key, v_tool, v_depends)
    on conflict (task_run_id, step_key) do update
      set tool_name = excluded.tool_name,
          depends_on = excluded.depends_on,
          state = case
            when public.customer_ai_agent_task_steps.state = 'completed'
              then 'completed' else 'planned' end,
          outcome_code = case
            when public.customer_ai_agent_task_steps.state = 'completed'
              then public.customer_ai_agent_task_steps.outcome_code else null end,
          result_hash = case
            when public.customer_ai_agent_task_steps.state = 'completed'
              then public.customer_ai_agent_task_steps.result_hash else null end,
          updated_at = clock_timestamp();
  end loop;

  if exists (
    select 1
      from jsonb_array_elements(p_steps) as item(value)
      cross join lateral jsonb_array_elements_text(item.value->'depends_on')
        as dependency(value)
     where dependency.value = item.value->>'step_key'
        or not exists (
          select 1 from jsonb_array_elements(p_steps) as candidate(value)
           where candidate.value->>'step_key' = dependency.value
        )
  ) then
    raise exception 'customer task dependency is invalid' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'task_id', v_run.id,
    'state', v_run.state,
    'provenance', 'server_customer_agent_task_execution'
  );
end;
$fn$;

create or replace function public.customer_ai_agent_task_step_checkpoint(
  p_task_run_id uuid,
  p_execution_id uuid,
  p_step_key text,
  p_state text,
  p_outcome_code text default null,
  p_result_hash text default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_customer uuid := auth.uid();
  v_run_state text;
  v_cancel_requested boolean;
begin
  if v_customer is null or auth.role() <> 'authenticated' then
    raise exception 'customer session required' using errcode = '42501';
  end if;
  if p_execution_id is null or p_state is null
     or p_state not in ('running', 'completed', 'failed', 'blocked')
     or p_outcome_code is not null
       and p_outcome_code !~ '^[a-z0-9_]{1,80}$'
     or p_result_hash is not null and p_result_hash !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid customer task outcome' using errcode = '22023';
  end if;

  select run.state, run.cancel_requested_at is not null
    into v_run_state, v_cancel_requested
    from public.customer_ai_agent_task_runs run
   where run.id = p_task_run_id and run.customer_id = v_customer
     and run.execution_id = p_execution_id
   for update;
  if not found or v_run_state <> 'running' then
    raise exception 'customer task is not running' using errcode = '42501';
  end if;
  if v_cancel_requested then
    update public.customer_ai_agent_task_steps step
       set state = 'cancelled', outcome_code = 'owner_requested', updated_at = clock_timestamp()
     where step.task_run_id = p_task_run_id
       and step.state in ('planned', 'running');
    update public.customer_ai_agent_task_runs run
       set state = 'cancelled', cancelled_at = clock_timestamp(), updated_at = clock_timestamp()
     where run.id = p_task_run_id and run.customer_id = v_customer;
    return jsonb_build_object(
      'task_id', p_task_run_id, 'state', 'cancelled',
      'cancelled', true,
      'provenance', 'server_customer_agent_task_execution'
    );
  end if;

  update public.customer_ai_agent_task_steps step
     set state = p_state,
         outcome_code = p_outcome_code,
         result_hash = p_result_hash,
         updated_at = clock_timestamp()
    from public.customer_ai_agent_task_runs run
   where step.task_run_id = p_task_run_id
     and step.step_key = p_step_key
     and run.id = step.task_run_id
     and run.customer_id = v_customer
     and run.state = 'running';
  if not found then
    raise exception 'customer task step not found' using errcode = '42501';
  end if;

  select case
    when bool_or(step.state in ('failed', 'blocked'))
      and bool_or(step.state = 'completed') then 'partially_completed'
    when bool_or(step.state in ('failed', 'blocked')) then 'blocked'
    -- Tool completion is not task completion. Keep the run leased until the
    -- final assistant answer is durably checkpointed below.
    when bool_and(step.state = 'completed') then 'running'
    else 'running'
  end into v_run_state
    from public.customer_ai_agent_task_steps step
   where step.task_run_id = p_task_run_id;
  update public.customer_ai_agent_task_runs run
     set state = v_run_state, updated_at = clock_timestamp()
   where run.id = p_task_run_id and run.customer_id = v_customer;
  return jsonb_build_object(
    'task_id', p_task_run_id,
    'state', v_run_state,
    'provenance', 'server_customer_agent_task_execution'
  );
end;
$fn$;

create or replace function public.customer_ai_agent_task_result_checkpoint(
  p_task_run_id uuid,
  p_execution_id uuid,
  p_state text,
  p_text text,
  p_sources jsonb default '[]'::jsonb,
  p_log_transcript boolean default false
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_customer uuid := auth.uid();
  v_run public.customer_ai_agent_task_runs%rowtype;
  v_memory_enabled boolean;
  v_message_id uuid;
begin
  if v_customer is null or auth.role() <> 'authenticated' then
    raise exception 'customer session required' using errcode = '42501';
  end if;
  if p_state not in ('completed', 'partially_completed', 'blocked')
     or btrim(coalesce(p_text, '')) = '' or length(p_text) > 4000
     or jsonb_typeof(p_sources) is distinct from 'array'
     or jsonb_array_length(p_sources) > 12 then
    raise exception 'invalid customer task result' using errcode = '22023';
  end if;
  select consent.memory_enabled into v_memory_enabled
    from ai.assistant_memory_consent consent
   where consent.customer_id = v_customer
   for share;
  if v_memory_enabled is distinct from true then
    raise exception 'customer task persistence requires memory consent'
      using errcode = '42501';
  end if;
  select run.* into v_run
    from public.customer_ai_agent_task_runs run
   where run.id = p_task_run_id
     and run.customer_id = v_customer
     and run.execution_id = p_execution_id
   for update;
  if not found or v_run.state not in ('running', 'partially_completed', 'blocked')
     or v_run.cancel_requested_at is not null then
    raise exception 'customer task result checkpoint not allowed'
      using errcode = '42501';
  end if;
  if p_state = 'completed' and exists (
    select 1 from public.customer_ai_agent_task_steps step
     where step.task_run_id = v_run.id and step.state <> 'completed'
  ) then
    raise exception 'incomplete customer steps cannot be completed'
      using errcode = '22023';
  end if;
  update public.customer_ai_agent_task_runs run
     set state = p_state,
         result_text = btrim(p_text),
         result_sources = p_sources,
         updated_at = clock_timestamp()
   where run.id = v_run.id
   returning * into v_run;
  if p_log_transcript then
    select logged.message_id into v_message_id
      from public.assistant_log_message(
        p_role => 'assistant',
        p_text => btrim(p_text),
        p_conversation_id => v_run.conversation_id,
        p_sources => p_sources,
        p_topic => 'customer_agent'
      ) as logged;
    if v_message_id is null then
      raise exception 'customer task transcript checkpoint failed'
        using errcode = '42501';
    end if;
  end if;
  return jsonb_build_object(
    'task_id', v_run.id,
    'state', v_run.state,
    'result_text', v_run.result_text,
    'result_sources', v_run.result_sources,
    'provenance', 'server_customer_agent_task_execution'
  );
end;
$fn$;

create or replace function public.customer_ai_agent_task_run_cancel(
  p_task_run_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_customer uuid := auth.uid();
  v_run public.customer_ai_agent_task_runs%rowtype;
begin
  if v_customer is null or auth.role() <> 'authenticated' then
    raise exception 'customer session required' using errcode = '42501';
  end if;
  select run.* into v_run
    from public.customer_ai_agent_task_runs run
   where run.id = p_task_run_id and run.customer_id = v_customer
   for update;
  if not found then
    raise exception 'customer task not found' using errcode = '42501';
  end if;
  if v_run.state in ('completed', 'partially_completed', 'blocked', 'cancelled') then
    return jsonb_build_object(
      'task_id', v_run.id, 'state', v_run.state, 'cancelled',
      v_run.state = 'cancelled',
      'provenance', 'server_customer_agent_task_execution'
    );
  end if;
  if exists (
    select 1 from public.customer_ai_agent_task_steps step
     where step.task_run_id = v_run.id and step.state = 'running'
       and step.updated_at > clock_timestamp() - interval '120 seconds'
  ) then
    update public.customer_ai_agent_task_runs run
       set cancel_requested_at = coalesce(run.cancel_requested_at, clock_timestamp()),
           updated_at = clock_timestamp()
     where run.id = v_run.id;
    return jsonb_build_object(
      'task_id', v_run.id, 'state', 'running', 'cancelled', false,
      'reason', 'step_in_progress',
      'provenance', 'server_customer_agent_task_execution'
    );
  end if;
  update public.customer_ai_agent_task_steps step
     set state = 'cancelled', outcome_code = 'owner_requested', updated_at = clock_timestamp()
     where step.task_run_id = v_run.id
       and step.state in ('planned', 'running');
  update public.customer_ai_agent_task_runs run
     set state = 'cancelled', cancelled_at = clock_timestamp(), updated_at = clock_timestamp()
   where run.id = v_run.id;
  return jsonb_build_object(
    'task_id', v_run.id, 'state', 'cancelled', 'cancelled', true,
    'provenance', 'server_customer_agent_task_execution'
  );
end;
$fn$;

create or replace function public.customer_ai_agent_task_run_get(
  p_task_run_id uuid
) returns jsonb
language sql
stable
security definer
set search_path = ''
as $fn$
  select jsonb_build_object(
    'task_id', run.id,
    'state', run.state,
    'result_text', run.result_text,
    'result_sources', run.result_sources,
    'branch_id', run.branch_id,
    'conversation_id', run.conversation_id,
    'request_message_hash', run.request_message_hash,
    'execution_generation', run.execution_generation,
    'updated_at', run.updated_at,
    'stale', run.state = 'running'
      and run.updated_at <= statement_timestamp() - interval '120 seconds',
    'cancel_requested', run.cancel_requested_at is not null,
    'steps', coalesce((
      select jsonb_agg(jsonb_build_object(
        'step_key', step.step_key,
        'tool_name', step.tool_name,
        'depends_on', step.depends_on,
        'state', step.state,
        'outcome_code', step.outcome_code,
        'result_hash', step.result_hash
      ) order by step.created_at)
      from public.customer_ai_agent_task_steps step
      where step.task_run_id = run.id
    ), '[]'::jsonb),
    'provenance', 'server_customer_agent_task_execution'
  )
  from public.customer_ai_agent_task_runs run
  where run.id = p_task_run_id and run.customer_id = auth.uid()
    and exists (
      select 1 from ai.assistant_memory_consent consent
       where consent.customer_id = run.customer_id
         and consent.memory_enabled = true
    );
$fn$;

revoke all on function public.customer_ai_agent_task_plan_checkpoint(uuid, uuid, uuid, uuid, text, jsonb)
  from public, anon;
revoke all on function public.customer_ai_agent_task_step_checkpoint(uuid, uuid, text, text, text, text)
  from public, anon;
revoke all on function public.customer_ai_agent_task_result_checkpoint(uuid, uuid, text, text, jsonb, boolean)
  from public, anon;
revoke all on function public.customer_ai_agent_task_run_cancel(uuid)
  from public, anon;
revoke all on function public.customer_ai_agent_task_run_get(uuid)
  from public, anon;
grant execute on function public.customer_ai_agent_task_plan_checkpoint(uuid, uuid, uuid, uuid, text, jsonb)
  to authenticated;
grant execute on function public.customer_ai_agent_task_step_checkpoint(uuid, uuid, text, text, text, text)
  to authenticated;
grant execute on function public.customer_ai_agent_task_result_checkpoint(uuid, uuid, text, text, jsonb, boolean)
  to authenticated;
grant execute on function public.customer_ai_agent_task_run_cancel(uuid)
  to authenticated;
grant execute on function public.customer_ai_agent_task_run_get(uuid)
  to authenticated;
