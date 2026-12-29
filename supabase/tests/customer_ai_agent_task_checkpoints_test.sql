-- Rollback-only ownership, consent, resume binding and cancellation checks.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values (
  '97e50000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000001',
  'CUSTOMER-AGENT-TASK-316', 'فرع مهام العميل', 'Customer Agent Task Branch',
  'test', true, '{}'::jsonb
);
insert into auth.users (id, email) values
  ('97e60000-0000-4000-8000-000000000001', 'customer-agent-task-a@test.local'),
  ('97e60000-0000-4000-8000-000000000002', 'customer-agent-task-b@test.local');
insert into identity.profiles (id, full_name, email) values
  ('97e60000-0000-4000-8000-000000000001', 'Customer Agent Task A', 'customer-agent-task-a@test.local'),
  ('97e60000-0000-4000-8000-000000000002', 'Customer Agent Task B', 'customer-agent-task-b@test.local')
on conflict (id) do nothing;
insert into ai.assistant_memory_consent (customer_id, memory_enabled)
values ('97e60000-0000-4000-8000-000000000001', true);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97e60000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v_task uuid;
  v_opt_out_task uuid;
  v_conversation uuid;
  v_result jsonb;
begin
  select logged.conversation_id into v_conversation
    from public.assistant_log_message(
      p_role => 'user', p_text => 'task owner conversation') as logged;
  v_result := public.customer_ai_agent_task_plan_checkpoint(
    null,
    '97e70000-0000-4000-8000-000000000001',
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    repeat('a', 64),
    '[{"step_key":"step_1_1","tool_name":"search_branch_products","depends_on":[]}]'::jsonb
  );
  v_task := (v_result->>'task_id')::uuid;
  if v_result->>'provenance' <> 'server_customer_agent_task_execution' then
    raise exception 'FAIL: task checkpoint provenance missing';
  end if;
  perform set_config('test.customer_agent_conversation_id', v_conversation::text, true);

  v_result := public.customer_ai_agent_task_step_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000001', 'step_1_1', 'running');
  if v_result->>'state' <> 'running' then
    raise exception 'FAIL: running step did not keep the task active';
  end if;
  v_result := public.customer_ai_agent_task_step_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000001',
    'step_1_1', 'completed', 'verified_result', repeat('b', 64));
  if v_result->>'state' <> 'running' then
    raise exception 'FAIL: task finished before its answer was checkpointed';
  end if;
  v_result := public.customer_ai_agent_task_result_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000001',
    'completed', 'Current menu facts are verified.',
    '[{"source_type":"article","source_id":"article-1"}]'::jsonb,
    true);
  if v_result->>'state' <> 'completed'
     or v_result->>'result_text' <> 'Current menu facts are verified.' then
    raise exception 'FAIL: final task answer was not durably checkpointed';
  end if;
  if not exists (
    select 1 from ai.assistant_messages
    where conversation_id = v_conversation
      and role = 'assistant'
      and text = 'Current menu facts are verified.'
  ) then
    raise exception 'FAIL: transcript answer was not committed atomically';
  end if;
  if public.customer_ai_agent_task_run_get(v_task)->>'state' <> 'completed' then
    raise exception 'FAIL: owner cannot read its durable task';
  end if;
  perform set_config('test.customer_agent_task_id', v_task::text, true);

  v_result := public.customer_ai_agent_task_plan_checkpoint(
    null,
    '97e70000-0000-4000-8000-000000000002',
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    repeat('c', 64),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
  );
  v_task := (v_result->>'task_id')::uuid;
  v_result := public.customer_ai_agent_task_run_cancel(v_task);
  if v_result->>'state' <> 'cancelled' or v_result->>'cancelled' <> 'true' then
    raise exception 'FAIL: inactive plan could not be cancelled';
  end if;

  v_result := public.customer_ai_agent_task_plan_checkpoint(
    null,
    '97e70000-0000-4000-8000-000000000008',
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    repeat('e', 64),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
  );
  v_task := (v_result->>'task_id')::uuid;
  v_result := public.customer_ai_agent_task_result_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000008',
    'blocked', 'A current read is needed to continue.');
  if v_result->>'state' <> 'blocked' then
    raise exception 'FAIL: blocked task result was not saved';
  end if;
  v_result := public.customer_ai_agent_task_plan_checkpoint(
    v_task,
    '97e70000-0000-4000-8000-000000000009',
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    repeat('e', 64),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
  );
  if v_result->>'task_id' <> v_task::text
     or v_result->>'state' <> 'running'
     or public.customer_ai_agent_task_run_get(v_task)->>'result_text' is not null then
    raise exception 'FAIL: a blocked task did not clear its old answer on resume';
  end if;

  v_result := public.customer_ai_agent_task_plan_checkpoint(
    null,
    '97e70000-0000-4000-8000-000000000003',
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    repeat('d', 64),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
  );
  v_task := (v_result->>'task_id')::uuid;
  perform public.customer_ai_agent_task_step_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000003', 'step_1_1', 'running');
  v_result := public.customer_ai_agent_task_run_cancel(v_task);
  if v_result->>'cancelled' <> 'false' or v_result->>'reason' <> 'step_in_progress' then
    raise exception 'FAIL: active read was claimed as cancelled';
  end if;
  v_result := public.customer_ai_agent_task_step_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000003',
    'step_1_1', 'completed');
  if v_result->>'state' <> 'cancelled' then
    raise exception 'FAIL: pending cancellation was not honored at the checkpoint';
  end if;

  v_result := public.customer_ai_agent_task_plan_checkpoint(
    null,
    '97e70000-0000-4000-8000-000000000004',
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    repeat('1', 64),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
  );
  v_opt_out_task := (v_result->>'task_id')::uuid;
  perform public.assistant_set_consent(false, false);
  if public.customer_ai_agent_task_run_get(v_opt_out_task) is not null then
    raise exception 'FAIL: task survived memory opt-out';
  end if;
