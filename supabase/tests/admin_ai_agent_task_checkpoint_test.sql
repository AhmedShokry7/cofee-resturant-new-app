-- Rollback-only contract for server-authoritative multi-step agent checkpoints.
\set ON_ERROR_STOP on
begin;

create function pg_temp.admin_ai_checkpoint_step(
  p_task_run_id uuid,
  p_step_key text,
  p_state text,
  p_outcome_code text default null,
  p_result_hash text default null,
  p_action_task_id uuid default null
) returns jsonb
language sql
as $$
  select public.admin_ai_agent_task_step_checkpoint(
    p_task_run_id, p_step_key, p_state, p_outcome_code, p_result_hash,
    p_action_task_id,
    current_setting('test.agent_lease_owner_id')::uuid,
    current_setting('test.agent_lease_token'),
    current_setting('test.agent_lease_generation')::bigint
  );
$$;

create function pg_temp.admin_ai_expire_agent_lease(p_task_run_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.admin_ai_agent_task_runs
     set lease_expires_at = now() - interval '1 second'
   where id = p_task_run_id;
$$;

insert into auth.users (id, email) values
  ('97f20000-0000-4000-8000-0000000000b1', 'agent-checkpoint-owner@test.local'),
  ('97f20000-0000-4000-8000-0000000000b2', 'agent-checkpoint-other@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('97f30000-0000-4000-8000-0000000000b1', '97f20000-0000-4000-8000-0000000000b1', 'active', 'Agent Owner', 'agent-checkpoint-owner@test.local'),
  ('97f30000-0000-4000-8000-0000000000b2', '97f20000-0000-4000-8000-0000000000b2', 'active', 'Agent Other', 'agent-checkpoint-other@test.local');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b1","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_conversation_save(
  'agent-checkpoint', 'Agent checkpoint',
  '[{"role":"user","text":"Check sales and inventory"}]'::jsonb);
select public.admin_ai_conversation_save(
  'agent-cancel', 'Agent cancellation',
  '[{"role":"user","text":"Cancel stale plan"}]'::jsonb);
select public.admin_ai_conversation_save(
  'agent-resume', 'Agent resume',
  '[{"role":"user","text":"Rebuild inventory context"}]'::jsonb);
select public.admin_ai_conversation_save(
  'agent-retry', 'Agent retry bound',
  '[{"role":"user","text":"Retry a report read"}]'::jsonb);
select public.admin_ai_conversation_save(
  'agent-recovery-cap', 'Agent recovery cap',
  '[{"role":"user","text":"Test bounded recovery"}]'::jsonb);

reset role;
set local role service_role;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000000001","role":"service_role","aud":"service_role"}', true);
select set_config('request.jwt.claim.role', 'service_role', true);

do $$
declare
  v_hash text := encode(extensions.digest(
    convert_to('Check sales and inventory', 'UTF8'), 'sha256'), 'hex');
  v_lease_owner uuid := '97f40000-0000-4000-8000-0000000000b1';
  v_lease_token text := '97f50000-0000-4000-8000-0000000000b1';
  v_lease_generation bigint;
  v_resume_lease_owner uuid := '97f40000-0000-4000-8000-0000000000b3';
  v_resume_lease_token text := '97f50000-0000-4000-8000-0000000000b3';
  v_resume_lease_generation bigint;
  v_recovery_lease_owner uuid := '97f40000-0000-4000-8000-0000000000b4';
  v_recovery_lease_token text := '97f50000-0000-4000-8000-0000000000b4';
  v_recovery_lease_generation bigint;
  v_retry_lease_owner uuid := '97f40000-0000-4000-8000-0000000000b5';
  v_retry_lease_token text := '97f50000-0000-4000-8000-0000000000b5';
  v_retry_lease_generation bigint;
  v_cap_initial_owner uuid := '97f40000-0000-4000-8000-0000000000b7';
  v_cap_initial_token text := '97f50000-0000-4000-8000-0000000000b7';
  v_cap_worker uuid;
  v_cap_token text;
  v_cap_started jsonb;
  v_cap_prepared jsonb;
  v_cap_run_id uuid;
  attempt integer;
  v_started jsonb;
  v_replay jsonb;
  v_heartbeat jsonb;
  v_step jsonb;
  v_run_id uuid;
  v_cancel_run_id uuid;
  v_resume_started jsonb;
  v_resume_run_id uuid;
  v_resume_prepared jsonb;
  v_resume_plan jsonb;
  v_retry_started jsonb;
  v_retry_run_id uuid;
  v_denied boolean := false;
begin
  if has_function_privilege(
       'authenticated',
       'public.admin_ai_agent_task_plan_checkpoint(uuid,text,text,jsonb)',
       'EXECUTE'
     ) or has_function_privilege(
       'authenticated',
       'public.admin_ai_agent_task_step_checkpoint(uuid,text,text,text,text,uuid,uuid,text,bigint)',
       'EXECUTE'
     ) or not has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_plan_checkpoint(uuid,text,text,jsonb,uuid,text)',
       'EXECUTE'
     ) or not has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_step_checkpoint(uuid,text,text,text,text,uuid,uuid,text,bigint)',
       'EXECUTE'
     ) or not has_function_privilege(
       'authenticated',
       'public.admin_ai_agent_task_run_cancel(uuid)',
       'EXECUTE'
     ) or has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_run_cancel(uuid)',
       'EXECUTE'
     ) or not has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_run_resume_prepare(uuid,uuid,text,text,uuid,text)',
       'EXECUTE'
     ) or not has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_plan_resume_checkpoint(uuid,text,text,uuid,jsonb,uuid,text,bigint)',
       'EXECUTE'
     ) or has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_step_checkpoint(uuid,text,text,text,text,uuid)',
       'EXECUTE'
     ) or has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_run_resume_prepare(uuid,uuid,text,text)',
       'EXECUTE'
     ) or has_function_privilege(
       'service_role',
       'public.admin_ai_agent_task_plan_resume_checkpoint(uuid,text,text,uuid,jsonb)',
       'EXECUTE'
     ) then
    raise exception 'authenticated clients can forge server task checkpoints';
  end if;
  if has_table_privilege(
       'authenticated', 'public.admin_ai_agent_task_runs', 'SELECT'
     ) or has_table_privilege(
       'authenticated', 'public.admin_ai_agent_task_steps', 'SELECT'
     ) or has_table_privilege(
       'authenticated', 'public.admin_ai_agent_task_step_attempts', 'SELECT'
     ) then
    raise exception 'authenticated clients can directly read checkpoint tables';
  end if;

  v_started := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-checkpoint', v_hash,
    '[{"step_key":"step_1_1","tool_name":"get_product_performance","risk":"read_only","depends_on":[]},{"step_key":"step_1_2","tool_name":"get_product_stock","risk":"read_only","depends_on":["step_1_1"]}]'::jsonb,
    v_lease_owner, v_lease_token
  );
  v_replay := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-checkpoint', v_hash,
    '[{"step_key":"step_1_1","tool_name":"get_product_performance","risk":"read_only","depends_on":[]},{"step_key":"step_1_2","tool_name":"get_product_stock","risk":"read_only","depends_on":["step_1_1"]}]'::jsonb,
    v_lease_owner, v_lease_token
  );
  if v_started->>'task_id' is null
     or v_started->>'provenance' <> 'server_agent_task_execution'
     or v_started->>'task_id' is distinct from v_replay->>'task_id' then
    raise exception 'server task plan was not idempotent: % / %', v_started, v_replay;
  end if;
  v_run_id := (v_started->>'task_id')::uuid;
  v_lease_generation := (v_started->>'lease_generation')::bigint;
  perform set_config('test.agent_lease_owner_id', v_lease_owner::text, true);
  perform set_config('test.agent_lease_token', v_lease_token, true);
  perform set_config('test.agent_lease_generation', v_lease_generation::text, true);
  v_heartbeat := public.admin_ai_agent_task_lease_heartbeat(
    v_run_id, v_lease_owner, v_lease_token, v_lease_generation);
  if (v_heartbeat->>'lease_generation')::bigint <> v_lease_generation then
    raise exception 'heartbeat changed the active fencing generation';
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_lease_claim(
      v_run_id,
      '97f40000-0000-4000-8000-0000000000b2',
      '97f50000-0000-4000-8000-0000000000b2',
      false);
  exception when sqlstate '55P03' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'a second worker claimed an active server lease';
  end if;

  begin
    perform pg_temp.admin_ai_checkpoint_step(
      v_run_id, 'step_1_2', 'running');
  exception when sqlstate '23514' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'server checkpoint allowed a dependent step to run early';
  end if;
  v_denied := false;

  perform pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_1', 'running');
  v_step := pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_1', 'completed', 'verified_result', repeat('a', 64));
  if v_step->>'state' <> 'completed' then
    raise exception 'read result checkpoint did not complete';
  end if;
  v_step := pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_1', 'completed', 'verified_result', repeat('a', 64));
  if v_step->>'idempotent_replay' <> 'true' then
    raise exception 'completed read step replay changed its state';
  end if;
  begin
    perform pg_temp.admin_ai_checkpoint_step(
      v_run_id, 'step_1_1', 'completed', 'verified_result', repeat('b', 64));
  exception when sqlstate '23505' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'completed step accepted a conflicting result hash';
  end if;

  perform pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_2', 'running');
  perform pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_2', 'failed', 'provider_timeout');
  perform pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_2', 'running');
  perform pg_temp.admin_ai_checkpoint_step(
    v_run_id, 'step_1_2', 'completed', 'verified_result', repeat('c', 64));

  v_resume_started := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-resume',
    encode(extensions.digest(convert_to('Rebuild inventory context', 'UTF8'), 'sha256'), 'hex'),
    '[{"step_key":"step_1_1","tool_name":"get_product_performance","risk":"read_only","depends_on":[]},{"step_key":"step_1_2","tool_name":"get_product_stock","risk":"read_only","depends_on":["step_1_1"]}]'::jsonb,
    v_resume_lease_owner, v_resume_lease_token
  );
  v_resume_run_id := (v_resume_started->>'task_id')::uuid;
  v_resume_lease_generation := (v_resume_started->>'lease_generation')::bigint;
  perform set_config('test.agent_lease_owner_id', v_resume_lease_owner::text, true);
  perform set_config('test.agent_lease_token', v_resume_lease_token, true);
  perform set_config('test.agent_lease_generation', v_resume_lease_generation::text, true);
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_1', 'running');
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_1', 'completed', 'verified_result', repeat('d', 64));
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_2', 'running');
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_2', 'failed', 'provider_timeout');
  perform pg_temp.admin_ai_expire_agent_lease(v_resume_run_id);
  v_resume_prepared := public.admin_ai_agent_task_run_resume_prepare(
    '97f20000-0000-4000-8000-0000000000b1', v_resume_run_id, 'agent-resume',
    encode(extensions.digest(convert_to('Rebuild inventory context', 'UTF8'), 'sha256'), 'hex'),
    v_recovery_lease_owner, v_recovery_lease_token
  );
  v_recovery_lease_generation :=
    (v_resume_prepared->>'lease_generation')::bigint;
  if v_resume_prepared->>'task_id' is distinct from v_resume_run_id::text
     or (v_resume_prepared->>'request_message_ordinal')::integer <> 1
     or v_recovery_lease_generation <> v_resume_lease_generation + 1
     or v_resume_prepared->>'provenance' <> 'server_agent_task_execution' then
    raise exception 'read plan resume preparation lost provenance: %', v_resume_prepared;
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_lease_heartbeat(
      v_resume_run_id, v_resume_lease_owner, v_resume_lease_token,
      v_resume_lease_generation);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'superseded worker heartbeat remained valid after recovery';
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_step_checkpoint(
      v_resume_run_id, 'step_1_2', 'completed', 'late_worker_response',
      repeat('9', 64), null, v_resume_lease_owner, v_resume_lease_token,
      v_resume_lease_generation);
  exception when sqlstate '55P03' or sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'superseded worker completed a read step after recovery';
  end if;
  perform set_config('test.agent_lease_owner_id', v_recovery_lease_owner::text, true);
  perform set_config('test.agent_lease_token', v_recovery_lease_token, true);
  perform set_config('test.agent_lease_generation', v_recovery_lease_generation::text, true);
  v_resume_plan := public.admin_ai_agent_task_plan_resume_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-resume',
    encode(extensions.digest(convert_to('Rebuild inventory context', 'UTF8'), 'sha256'), 'hex'),
    v_resume_run_id,
    '[{"step_key":"step_1_1","tool_name":"get_product_performance","risk":"read_only","depends_on":[]},{"step_key":"step_1_2","tool_name":"get_product_stock","risk":"read_only","depends_on":["step_1_1"]}]'::jsonb,
    v_recovery_lease_owner, v_recovery_lease_token, v_recovery_lease_generation
  );
  if v_resume_plan->>'task_id' is distinct from v_resume_run_id::text then
    raise exception 'resume did not reuse the server run: %', v_resume_plan;
  end if;
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_1', 'running');
  v_denied := false;
  begin
    perform pg_temp.admin_ai_checkpoint_step(
      v_resume_run_id, 'step_1_1', 'running');
  exception when sqlstate '23514' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'a second invocation claimed a recently running read step';
  end if;
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_1', 'completed', 'verified_result', repeat('e', 64));
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_2', 'running');
  perform pg_temp.admin_ai_checkpoint_step(
    v_resume_run_id, 'step_1_2', 'completed', 'verified_result', repeat('f', 64));
  perform set_config('test.agent_resume_run_id', v_resume_run_id::text, true);
  perform set_config('test.agent_resume_generation', v_recovery_lease_generation::text, true);

  v_started := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-cancel',
    encode(extensions.digest(convert_to('Cancel stale plan', 'UTF8'), 'sha256'), 'hex'),
    '[{"step_key":"step_1_1","tool_name":"get_order_metrics","risk":"read_only","depends_on":[]}]'::jsonb,
    '97f40000-0000-4000-8000-0000000000b6',
    '97f50000-0000-4000-8000-0000000000b6'
  );
  v_cancel_run_id := (v_started->>'task_id')::uuid;
  perform set_config('test.agent_lease_owner_id',
    '97f40000-0000-4000-8000-0000000000b6', true);
  perform set_config('test.agent_lease_token',
    '97f50000-0000-4000-8000-0000000000b6', true);
  perform set_config('test.agent_lease_generation',
    (v_started->>'lease_generation'), true);
  perform set_config('test.agent_cancel_run_id', v_cancel_run_id::text, true);
  perform pg_temp.admin_ai_checkpoint_step(
    v_cancel_run_id, 'step_1_1', 'running');

  v_retry_started := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-retry',
    encode(extensions.digest(convert_to('Retry a report read', 'UTF8'), 'sha256'), 'hex'),
    '[{"step_key":"step_1_1","tool_name":"get_order_metrics","risk":"read_only","depends_on":[]}]'::jsonb,
    v_retry_lease_owner, v_retry_lease_token
  );
  v_retry_run_id := (v_retry_started->>'task_id')::uuid;
  v_retry_lease_generation := (v_retry_started->>'lease_generation')::bigint;
  perform set_config('test.agent_lease_owner_id', v_retry_lease_owner::text, true);
  perform set_config('test.agent_lease_token', v_retry_lease_token, true);
  perform set_config('test.agent_lease_generation', v_retry_lease_generation::text, true);
  for attempt in 1..3 loop
    perform pg_temp.admin_ai_checkpoint_step(
      v_retry_run_id, 'step_1_1', 'running');
    perform pg_temp.admin_ai_checkpoint_step(
      v_retry_run_id, 'step_1_1', 'failed', 'provider_timeout');
  end loop;
  v_denied := false;
  begin
    perform pg_temp.admin_ai_checkpoint_step(
      v_retry_run_id, 'step_1_1', 'running');
  exception when sqlstate '23514' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'read task exceeded the bounded retry count';
  end if;

  v_cap_started := public.admin_ai_agent_task_plan_checkpoint(
    '97f20000-0000-4000-8000-0000000000b1', 'agent-recovery-cap',
    encode(extensions.digest(convert_to('Test bounded recovery', 'UTF8'), 'sha256'), 'hex'),
    '[{"step_key":"step_1_1","tool_name":"get_order_metrics","risk":"read_only","depends_on":[]}]'::jsonb,
    v_cap_initial_owner, v_cap_initial_token
  );
  v_cap_run_id := (v_cap_started->>'task_id')::uuid;
  for attempt in 1..4 loop
    perform pg_temp.admin_ai_expire_agent_lease(v_cap_run_id);
    v_cap_worker := ('97f40000-0000-4000-8000-' ||
      lpad(to_hex(attempt + 240), 12, '0'))::uuid;
    v_cap_token := '97f50000-0000-4000-8000-' ||
      lpad(to_hex(attempt + 240), 12, '0');
    v_cap_prepared := public.admin_ai_agent_task_run_resume_prepare(
      '97f20000-0000-4000-8000-0000000000b1', v_cap_run_id,
      'agent-recovery-cap',
      encode(extensions.digest(convert_to('Test bounded recovery', 'UTF8'), 'sha256'), 'hex'),
      v_cap_worker, v_cap_token);
    if (v_cap_prepared->>'lease_generation')::bigint <> attempt + 1 then
      raise exception 'read recovery generation did not advance monotonically: %', v_cap_prepared;
    end if;
  end loop;
  perform pg_temp.admin_ai_expire_agent_lease(v_cap_run_id);
  v_cap_worker := '97f40000-0000-4000-8000-0000000000f5';
  v_cap_token := '97f50000-0000-4000-8000-0000000000f5';
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_run_resume_prepare(
      '97f20000-0000-4000-8000-0000000000b1', v_cap_run_id,
      'agent-recovery-cap',
      encode(extensions.digest(convert_to('Test bounded recovery', 'UTF8'), 'sha256'), 'hex'),
      v_cap_worker, v_cap_token);
  exception when sqlstate '23514' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'agent task exceeded the bounded recovery-claim count';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b1","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_run_id uuid;
  v_cancel jsonb;
