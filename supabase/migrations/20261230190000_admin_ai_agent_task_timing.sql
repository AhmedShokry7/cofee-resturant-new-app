-- Return server-recorded task timing for staff-owned task cards. No business
-- data or task execution state is changed by this migration.
begin;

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
  if not exists (
    select 1 from public.admin_ai_conversations conversation
    where conversation.staff_user_id = v_uid
      and conversation.id = p_conversation_id
  ) then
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
      'dispatch_delay_ms', case
        when timing.worker_started_at is null then null
        else greatest(0, round(extract(epoch from
          (timing.worker_started_at - task.created_at)) * 1000)::bigint)
      end,
      'worker_execution_ms', case
        when timing.worker_started_at is null
          or timing.worker_finished_at is null then null
        else greatest(0, round(extract(epoch from
          (timing.worker_finished_at - timing.worker_started_at)) * 1000)::bigint)
      end,
      'total_elapsed_ms', case
        when task.state not in ('running', 'pending_confirmation') then
          greatest(0, round(extract(epoch from
            (task.updated_at - task.created_at)) * 1000)::bigint)
        else null
      end,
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
          'created_at', step.created_at,
          'started_at', step.started_at,
          'finished_at', step.finished_at,
          'execution_ms', case
            when step.started_at is null or step.finished_at is null then null
            else greatest(0, round(extract(epoch from
              (step.finished_at - step.started_at)) * 1000)::bigint)
          end,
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
    left join lateral (
      select min(step.started_at) as worker_started_at,
             max(step.finished_at) as worker_finished_at
      from public.admin_ai_agent_task_steps step
      where step.task_run_id = task.id
    ) timing on true
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_ai_agent_task_runs_list(text)
  from public, anon;
grant execute on function public.admin_ai_agent_task_runs_list(text)
  to authenticated;

select pg_notify('pgrst', 'reload schema');

commit;
