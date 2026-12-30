-- Rollback-only contract: completed steps remain running until a durable
-- server-owned result is checkpointed.
begin;

insert into auth.users(id, email) values
  ('a7f60000-0000-4000-8000-000000000001', 'terminal-owner@test.local');
insert into identity.staff_members(id, user_id, status, full_name, email) values
  ('a7f70000-0000-4000-8000-000000000001',
   'a7f60000-0000-4000-8000-000000000001', 'active', 'Terminal Owner',
   'terminal-owner@test.local');
insert into public.admin_ai_conversations(id, staff_user_id, title, messages) values
  ('terminal-run', 'a7f60000-0000-4000-8000-000000000001', 'Terminal run',
   '[{"role":"user","text":"Read a synthetic report"}]');
insert into public.admin_ai_agent_task_runs(
  id, staff_user_id, conversation_id, state, lease_generation
) values (
  'a7f80000-0000-4000-8000-000000000001',
  'a7f60000-0000-4000-8000-000000000001', 'terminal-run', 'running', 7
);
insert into public.admin_ai_agent_task_steps(
  task_run_id, step_key, tool_name, risk, state
) values (
  'a7f80000-0000-4000-8000-000000000001', 'step_1_1',
  'get_order_metrics', 'read_only', 'completed'
);

select public.admin_ai_agent_task_run_refresh(
  'a7f80000-0000-4000-8000-000000000001'
);

do $$
declare
  v_state text;
begin
  select run.state into v_state
    from public.admin_ai_agent_task_runs run
   where run.id = 'a7f80000-0000-4000-8000-000000000001';
  if v_state <> 'running' then
    raise exception 'step completion became terminal before result persistence';
  end if;
end;
$$;

set local role service_role;
select set_config('request.jwt.claims', '{"role":"service_role","aud":"service_role"}', true);
select set_config('request.jwt.claim.role', 'service_role', true);

do $$
declare v_result jsonb;
begin
  v_result := public.admin_ai_agent_task_result_checkpoint(
    'a7f80000-0000-4000-8000-000000000001',
    'a7f60000-0000-4000-8000-000000000001', 7, 'completed',
    'Verified synthetic result', '[]'::jsonb
  );
  if v_result->>'state' <> 'completed'
     or v_result->>'provenance' <> 'server_agent_task_execution' then
    raise exception 'durable result did not publish terminal completion';
  end if;
end;
$$;

reset role;
rollback;