begin
  v_run_id := current_setting('test.agent_cancel_run_id')::uuid;
  v_cancel := public.admin_ai_agent_task_run_cancel(v_run_id);
  if v_cancel->>'cancelled' <> 'false'
     or v_cancel->>'reason' <> 'step_in_progress'
     or v_cancel->>'state' <> 'running' then
    raise exception 'active server step was falsely reported as cancelled: %', v_cancel;
  end if;
end;
$$;

reset role;
update public.admin_ai_agent_task_steps step
   set updated_at = now() - interval '6 minutes'
  from public.admin_ai_agent_task_runs run
 where step.task_run_id = run.id
   and run.conversation_id = 'agent-cancel'
   and step.step_key = 'step_1_1';

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b1","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_run_id uuid;
  v_cancel jsonb;
begin
  v_run_id := current_setting('test.agent_cancel_run_id')::uuid;
  v_cancel := public.admin_ai_agent_task_run_cancel(v_run_id);
  if v_cancel->>'cancelled' <> 'true'
     or v_cancel->>'state' <> 'cancelled'
     or v_cancel->>'provenance' <> 'server_agent_task_execution' then
    raise exception 'stale safe-to-cancel server run was not closed: %', v_cancel;
  end if;
end;
$$;

do $$
declare
  v_run_id uuid;
  v_list jsonb;
  v_cancel jsonb;
