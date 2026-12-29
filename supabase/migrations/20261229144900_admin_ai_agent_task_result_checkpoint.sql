-- Durable final answers for resumable Admin Agent plans. This supports a
-- background read run without storing tool arguments or raw tool payloads.
begin;

alter table public.admin_ai_agent_task_runs
  add column if not exists result_text text,
  add column if not exists result_generation bigint,
  add column if not exists result_cards jsonb not null default '[]'::jsonb;

do $$
begin
  if not exists (
    select 1 from pg_constraint
     where conname = 'admin_ai_agent_task_result_text_check'
       and conrelid = 'public.admin_ai_agent_task_runs'::regclass
  ) then
    alter table public.admin_ai_agent_task_runs
      add constraint admin_ai_agent_task_result_text_check
      check (result_text is null or length(result_text) <= 4000);
  end if;
  if not exists (
    select 1 from pg_constraint
     where conname = 'admin_ai_agent_task_result_cards_check'
       and conrelid = 'public.admin_ai_agent_task_runs'::regclass
  ) then
    alter table public.admin_ai_agent_task_runs
      add constraint admin_ai_agent_task_result_cards_check
      check (jsonb_typeof(result_cards) = 'array'
        and jsonb_array_length(result_cards) <= 6
        and pg_column_size(result_cards) <= 24576);
  end if;
end;
$$;

create or replace function public.admin_ai_agent_task_result_checkpoint(
  p_task_run_id uuid,
  p_staff_user_id uuid,
  p_lease_generation bigint,
  p_state text,
  p_text text,
  p_result_cards jsonb default '[]'::jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server checkpoint authority required' using errcode = '42501';
  end if;
  if p_task_run_id is null or p_staff_user_id is null
     or p_lease_generation is null or p_lease_generation < 1
     or p_state is null
     or p_state not in ('completed', 'partially_completed', 'blocked')
     or p_text is null or length(p_text) > 4000
     or jsonb_typeof(p_result_cards) is distinct from 'array'
     or jsonb_array_length(p_result_cards) > 6
     or pg_column_size(p_result_cards) > 24576 then
    raise exception 'invalid agent task result' using errcode = '22023';
  end if;
  if not exists (select 1 from identity.staff_members staff
      where staff.user_id = p_staff_user_id and staff.status = 'active') then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id and run.staff_user_id = p_staff_user_id
   for update;
  if not found or v_run.lease_generation is distinct from p_lease_generation
     or v_run.state in ('cancelled', 'pending_confirmation') then
    raise exception 'agent task result was superseded or cancelled'
      using errcode = '40001';
  end if;
  if v_run.result_generation = p_lease_generation and
     v_run.result_text is not null and (
    v_run.state is distinct from p_state
    or v_run.result_text is distinct from p_text
    or v_run.result_cards is distinct from p_result_cards
  ) then
    raise exception 'agent task result is immutable within its generation'
      using errcode = '23505';
  end if;
  update public.admin_ai_agent_task_runs run
     set state = p_state,
         result_text = p_text,
         result_generation = p_lease_generation,
         result_cards = p_result_cards,
         updated_at = clock_timestamp()
   where run.id = p_task_run_id;
  return jsonb_build_object(
    'task_id', p_task_run_id,
    'state', p_state,
    'result_text', p_text,
    'result_cards', p_result_cards,
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

revoke all on function public.admin_ai_agent_task_result_checkpoint(
  uuid, uuid, bigint, text, text, jsonb
) from public, anon, authenticated;
grant execute on function public.admin_ai_agent_task_result_checkpoint(
  uuid, uuid, bigint, text, text, jsonb
) to service_role;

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
      'result_text', case when task.result_generation = task.lease_generation
        then task.result_text else null end,
      'result_cards', case when task.result_generation = task.lease_generation
        then task.result_cards else '[]'::jsonb end,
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

commit;
