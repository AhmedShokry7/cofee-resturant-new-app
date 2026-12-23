-- Make the learning database-size limit a transactional ingestion boundary.
-- If a page would cross the configured database cap, roll back that whole
-- page, pause its job, and suspend the scheduler for an explicit review.

create or replace function public.admin_ai_learning_generation_job_ingest(
  p_job_id uuid,
  p_lease_token uuid,
  p_lease_generation bigint,
  p_start_cursor text,
  p_next_cursor text,
  p_batch jsonb,
  p_done boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_job ai.admin_ai_learning_generation_jobs%rowtype;
  v_item jsonb;
  v_scenario_id uuid;
  v_saved_hash bytea;
  v_scenario_doc jsonb;
  v_scenario_hash bytea;
  v_normalized text;
  v_inserted bigint := 0;
  v_rows bigint;
  v_batch_count integer;
  v_max_database_bytes bigint;
begin
  if p_batch is null or jsonb_typeof(p_batch) <> 'array' then
    raise exception 'learning batch must be an array' using errcode = '22023';
  end if;
  if p_done is null then
    raise exception 'learning completion marker is required' using errcode = '22023';
  end if;
  v_batch_count := jsonb_array_length(p_batch);
  if v_batch_count > 250 then
    raise exception 'learning batch exceeds 250 rows' using errcode = '22023';
  end if;

  -- Match dispatcher lock ordering: state first, then the job lease row.
  -- Keep the cap fixed for the complete transaction while validating and
  -- writing one bounded page.
  select max_database_bytes into v_max_database_bytes
    from ai.admin_ai_learning_dispatch_state
   where singleton
   for update;
  if not found then
    raise exception 'learning dispatcher state is unavailable' using errcode = '55000';
  end if;

  select * into v_job from ai.admin_ai_learning_generation_jobs
   where id = p_job_id for update;
  if not found or v_job.status <> 'running'
     or v_job.lease_generation <> p_lease_generation
     or v_job.lease_expires_at <= now()
     or v_job.lease_token_hash is distinct from
       extensions.digest(convert_to(p_lease_token::text, 'UTF8'), 'sha256') then
    raise exception 'learning generation lease is stale' using errcode = '40001';
  end if;
  if v_job.cursor is distinct from p_start_cursor then
    raise exception 'learning generation cursor changed' using errcode = '40001';
  end if;
  if not p_done
     and (p_next_cursor is null or p_next_cursor is not distinct from p_start_cursor) then
    raise exception 'an unfinished learning batch must advance its cursor' using errcode = '22023';
  end if;

  begin
    for v_item in select value from jsonb_array_elements(p_batch) as row(value) loop
      if v_item->>'review_status' is distinct from 'candidate'
         or v_item->>'generator_version' is distinct from v_job.generator_version
         or v_item->>'synthetic_fixture' is distinct from 'true'
         or v_item->>'label' is null
         or v_item->>'label' not in ('positive','negative','clarify')
         or v_item->>'dialect' is null
         or v_item->>'dialect' not in ('en','ar_msa','ar_egyptian','ar_saudi','ar_gulf','mixed')
         or jsonb_typeof(v_item->'expected_steps') is distinct from 'array'
         or coalesce(jsonb_array_length(v_item->'expected_steps'), 0) not between 1 and 6
         or jsonb_typeof(v_item->'required_permissions') is distinct from 'array' then
        raise exception 'invalid synthetic learning candidate' using errcode = '22023';
      end if;

      v_scenario_doc := jsonb_build_object(
        'source_tool', v_item->>'source_tool',
        'domain', v_item->>'domain',
        'intent', v_item->>'intent',
        'risk', v_item->>'risk',
        'required_permissions', v_item->'required_permissions',
        'question_ar', v_item->>'question_ar',
        'question_en', v_item->>'question_en',
        'expected_steps', v_item->'expected_steps',
        'generator_version', v_job.generator_version
      );
      v_scenario_hash := extensions.digest(convert_to(v_scenario_doc::text, 'UTF8'), 'sha256');
      insert into ai.admin_ai_learning_scenarios(
        scenario_key, source_tool, domain, intent, risk, required_permissions,
        question_ar, question_en, expected_steps, generator_version, canonical_hash,
        synthetic_fixture, status, created_by
      ) values (
        v_item->>'canonical_scenario_key', v_item->>'source_tool', v_item->>'domain',
        v_item->>'intent', v_item->>'risk',
        array(select jsonb_array_elements_text(v_item->'required_permissions')),
        v_item->>'question_ar', v_item->>'question_en', v_item->'expected_steps',
        v_job.generator_version, v_scenario_hash, true, 'candidate', v_job.created_by
      ) on conflict (scenario_key) do nothing;
      select id, canonical_hash into v_scenario_id, v_saved_hash
        from ai.admin_ai_learning_scenarios
       where scenario_key = v_item->>'canonical_scenario_key';
      if v_saved_hash is distinct from v_scenario_hash then
        raise exception 'canonical learning scenario changed under the same key' using errcode = '23505';
      end if;

      v_normalized := ai.admin_ai_learning_normalize_text(v_item->>'utterance');
      if length(v_normalized) < 8
         or v_item->>'candidate_key' is null
         or v_item->>'utterance' ~* '[[:alnum:]._%+-]+@[[:alnum:].-]+\.[a-z]{2,}' then
        raise exception 'invalid or sensitive learning utterance' using errcode = '22023';
      end if;
      insert into ai.admin_ai_learning_utterances(
        scenario_id, generation_job_id, candidate_key, dialect, label,
        utterance, generator_version, synthetic_fixture, status, created_by
      ) values (
        v_scenario_id, p_job_id, v_item->>'candidate_key', v_item->>'dialect',
        v_item->>'label', v_item->>'utterance', v_job.generator_version, true,
        'candidate', v_job.created_by
      ) on conflict do nothing;
      get diagnostics v_rows = row_count;
      v_inserted := v_inserted + v_rows;
    end loop;

    update ai.admin_ai_learning_generation_jobs
       set cursor = p_next_cursor,
           generated_count = generated_count + v_batch_count,
           inserted_count = inserted_count + v_inserted,
           duplicate_count = duplicate_count + (v_batch_count - v_inserted),
           status = case when p_done then 'completed' else 'running' end,
           finished_at = case when p_done then now() else null end,
           lease_token_hash = case when p_done then null else lease_token_hash end,
           lease_expires_at = case when p_done then null else now() + interval '90 seconds' end,
           heartbeat_at = now(),
           updated_at = now()
     where id = p_job_id;

    if pg_database_size(current_database()) > v_max_database_bytes then
      raise exception 'learning database size limit reached' using errcode = 'AI001';
    end if;

    return jsonb_build_object(
      'job_id', p_job_id,
      'generated', v_batch_count,
      'inserted', v_inserted,
      'duplicates', v_batch_count - v_inserted,
      'cursor', p_next_cursor,
      'done', p_done
    );
  exception when sqlstate 'AI001' then
    -- The nested exception block rolls back every scenario, utterance, job
    -- counter and cursor change from this page before the safety latch below.
    update ai.admin_ai_learning_dispatch_state
       set enabled = false,
           suspended_reason = 'database_size_limit',
           dispatch_generation = dispatch_generation + 1,
           dispatch_token_hash = null,
           dispatch_lease_expires_at = null,
           updated_at = now()
     where singleton;
    update ai.admin_ai_learning_generation_jobs
       set status = 'paused',
           lease_generation = lease_generation + 1,
           lease_token_hash = null,
           lease_expires_at = null,
           next_attempt_at = null,
           last_error_code = 'database_size_limit',
           finished_at = null,
           updated_at = now()
     where id = p_job_id
       and status = 'running'
       and lease_generation = p_lease_generation
       and lease_token_hash = extensions.digest(convert_to(p_lease_token::text, 'UTF8'), 'sha256');
    if not found then
      raise exception 'learning generation lease changed while pausing at capacity' using errcode = '40001';
    end if;
    return jsonb_build_object(
      'job_id', p_job_id,
      'status', 'paused',
      'reason', 'database_size_limit',
      'generated', 0,
      'inserted', 0,
      'duplicates', 0,
      'database_bytes', pg_database_size(current_database()),
      'max_database_bytes', v_max_database_bytes
    );
  end;
end;
$fn$;