begin
  v_run_id := current_setting('test.agent_cancel_run_id')::uuid;
  v_list := public.admin_ai_agent_task_runs_list('agent-cancel');
  v_cancel := public.admin_ai_agent_task_run_cancel(v_run_id);
  if v_list->0->'steps'->0->>'state' <> 'cancelled'
     or v_cancel->>'state' <> 'cancelled'
     or v_cancel->>'reason' <> 'run_already_terminal' then
    raise exception 'agent run cancellation was not idempotent: % / %',
      v_list->0->'steps'->0->>'state', v_cancel;
  end if;
end;
$$;

reset role;
set local role service_role;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000001","role":"service_role","aud":"service_role"}', true);
select set_config('request.jwt.claim.role', 'service_role', true);
do $$
declare
  v_denied boolean := false;
  v_result jsonb;
begin
  v_result := public.admin_ai_agent_task_result_checkpoint(
    current_setting('test.agent_resume_run_id')::uuid,
    '97f20000-0000-4000-8000-0000000000b1',
    current_setting('test.agent_resume_generation')::bigint,
    'completed', 'Recovered authorized inventory answer.', '[]'::jsonb);
  if v_result->>'state' <> 'completed'
     or v_result->>'result_text' <> 'Recovered authorized inventory answer.' then
    raise exception 'Admin task result checkpoint failed: %', v_result;
  end if;
  v_result := public.admin_ai_agent_task_result_checkpoint(
    current_setting('test.agent_resume_run_id')::uuid,
    '97f20000-0000-4000-8000-0000000000b1',
    current_setting('test.agent_resume_generation')::bigint,
    'completed', 'Recovered authorized inventory answer.', '[]'::jsonb);
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_result_checkpoint(
      current_setting('test.agent_resume_run_id')::uuid,
      '97f20000-0000-4000-8000-0000000000b1',
      current_setting('test.agent_resume_generation')::bigint,
      'completed', 'Changed stale answer.', '[]'::jsonb);
  exception when sqlstate '23505' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'completed Admin task result accepted a conflicting replay';
  end if;
  begin
    perform public.admin_ai_agent_task_lease_heartbeat(
      current_setting('test.agent_cancel_run_id')::uuid,
      '97f40000-0000-4000-8000-0000000000b6',
      '97f50000-0000-4000-8000-0000000000b6', 1);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'cancelled run accepted a late worker heartbeat';
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_step_checkpoint(
      current_setting('test.agent_cancel_run_id')::uuid,
      'step_1_1', 'failed', 'late_worker_response', null, null,
      current_setting('test.agent_lease_owner_id')::uuid,
      current_setting('test.agent_lease_token'),
      current_setting('test.agent_lease_generation')::bigint);
  exception when sqlstate '23514' or sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'cancelled run accepted a late step checkpoint';
  end if;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b1","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_list jsonb;
  v_resume_list jsonb;
  v_summary jsonb;
