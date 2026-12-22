-- Owner-scoped cancellation for durable Admin Agent plan runs.
-- A running Edge tool cannot be interrupted by the dashboard. Recent running
-- steps are reported as active; stale read/write-preview steps may be closed
-- after the bounded Edge tool timeout. A write preview is not a business write.

alter table public.admin_ai_agent_task_runs
  add column if not exists cancelled_at timestamptz,
  add column if not exists cancelled_by uuid references auth.users(id) on delete set null,
  add column if not exists cancellation_reason text
    check (cancellation_reason is null or cancellation_reason = 'owner_requested');

create or replace function public.admin_ai_agent_task_run_cancel(
  p_task_run_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_action record;
  v_cancel_result jsonb;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_task_run_id is null then
    raise exception 'task run required' using errcode = '22023';
  end if;

  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id and run.staff_user_id = v_uid
   for update;
  if not found then
    raise exception 'task run not found' using errcode = '42501';
  end if;
  if v_run.state in ('completed', 'partially_completed', 'blocked', 'cancelled') then
    return jsonb_build_object(
      'task_id', v_run.id, 'state', v_run.state,
      'cancelled', v_run.state = 'cancelled',
      'reason', 'run_already_terminal',
      'provenance', 'server_agent_task_execution'
    );
  end if;

  -- An in-flight provider/RPC call cannot be interrupted by PostgreSQL. Keep
  -- it visible and let the caller retry cancellation after it settles. A
  -- step older than five minutes exceeds this Edge Agent's bounded deadline.
  if exists (
    select 1 from public.admin_ai_agent_task_steps step
     where step.task_run_id = v_run.id and step.state = 'running'
       and step.updated_at >= now() - interval '5 minutes'
  ) then
    return jsonb_build_object(
      'task_id', v_run.id, 'state', v_run.state, 'cancelled', false,
      'reason', 'step_in_progress',
      'provenance', 'server_agent_task_execution'
    );
  end if;

  -- Never cancel after the confirmation path has consumed its preview: the
  -- business operation may have committed and requires receipt recovery.
  if exists (
    select 1
      from public.admin_ai_agent_task_steps step
     where step.task_run_id = v_run.id
       and step.state = 'pending_confirmation'
       and step.action_task_id is not null
       and public.admin_ai_execution_task_source_consumed(step.action_task_id)
  ) then
    return jsonb_build_object(
      'task_id', v_run.id, 'state', v_run.state, 'cancelled', false,
      'reason', 'receipt_recovery_required',
      'provenance', 'server_agent_task_execution'
    );
  end if;

  -- Cancel all still-unconsumed server action previews through their existing
  -- authoritative lifecycle so preview rows are revoked and linked steps are
  -- synchronized by the existing task trigger.
  for v_action in
    select step.action_task_id
      from public.admin_ai_agent_task_steps step
     where step.task_run_id = v_run.id
       and step.state = 'pending_confirmation'
       and step.action_task_id is not null
  loop
    v_cancel_result := public.admin_ai_execution_task_cancel(
      v_action.action_task_id
    );
    if v_cancel_result->>'state' is distinct from 'cancelled' then
      return jsonb_build_object(
        'task_id', v_run.id, 'state', v_run.state, 'cancelled', false,
        'reason', 'action_state_changed',
        'provenance', 'server_agent_task_execution'
      );
    end if;
  end loop;

  update public.admin_ai_agent_task_steps step
     set state = 'cancelled',
         outcome_code = case
           when step.state = 'running' then 'stale_step_cancelled'
           else 'run_cancelled'
         end,
         finished_at = now(), updated_at = now()
   where step.task_run_id = v_run.id
     and (
       step.state in ('planned', 'failed', 'blocked')
       or (step.state = 'running'
         and step.updated_at < now() - interval '5 minutes')
       or (step.state = 'pending_confirmation' and step.action_task_id is null)
     );

  update public.admin_ai_agent_task_runs run
     set cancelled_at = coalesce(run.cancelled_at, now()),
         cancelled_by = coalesce(run.cancelled_by, v_uid),
         cancellation_reason = coalesce(run.cancellation_reason, 'owner_requested')
   where run.id = v_run.id
     and exists (
       select 1 from public.admin_ai_agent_task_steps step
        where step.task_run_id = run.id
          and step.state = 'cancelled'
          and step.outcome_code in (
            'run_cancelled', 'stale_step_cancelled', 'action_cancelled'
          )
     );

  perform public.admin_ai_agent_task_run_refresh(v_run.id);
  select run.* into v_run from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id;
  return jsonb_build_object(
    'task_id', v_run.id, 'state', v_run.state,
    'cancelled', v_run.state = 'cancelled',
    'reason', case when v_run.state = 'cancelled'
      then 'cancelled' else 'partially_completed' end,
    'provenance', 'server_agent_task_execution'
  );
end;
$$;

revoke all on function public.admin_ai_agent_task_run_cancel(uuid)
  from public, anon, service_role;
grant execute on function public.admin_ai_agent_task_run_cancel(uuid)
  to authenticated;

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
        count(*) filter (where run.state = 'running') as running,
        count(*) filter (where run.state = 'cancelled') as cancelled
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
      'cancelled', run_counts.cancelled,
      'steps', step_counts.total,
      'completed_steps', step_counts.completed,
      'failed_steps', step_counts.failed,
      'pending_steps', step_counts.pending
    ) from run_counts cross join step_counts
  );
end;
$$;

revoke all on function public.admin_ai_agent_task_activity_summary(integer)
  from public, anon;
grant execute on function public.admin_ai_agent_task_activity_summary(integer)
  to authenticated;
