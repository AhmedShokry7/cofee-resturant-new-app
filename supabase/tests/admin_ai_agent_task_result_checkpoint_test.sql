-- Rollback-only contract for the durable Admin final-result checkpoint.
begin;

insert into auth.users(id,email) values
  ('a7f00000-0000-4000-8000-000000000001','admin-result-owner@test.local'),
  ('a7f00000-0000-4000-8000-000000000002','admin-result-other@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
  ('a7f10000-0000-4000-8000-000000000001','a7f00000-0000-4000-8000-000000000001','active','Result Owner','admin-result-owner@test.local'),
  ('a7f10000-0000-4000-8000-000000000002','a7f00000-0000-4000-8000-000000000002','active','Result Other','admin-result-other@test.local');
insert into public.admin_ai_conversations(id,staff_user_id,title,messages) values
  ('result-run','a7f00000-0000-4000-8000-000000000001','Result run','[{"role":"user","text":"Read a report"}]');
insert into public.admin_ai_agent_task_runs(id,staff_user_id,conversation_id,state,lease_generation) values
  ('a7f20000-0000-4000-8000-000000000001','a7f00000-0000-4000-8000-000000000001','result-run','running',7);
insert into public.admin_ai_agent_task_steps(task_run_id,step_key,tool_name,risk,state) values
  ('a7f20000-0000-4000-8000-000000000001','step_1_1','get_sales_performance','read_only','completed');

set local role service_role;
select set_config('request.jwt.claims','{"role":"service_role","aud":"service_role"}',true);
select set_config('request.jwt.claim.role','service_role',true);

do $$
declare
  v_result jsonb;
  v_denied boolean := false;
begin
  if has_function_privilege('authenticated','public.admin_ai_agent_task_result_checkpoint(uuid,uuid,bigint,text,text,jsonb)','EXECUTE') then
    raise exception 'authenticated client can write server task results';
  end if;
  v_result := public.admin_ai_agent_task_result_checkpoint(
    'a7f20000-0000-4000-8000-000000000001',
    'a7f00000-0000-4000-8000-000000000001', 7, 'completed',
    'Verified report result', '[{"kind":"metric","value":12}]'::jsonb);
  if v_result->>'state' <> 'completed'
     or v_result->>'provenance' <> 'server_agent_task_execution' then
    raise exception 'valid worker checkpoint did not complete';
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_result_checkpoint(
      'a7f20000-0000-4000-8000-000000000001',
      'a7f00000-0000-4000-8000-000000000001', 6, 'completed',
      'Stale generation', '[]'::jsonb);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then raise exception 'stale generation was accepted'; end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_result_checkpoint(
      'a7f20000-0000-4000-8000-000000000001',
      'a7f00000-0000-4000-8000-000000000002', 7, 'completed',
      'Wrong owner', '[]'::jsonb);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then raise exception 'wrong staff owner was accepted'; end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_result_checkpoint(
      'a7f20000-0000-4000-8000-000000000001',
      'a7f00000-0000-4000-8000-000000000001', 7, 'completed',
      'Different immutable result', '[]'::jsonb);
  exception when sqlstate '23505' then v_denied := true;
  end;
  if not v_denied then raise exception 'same-generation result was mutable'; end if;
end;
$$;

reset role;
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"a7f00000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
do $$
declare v_runs jsonb;
begin
  v_runs := public.admin_ai_agent_task_runs_list('result-run');
  if jsonb_array_length(v_runs) <> 1
     or v_runs->0->>'result_text' <> 'Verified report result'
     or jsonb_array_length(v_runs->0->'result_cards') <> 1 then
    raise exception 'owner could not read the durable result';
  end if;
end;
$$;

reset role;
rollback;