begin
  v_list := public.admin_ai_agent_task_runs_list('agent-checkpoint');
  v_resume_list := public.admin_ai_agent_task_runs_list('agent-resume');
  v_summary := public.admin_ai_agent_task_activity_summary(30);
  if jsonb_array_length(v_list) <> 1
     or v_list->0->>'state' <> 'completed'
     or v_list->0->>'provenance' <> 'server_agent_task_execution'
     or jsonb_array_length(v_list->0->'steps') <> 2
     or v_list->0->'steps'->1->'depends_on'->>0 <> 'step_1_1'
     or v_list->0->'steps'->0 ? 'result_hash'
     or v_list->0->'steps'->0 ? 'arguments'
     or jsonb_array_length(v_resume_list) <> 1
     or v_resume_list->0->>'state' <> 'completed'
     or v_resume_list->0->>'result_text' <> 'Recovered authorized inventory answer.'
     or jsonb_array_length(v_resume_list->0->'result_cards') <> 0
     or (v_resume_list->0->'steps'->0->>'attempt_count')::integer <> 2
     or (v_resume_list->0->'steps'->1->>'attempt_count')::integer <> 2
     or v_summary->>'provenance' <> 'server_agent_task_execution'
     or (v_summary->>'runs')::integer <> 5
     or (v_summary->>'completed')::integer <> 2
     or (v_summary->>'blocked')::integer <> 1
     or (v_summary->>'running')::integer <> 1
     or (v_summary->>'cancelled')::integer <> 1
     or (v_summary->>'steps')::integer <> 7 then
    raise exception 'server-owned task history is invalid or exposes payloads: %', v_list;
  end if;
