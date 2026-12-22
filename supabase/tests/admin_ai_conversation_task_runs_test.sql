-- Rollback-only scenario; run only after the additive migrations are applied.
\set ON_ERROR_STOP on
begin;

do $$
begin
  if has_function_privilege(
       'anon', 'public.admin_ai_conversations_list()', 'EXECUTE'
     )
     or has_function_privilege(
       'anon',
       'public.admin_ai_conversation_save(text,text,jsonb)',
       'EXECUTE'
     )
     or has_function_privilege(
       'anon',
       'public.admin_ai_conversation_task_capture(text,integer)',
       'EXECUTE'
     )
     or has_function_privilege(
       'anon', 'public.admin_ai_conversation_tasks_list(text)', 'EXECUTE'
     ) then
    raise exception 'anonymous role can execute a staff conversation function';
  end if;
  if not has_function_privilege(
       'authenticated', 'public.admin_ai_conversations_list()', 'EXECUTE'
     )
     or not has_function_privilege(
       'authenticated',
       'public.admin_ai_conversation_save(text,text,jsonb)',
       'EXECUTE'
     )
     or not has_function_privilege(
       'authenticated',
       'public.admin_ai_conversation_task_capture(text,integer)',
       'EXECUTE'
     )
     or not has_function_privilege(
       'authenticated', 'public.admin_ai_conversation_tasks_list(text)', 'EXECUTE'
     ) then
    raise exception 'authenticated staff role lacks a required function grant';
  end if;
  if has_table_privilege(
       'anon', 'public.admin_ai_conversations', 'SELECT'
     )
     or has_table_privilege(
       'authenticated', 'public.admin_ai_conversations', 'SELECT'
     )
     or has_table_privilege(
       'anon', 'public.admin_ai_conversation_task_runs', 'SELECT'
     )
     or has_table_privilege(
       'authenticated', 'public.admin_ai_conversation_task_runs', 'SELECT'
     ) then
    raise exception 'client role has direct access to conversation tables';
  end if;
end;
$$;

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
declare
  v_first jsonb;
  v_repeat jsonb;
  v_replaced jsonb;
  v_list jsonb;
  v_history jsonb;
begin
  perform public.admin_ai_conversation_save('task-test', 'Task test',
    '[{"role":"user","text":"Analyze orders"},{"role":"assistant","text":"Partial result","task":{"state":"partially_completed","iterations":2,"executions":[{"tool":"get_order_metrics","ok":true,"private":"must be removed"},{"tool":"get_product_stock","ok":false}],"planningSources":["structured_model","untrusted"],"recoveryReason":"provider_timeout","private":"must be removed"}}]'::jsonb);
  v_history := public.admin_ai_conversations_list();
  if v_history->0->'messages'->1->'task'->>'state' <> 'partially_completed'
     or v_history->0->'messages'->1->'task'->'private' is not null
     or v_history->0->'messages'->1->'task'->'executions'->0 ? 'private'
     or jsonb_array_length(
       v_history->0->'messages'->1->'task'->'planningSources'
     ) <> 1 then
    raise exception 'saved task metadata was not safely preserved';
  end if;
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
