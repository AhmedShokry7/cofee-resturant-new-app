-- Rollback-only scenario; run only after the additive migrations are applied.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email) values
  ('97f20000-0000-4000-8000-0000000000a1', 'assistant-task-owner@test.local'),
  ('97f20000-0000-4000-8000-0000000000a2', 'assistant-task-other@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('97f30000-0000-4000-8000-0000000000a1', '97f20000-0000-4000-8000-0000000000a1', 'active', 'Task Owner', 'assistant-task-owner@test.local'),
  ('97f30000-0000-4000-8000-0000000000a2', '97f20000-0000-4000-8000-0000000000a2', 'active', 'Other Staff', 'assistant-task-other@test.local');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000a1","role":"authenticated","aud":"authenticated"}', true);

do $$
declare v_first jsonb; v_repeat jsonb; v_replaced jsonb; v_list jsonb;
begin
  perform public.admin_ai_conversation_save('task-test', 'Task test',
    '[{"role":"user","text":"Analyze orders"},{"role":"assistant","text":"Partial result","task":{"state":"partially_completed","iterations":2,"executions":[{"tool":"get_order_metrics","ok":true},{"tool":"get_product_stock","ok":false}]}}]'::jsonb);
  v_first := public.admin_ai_conversation_task_capture('task-test', 2);
  v_repeat := public.admin_ai_conversation_task_capture('task-test', 2);
  if v_first->>'id' is null or v_first->>'id' is distinct from v_repeat->>'id'
     or v_first->>'provenance' <> 'client_conversation_trace' then
    raise exception 'task capture must be replay safe and marked client reported';
  end if;
  v_list := public.admin_ai_conversation_tasks_list('task-test');
  if jsonb_array_length(v_list) <> 1
     or v_list->0->>'state' <> 'partially_completed'
     or jsonb_array_length(v_list->0->'executions') <> 2 then
    raise exception 'bounded task history mismatch: %', v_list;
  end if;
  perform public.admin_ai_conversation_save('task-test', 'Task test',
    '[{"role":"user","text":"New request"},{"role":"assistant","text":"Need review","task":{"state":"pending_confirmation","iterations":1,"executions":[]}}]'::jsonb);
  if jsonb_array_length(public.admin_ai_conversation_tasks_list('task-test')) <> 0 then
    raise exception 'stale ordinal was returned after conversation replacement';
  end if;
  v_replaced := public.admin_ai_conversation_task_capture('task-test', 2);
  if v_replaced->>'id' is not distinct from v_first->>'id' then
    raise exception 'new task inherited the prior task ID';
  end if;
end;
$$;

select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000a2","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_denied boolean := false;
begin
  if jsonb_array_length(public.admin_ai_conversation_tasks_list('task-test')) <> 0 then
    raise exception 'other staff can read task history';
  end if;
  begin
    perform public.admin_ai_conversation_task_capture('task-test', 2);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'other staff captured owner task'; end if;
end;
$$;

rollback;