end;
$$;

-- Re-enable consent, age the run beyond the recovery lease, then prove that a
-- new execution fences the stale request's checkpoint token.
select public.assistant_set_consent(true, false);
do $$
declare
  v_result jsonb;
  v_task uuid;
begin
  v_result := public.customer_ai_agent_task_plan_checkpoint(
    null,
    '97e70000-0000-4000-8000-000000000006',
    '97e50000-0000-4000-8000-000000000001',
    current_setting('test.customer_agent_conversation_id')::uuid,
    repeat('2', 64),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]},{"step_key":"step_1_2","tool_name":"search_current_shop_knowledge","depends_on":[]}]'::jsonb
  );
  v_task := (v_result->>'task_id')::uuid;
  perform public.customer_ai_agent_task_step_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000006', 'step_1_1', 'running');
  perform public.customer_ai_agent_task_step_checkpoint(
    v_task, '97e70000-0000-4000-8000-000000000006',
    'step_1_1', 'completed', 'verified_result', repeat('3', 64));
  perform set_config('test.customer_agent_task_id', v_task::text, true);
  perform set_config('test.customer_agent_resume_hash', repeat('2', 64), true);
  perform set_config('test.customer_agent_execution_id',
    '97e70000-0000-4000-8000-000000000006', true);
end;
$$;

reset role;
update public.customer_ai_agent_task_runs
   set updated_at = clock_timestamp() - interval '121 seconds'
 where id = current_setting('test.customer_agent_task_id')::uuid;
set local role authenticated;
do $$
declare
  v_task uuid := current_setting('test.customer_agent_task_id')::uuid;
  v_old_execution uuid := current_setting('test.customer_agent_execution_id')::uuid;
  v_new_execution uuid := '97e70000-0000-4000-8000-000000000007';
  v_conversation uuid := current_setting('test.customer_agent_conversation_id')::uuid;
  v_result jsonb;
  v_plan_rejected boolean := false;
