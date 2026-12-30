-- Restore the prior derived-state behavior. Use only for this migration.
begin;

create or replace function public.admin_ai_agent_task_run_refresh(
  p_task_run_id uuid
) returns void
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

commit;