end;
$$;

select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b2","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_denied boolean := false;
begin
  if has_function_privilege(
    'authenticated',
    'public.admin_ai_agent_task_result_checkpoint(uuid,uuid,bigint,text,text,jsonb)',
    'EXECUTE') then
    raise exception 'authenticated role can invoke the privileged result checkpoint';
  end if;
  begin
    perform public.admin_ai_agent_task_runs_list('agent-checkpoint');
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'another staff member read the owner agent task'; end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_run_cancel(
      current_setting('test.agent_cancel_run_id')::uuid);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'another staff member cancelled the owner agent task'; end if;
end;
$$;

reset role;
do $$
declare
  v_cancelled_by uuid;
  v_cancelled_at timestamptz;
  v_reason text;
  v_attempt_count integer;
  v_old_hash_found boolean;
  v_new_hash_found boolean;
  v_failed_attempt_found boolean;
begin
  select run.cancelled_by, run.cancelled_at, run.cancellation_reason
    into v_cancelled_by, v_cancelled_at, v_reason
    from public.admin_ai_agent_task_runs run
   where run.id = current_setting('test.agent_cancel_run_id')::uuid;
  if v_cancelled_by <> '97f20000-0000-4000-8000-0000000000b1'
     or v_cancelled_at is null or v_reason <> 'owner_requested' then
    raise exception 'agent cancellation audit is incomplete';
  end if;
  select count(*),
         bool_or(attempt.result_hash = repeat('d', 64)),
         bool_or(attempt.result_hash = repeat('e', 64)),
         bool_or(attempt.state = 'failed' and attempt.outcome_code = 'provider_timeout')
    into v_attempt_count, v_old_hash_found, v_new_hash_found,
         v_failed_attempt_found
    from public.admin_ai_agent_task_step_attempts attempt
    join public.admin_ai_agent_task_steps step on step.id = attempt.step_id
   where step.task_run_id = current_setting('test.agent_resume_run_id')::uuid;
  if v_attempt_count <> 4 or v_old_hash_found is distinct from true
     or v_new_hash_found is distinct from true
     or v_failed_attempt_found is distinct from true then
    raise exception 'read plan retry audit did not preserve safe attempt hashes';
  end if;
end;
$$;

rollback;