begin
  if public.customer_ai_agent_task_run_get(v_task)->>'stale' <> 'true' then
    raise exception 'FAIL: abandoned running task was not marked stale';
  end if;
  begin
    perform public.customer_ai_agent_task_plan_checkpoint(
      v_task,
      v_new_execution,
      '97e50000-0000-4000-8000-000000000001',
      v_conversation,
      current_setting('test.customer_agent_resume_hash'),
      '[{"step_key":"step_1_1","tool_name":"search_branch_products","depends_on":[]},{"step_key":"step_1_2","tool_name":"search_current_shop_knowledge","depends_on":[]}]'::jsonb
    );
  exception when invalid_parameter_value then
    v_plan_rejected := true;
  end;
  if not v_plan_rejected then
    raise exception 'FAIL: recovery changed a completed step identity';
  end if;
  if (public.customer_ai_agent_task_run_get(v_task)->>'execution_generation')::bigint <> 1 then
    raise exception 'FAIL: rejected recovery changed the execution generation';
  end if;
  v_result := public.customer_ai_agent_task_plan_checkpoint(
    v_task,
    v_new_execution,
    '97e50000-0000-4000-8000-000000000001',
    v_conversation,
    current_setting('test.customer_agent_resume_hash'),
    '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]},{"step_key":"step_1_2","tool_name":"search_current_shop_knowledge","depends_on":[]}]'::jsonb
  );
  if (public.customer_ai_agent_task_run_get(v_task)->>'execution_generation')::bigint <> 2 then
    raise exception 'FAIL: stale recovery did not fence the prior execution';
  end if;
  begin
    perform public.customer_ai_agent_task_step_checkpoint(
      v_task, v_old_execution, 'step_1_1', 'running');
    raise exception 'FAIL: a stale execution checkpoint was accepted';
  exception when insufficient_privilege then
    null;
  end;
  perform public.customer_ai_agent_task_step_checkpoint(
    v_task, v_new_execution, 'step_1_2', 'running');
  v_result := public.customer_ai_agent_task_step_checkpoint(
    v_task, v_new_execution, 'step_1_2', 'completed');
  if v_result->>'state' <> 'running' then
    raise exception 'FAIL: recovered read plan closed before answer persistence';
  end if;
  v_result := public.customer_ai_agent_task_result_checkpoint(
    v_task, v_new_execution, 'completed', 'Recovered current menu result.');
  if v_result->>'result_text' <> 'Recovered current menu result.' then
    raise exception 'FAIL: recovered result was not persisted';
  end if;
end;
$$;

select set_config('request.jwt.claims',
  '{"sub":"97e60000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
do $$
begin
  if public.customer_ai_agent_task_run_get(
    current_setting('test.customer_agent_task_id')::uuid) is not null then
    raise exception 'FAIL: a different customer read a task';
  end if;
  begin
    perform public.customer_ai_agent_task_plan_checkpoint(
      null,
      '97e70000-0000-4000-8000-000000000005',
      '97e50000-0000-4000-8000-000000000001',
      current_setting('test.customer_agent_conversation_id')::uuid,
      repeat('e', 64),
      '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
    );
    raise exception 'FAIL: task persistence bypassed memory consent';
  exception when insufficient_privilege then
    null;
  end;
  perform public.assistant_set_consent(true, false);
  begin
    perform public.customer_ai_agent_task_plan_checkpoint(
      null,
      '97e70000-0000-4000-8000-000000000005',
      '97e50000-0000-4000-8000-000000000001',
      current_setting('test.customer_agent_conversation_id')::uuid,
      repeat('f', 64),
      '[{"step_key":"step_1_1","tool_name":"read_my_cart","depends_on":[]}]'::jsonb
    );
    raise exception 'FAIL: another customer attached a task to this conversation';
  exception when insufficient_privilege then
    null;
  end;
end;
$$;

select set_config('request.jwt.claims',
  '{"sub":"97e60000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
do $$
begin
  perform public.assistant_set_consent(false, false);
  if public.customer_ai_agent_task_run_get(
    current_setting('test.customer_agent_task_id')::uuid) is not null then
    raise exception 'FAIL: memory opt-out retained a durable task';
  end if;
end;
$$;

rollback;
