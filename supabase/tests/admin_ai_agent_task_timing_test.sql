-- Rollback-only contract for task scheduling and execution timings.
begin;

insert into auth.users(id, email) values
  ('a7f30000-0000-4000-8000-000000000001', 'timing-owner@test.local');
insert into identity.staff_members(id, user_id, status, full_name, email) values
  ('a7f40000-0000-4000-8000-000000000001',
   'a7f30000-0000-4000-8000-000000000001', 'active', 'Timing Owner',
   'timing-owner@test.local');
insert into public.admin_ai_conversations(id, staff_user_id, title, messages) values
  ('timing-run', 'a7f30000-0000-4000-8000-000000000001', 'Timing run',
   '[{"role":"user","text":"Read a synthetic report"}]');
insert into public.admin_ai_agent_task_runs(
  id, staff_user_id, conversation_id, request_message_ordinal,
  request_message_hash, state, lease_generation, result_generation,
  result_text, result_cards, created_at, updated_at
) values (
  'a7f50000-0000-4000-8000-000000000001',
  'a7f30000-0000-4000-8000-000000000001', 'timing-run', 1, repeat('a', 64),
  'completed', 3, 3, 'Synthetic result', '[]'::jsonb,
  '2026-12-30 00:00:00+00', '2026-12-30 00:00:09+00'
);
insert into public.admin_ai_agent_task_steps(
  task_run_id, step_key, tool_name, risk, state,
  created_at, started_at, finished_at, updated_at
) values (
  'a7f50000-0000-4000-8000-000000000001', 'step_1_1',
  'get_order_metrics', 'read_only', 'completed',
  '2026-12-30 00:00:00.100+00', '2026-12-30 00:00:02+00',
  '2026-12-30 00:00:07+00', '2026-12-30 00:00:07+00'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"a7f30000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);

do $$
declare
  v_run jsonb;
  v_step jsonb;
begin
  v_run := public.admin_ai_agent_task_runs_list('timing-run')->0;
  v_step := v_run->'steps'->0;
  if v_run->>'dispatch_delay_ms' <> '2000' then
    raise exception 'dispatch delay should be measured from enqueue to worker start';
  end if;
  if v_run->>'worker_execution_ms' <> '5000'
     or v_step->>'execution_ms' <> '5000' then
    raise exception 'worker execution should be measured independently';
  end if;
  if v_run->>'total_elapsed_ms' <> '9000'
     or v_run->>'result_text' <> 'Synthetic result' then
    raise exception 'total duration or saved result was not returned';
  end if;
  if v_step->>'started_at' <> '2026-12-30T00:00:02+00:00'
     or v_step->>'finished_at' <> '2026-12-30T00:00:07+00:00' then
    raise exception 'step timing boundaries are missing';
  end if;
end;
$$;

reset role;
rollback;
