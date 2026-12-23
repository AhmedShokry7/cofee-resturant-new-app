-- Rollback-only proof that an agent write step completes only after the
-- existing business receipt is verified. Run on isolated PostgreSQL only.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email) values
  ('97f20000-0000-4000-8000-0000000000c1', 'agent-receipt-owner@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('97f30000-0000-4000-8000-0000000000c1', '97f20000-0000-4000-8000-0000000000c1', 'active', 'Agent Receipt Owner', 'agent-receipt-owner@test.local');
insert into identity.staff_roles (staff_id, role_id)
select staff.id, role.id from identity.staff_members staff
cross join identity.roles role
where staff.user_id = '97f20000-0000-4000-8000-0000000000c1'
  and role.code = 'manager';
insert into marketing.banners
  (title_ar, title_en, image_url, target_type, target_id, is_published)
values
  ('إيصال خطوة الوكيل', 'Agent receipt step',
   'https://example.invalid/agent-receipt.png', 'none', null, false);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000c1","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-0000000000c1"}', true);
select public.admin_ai_conversation_save(
  'agent-receipt-test', 'Agent receipt test',
  '[{"role":"user","text":"Publish agent receipt banner"}]'::jsonb);
do $$
declare
  v_banner_id uuid;
  v_preview jsonb;
  v_task jsonb;
begin
  select banner.id into v_banner_id from marketing.banners banner
   where banner.title_en = 'Agent receipt step';
  v_preview := public.admin_assistant_prepare_banner_state(v_banner_id, true);
  v_task := public.admin_ai_execution_task_begin(
    'agent-receipt-test', 'banner_state',
    (v_preview->>'preview_id')::uuid, null);
  perform set_config('request.test.agent_action_task_id', v_task->>'task_id', true);
  perform set_config('request.test.agent_preview_id', v_preview->>'preview_id', true);
end;
$$;

reset role;
set local role service_role;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000000001","role":"service_role","aud":"service_role"}', true);
select set_config('request.jwt.claim.role', 'service_role', true);
do $$
declare
  v_hash text := encode(extensions.digest(
    convert_to('Publish agent receipt banner', 'UTF8'), 'sha256'), 'hex');
  v_run jsonb;
  v_owner uuid := gen_random_uuid();
  v_token text := gen_random_uuid()::text;
  v_generation bigint;
  v_task_id uuid := current_setting('request.test.agent_action_task_id')::uuid;
begin
  if has_function_privilege('service_role',
       'public.admin_ai_agent_task_plan_checkpoint(uuid,text,text,jsonb)', 'execute') then
    raise exception 'worker can bypass the required plan lease';
  end if;
  v_run := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000c1', 'agent-receipt-test', v_hash,
    '[{"step_key":"step_1_1","tool_name":"prepare_banner_state","risk":"write_preview","depends_on":[]}]'::jsonb,
    v_owner, v_token);
  v_generation := (v_run->>'lease_generation')::bigint;
  if v_generation is null or v_generation < 1 then
    raise exception 'worker did not acquire a plan lease';
  end if;
  perform public.admin_ai_agent_task_step_checkpoint(
    (v_run->>'task_id')::uuid, 'step_1_1', 'running', null, null, null,
    v_owner, v_token, v_generation);
  v_run := public.admin_ai_agent_task_step_checkpoint(
    (v_run->>'task_id')::uuid, 'step_1_1', 'pending_confirmation',
    'confirmation_required', null, v_task_id, v_owner, v_token, v_generation);
  if v_run->>'state' is distinct from 'pending_confirmation' then
    raise exception 'write task did not await confirmation';
  end if;
end;
$$;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000c1","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-0000000000c1"}', true);
do $$
declare
  v_preview_id uuid := current_setting('request.test.agent_preview_id')::uuid;
  v_receipt jsonb;
  v_runs jsonb;
begin
  perform public.admin_assistant_execute_banner_state(v_preview_id);
  v_receipt := public.admin_ai_execution_receipt_capture(
    'agent-receipt-test', 'banner_state', v_preview_id);
  v_runs := public.admin_ai_agent_task_runs_list('agent-receipt-test');
  if v_receipt->>'task_id' is distinct from current_setting('request.test.agent_action_task_id')
     or v_runs->0->>'state' is distinct from 'completed'
     or v_runs->0->'steps'->0->>'state' is distinct from 'completed'
     or v_runs->0->'steps'->0->>'receipt_verified' is distinct from 'true' then
    raise exception 'verified business receipt did not complete agent step: %', v_runs;
  end if;
end;
$$;

rollback;
