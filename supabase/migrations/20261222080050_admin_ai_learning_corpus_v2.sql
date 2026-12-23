-- Normalized, resumable storage for large Admin AI learning corpora.
-- Generated rows remain candidates until a separate human review workflow
-- publishes them. This migration does not seed or approve learning content.

create or replace function ai.admin_ai_learning_normalize_text(p_text text)
returns text
language sql
immutable
set search_path = ''
as $fn$
  select btrim(regexp_replace(
    regexp_replace(
      translate(lower(coalesce(p_text, '')),
        'أإآٱىةكًٌٍَُِّْٰـ', 'ااااىهك'),
      '[[:punct:][:space:]]+', ' ', 'g'),
    '[؟،؛]+', ' ', 'g'))
$fn$;

create table if not exists ai.admin_ai_learning_scenarios (
  id uuid primary key default extensions.gen_random_uuid(),
  scenario_key text not null unique
    check (scenario_key ~ '^[a-z0-9_]{2,100}$'),
  source_tool text not null check (source_tool ~ '^[a-z][a-z0-9_]{1,63}$'),
  domain text not null check (domain ~ '^[a-z][a-z0-9_]{1,63}$'),
  intent text not null check (length(btrim(intent)) between 2 and 120),
  risk text not null check (risk in ('read_only', 'write_preview')),
  required_permissions text[] not null default '{}',
  question_ar text not null check (length(btrim(question_ar)) between 8 and 500),
  question_en text not null check (length(btrim(question_en)) between 8 and 500),
  expected_steps jsonb not null check (
    jsonb_typeof(expected_steps) = 'array'
    and jsonb_array_length(expected_steps) between 1 and 6
  ),
  generator_version text not null check (length(btrim(generator_version)) between 1 and 80),
  canonical_hash bytea not null,
  status text not null default 'candidate'
    check (status in ('candidate','validated','pending_review','approved','published','rejected','archived')),
  synthetic_fixture boolean not null default true,
  created_by uuid,
  submitted_by uuid,
  reviewed_by uuid,
  published_by uuid,
  review_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  submitted_at timestamptz,
  reviewed_at timestamptz,
  published_at timestamptz,
  archived_at timestamptz
);

create index if not exists ix_admin_ai_learning_scenarios_status
  on ai.admin_ai_learning_scenarios(status, domain, id);
create index if not exists ix_admin_ai_learning_scenarios_tool
  on ai.admin_ai_learning_scenarios(source_tool, status);
create index if not exists ix_admin_ai_learning_scenarios_permissions
  on ai.admin_ai_learning_scenarios using gin(required_permissions);

create table if not exists ai.admin_ai_learning_generation_jobs (
  id uuid primary key default extensions.gen_random_uuid(),
  dataset_version text not null check (length(btrim(dataset_version)) between 1 and 80),
  generator_version text not null check (length(btrim(generator_version)) between 1 and 80),
  status text not null default 'pending'
    check (status in ('pending','running','paused','completed','cancelled','failed')),
  cursor text,
  generated_count bigint not null default 0 check (generated_count >= 0),
  inserted_count bigint not null default 0 check (inserted_count >= 0),
  duplicate_count bigint not null default 0 check (duplicate_count >= 0),
  claim_count integer not null default 0 check (claim_count between 0 and 5),
  lease_generation bigint not null default 0 check (lease_generation >= 0),
  lease_token_hash bytea,
  lease_expires_at timestamptz,
  heartbeat_at timestamptz,
  last_error_code text,
  created_by uuid,
  created_at timestamptz not null default now(),
  started_at timestamptz,
  finished_at timestamptz,
  updated_at timestamptz not null default now()
);

create index if not exists ix_admin_ai_learning_jobs_recent
  on ai.admin_ai_learning_generation_jobs(status, updated_at desc, id);

create table if not exists ai.admin_ai_learning_utterances (
  id uuid primary key default extensions.gen_random_uuid(),
  scenario_id uuid not null references ai.admin_ai_learning_scenarios(id) on delete restrict,
  generation_job_id uuid references ai.admin_ai_learning_generation_jobs(id) on delete set null,
  candidate_key text not null unique check (length(btrim(candidate_key)) between 2 and 140),
  dialect text not null check (dialect in ('en','ar_msa','ar_egyptian','ar_saudi','ar_gulf','mixed')),
  label text not null check (label in ('positive','negative','clarify')),
  utterance text not null check (length(btrim(utterance)) between 8 and 500),
  normalized_text text generated always as (ai.admin_ai_learning_normalize_text(utterance)) stored,
  utterance_hash bytea not null,
  generator_version text not null check (length(btrim(generator_version)) between 1 and 80),
  status text not null default 'candidate'
    check (status in ('candidate','validated','pending_review','approved','published','rejected','archived')),
  synthetic_fixture boolean not null default true,
  created_by uuid,
  submitted_by uuid,
  reviewed_by uuid,
  published_by uuid,
  review_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  submitted_at timestamptz,
  reviewed_at timestamptz,
  published_at timestamptz,
  archived_at timestamptz,
  unique (utterance_hash)
);

create table if not exists ai.admin_ai_learning_review_events (
  id uuid primary key default extensions.gen_random_uuid(),
  target_kind text not null check (target_kind in ('scenario','utterance')),
  target_id uuid not null,
  action text not null,
  from_status text,
  to_status text not null,
  actor_user_id uuid not null,
  reason text,
  happened_at timestamptz not null default now()
);
create index if not exists ix_admin_ai_learning_review_history
  on ai.admin_ai_learning_review_events(target_kind, target_id, happened_at desc);

create or replace function ai.admin_ai_learning_set_utterance_hash()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  new.utterance_hash := extensions.digest(
    convert_to(ai.admin_ai_learning_normalize_text(new.utterance), 'UTF8'),
    'sha256'
  );
  return new;
end;
$fn$;
create trigger trg_admin_ai_learning_utterance_hash
before insert or update of utterance on ai.admin_ai_learning_utterances
for each row execute function ai.admin_ai_learning_set_utterance_hash();

create index if not exists ix_admin_ai_learning_utterances_scenario
  on ai.admin_ai_learning_utterances(scenario_id, status, id);
create index if not exists ix_admin_ai_learning_utterances_dialect
  on ai.admin_ai_learning_utterances(dialect, status, id);
create index if not exists ix_admin_ai_learning_utterances_search
  on ai.admin_ai_learning_utterances using gin (
    to_tsvector('simple'::regconfig, normalized_text)
  );
create index if not exists ix_admin_ai_learning_utterances_near_duplicate
  on ai.admin_ai_learning_utterances using gin (normalized_text extensions.gin_trgm_ops);

alter table ai.admin_ai_learning_scenarios enable row level security;
alter table ai.admin_ai_learning_generation_jobs enable row level security;
alter table ai.admin_ai_learning_utterances enable row level security;
alter table ai.admin_ai_learning_review_events enable row level security;
revoke all on ai.admin_ai_learning_scenarios from public, anon, authenticated, service_role;
revoke all on ai.admin_ai_learning_generation_jobs from public, anon, authenticated, service_role;
revoke all on ai.admin_ai_learning_utterances from public, anon, authenticated, service_role;
revoke all on ai.admin_ai_learning_review_events from public, anon, authenticated, service_role;
revoke all on function ai.admin_ai_learning_normalize_text(text)
  from public, anon, authenticated, service_role;
revoke all on function ai.admin_ai_learning_set_utterance_hash()
  from public, anon, authenticated, service_role;

create or replace function public.admin_ai_learning_generation_job_create(
  p_dataset_version text,
  p_generator_version text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_id uuid;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if nullif(btrim(p_dataset_version), '') is null
     or length(p_dataset_version) > 80
     or nullif(btrim(p_generator_version), '') is null
     or length(p_generator_version) > 80 then
    raise exception 'invalid learning generation version' using errcode = '22023';
  end if;
  insert into ai.admin_ai_learning_generation_jobs(dataset_version, generator_version, created_by)
  values (btrim(p_dataset_version), btrim(p_generator_version), auth.uid())
  returning id into v_id;
  return v_id;
end;
$fn$;

create or replace function public.admin_ai_learning_corpus_review_batch(
  p_target text,
  p_ids uuid[],
  p_action text,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_id uuid;
  v_from text;
  v_to text;
  v_reason text := left(btrim(coalesce(p_reason, '')), 500);
  v_changed integer := 0;
  v_created_by uuid;
  v_submitted_by uuid;
  v_reviewed_by uuid;
  v_canonical_status text;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_target not in ('scenario','utterance')
     or p_action not in ('submit','approve','reject','publish','archive')
     or p_ids is null or cardinality(p_ids) not between 1 and 100 then
    raise exception 'invalid learning review request' using errcode = '22023';
  end if;
  if p_action in ('reject','archive') and v_reason = '' then
    raise exception 'a reason is required for rejection or archive' using errcode = '22023';
  end if;

  for v_id in select distinct unnest(p_ids) order by 1 loop
    if p_target = 'scenario' then
      select status, created_by, submitted_by, reviewed_by
        into v_from, v_created_by, v_submitted_by, v_reviewed_by
        from ai.admin_ai_learning_scenarios where id = v_id for update;
      if not found then raise exception 'learning scenario not found' using errcode = 'P0002'; end if;
    else
      select u.status, u.created_by, u.submitted_by, u.reviewed_by, s.status
        into v_from, v_created_by, v_submitted_by, v_reviewed_by, v_canonical_status
        from ai.admin_ai_learning_utterances u
        join ai.admin_ai_learning_scenarios s on s.id = u.scenario_id
       where u.id = v_id for update of u;
      if not found then raise exception 'learning utterance not found' using errcode = 'P0002'; end if;
    end if;

    if p_action = 'submit' then
      if v_from not in ('candidate','validated')
         or (v_created_by is not null and v_created_by <> auth.uid()) then
        raise exception 'only the candidate author can submit a learning record' using errcode = '42501';
      end if;
      v_to := 'pending_review';
    elsif p_action = 'approve' then
      if v_from <> 'pending_review'
         or v_submitted_by is null
         or v_submitted_by = auth.uid()
         or (v_created_by is not null and v_created_by = auth.uid()) then
        raise exception 'a separate reviewer must approve a pending learning record' using errcode = '42501';
      end if;
      v_to := 'approved';
    elsif p_action = 'reject' then
      if v_from <> 'pending_review'
         or v_submitted_by is null
         or v_submitted_by = auth.uid()
         or (v_created_by is not null and v_created_by = auth.uid()) then
        raise exception 'a separate reviewer must reject a pending learning record' using errcode = '42501';
      end if;
      v_to := 'rejected';
    elsif p_action = 'publish' then
      if v_from <> 'approved'
         or v_reviewed_by is null
         or v_reviewed_by = v_created_by
         or (p_target = 'utterance' and v_canonical_status <> 'published') then
        raise exception 'only an independently reviewed record with a published canonical scenario can be published' using errcode = '42501';
      end if;
      v_to := 'published';
    else
      if v_from <> 'published' then
        raise exception 'only published learning records can be archived' using errcode = '22023';
      end if;
      v_to := 'archived';
    end if;

    if p_target = 'scenario' then
      update ai.admin_ai_learning_scenarios
         set status = v_to,
             submitted_by = case when p_action = 'submit' then auth.uid() else submitted_by end,
             submitted_at = case when p_action = 'submit' then now() else submitted_at end,
             reviewed_by = case when p_action in ('approve','reject') then auth.uid() else reviewed_by end,
             reviewed_at = case when p_action in ('approve','reject') then now() else reviewed_at end,
             published_by = case when p_action = 'publish' then auth.uid() else published_by end,
             published_at = case when p_action = 'publish' then now() else published_at end,
             archived_at = case when p_action = 'archive' then now() else archived_at end,
             review_reason = case when p_action in ('reject','archive') then v_reason else review_reason end,
             updated_at = now()
       where id = v_id;
    else
      update ai.admin_ai_learning_utterances
         set status = v_to,
             submitted_by = case when p_action = 'submit' then auth.uid() else submitted_by end,
             submitted_at = case when p_action = 'submit' then now() else submitted_at end,
             reviewed_by = case when p_action in ('approve','reject') then auth.uid() else reviewed_by end,
             reviewed_at = case when p_action in ('approve','reject') then now() else reviewed_at end,
             published_by = case when p_action = 'publish' then auth.uid() else published_by end,
             published_at = case when p_action = 'publish' then now() else published_at end,
             archived_at = case when p_action = 'archive' then now() else archived_at end,
             review_reason = case when p_action in ('reject','archive') then v_reason else review_reason end,
             updated_at = now()
       where id = v_id;
    end if;
    insert into ai.admin_ai_learning_review_events(
      target_kind, target_id, action, from_status, to_status, actor_user_id, reason
    ) values (p_target, v_id, p_action, v_from, v_to, auth.uid(), nullif(v_reason, ''));
    v_changed := v_changed + 1;
  end loop;
  return jsonb_build_object('target', p_target, 'action', p_action, 'changed', v_changed);
end;
$fn$;

create or replace function public.admin_ai_learning_corpus_review_examples(
  p_utterance_ids uuid[],
  p_action text,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_scenario_ids uuid[];
  v_actionable_scenario_ids uuid[];
  v_scenario_result jsonb;
  v_utterance_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_utterance_ids is null or cardinality(p_utterance_ids) not between 1 and 100
     or p_action not in ('submit','approve','reject','publish','archive') then
    raise exception 'invalid learning example review request' using errcode = '22023';
  end if;
  select array_agg(distinct u.scenario_id order by u.scenario_id)
    into v_scenario_ids
    from ai.admin_ai_learning_utterances u
   where u.id = any(p_utterance_ids);
  if cardinality(v_scenario_ids) is null then
    raise exception 'learning utterance not found' using errcode = 'P0002';
  end if;

  select array_agg(id order by id) into v_actionable_scenario_ids
    from ai.admin_ai_learning_scenarios
   where id = any(v_scenario_ids)
     and case p_action
       when 'submit' then status in ('candidate','validated')
       when 'approve' then status = 'pending_review'
       when 'reject' then status = 'pending_review'
       when 'publish' then status = 'approved'
       when 'archive' then status = 'published'
       else false
     end;
  if cardinality(v_actionable_scenario_ids) > 0 then
    v_scenario_result := public.admin_ai_learning_corpus_review_batch(
      'scenario', v_actionable_scenario_ids, p_action, p_reason
    );
  end if;
  v_utterance_result := public.admin_ai_learning_corpus_review_batch(
    'utterance', p_utterance_ids, p_action, p_reason
  );
  return jsonb_build_object(
    'action', p_action,
    'scenarios', coalesce((v_scenario_result->>'changed')::integer, 0),
    'utterances', coalesce((v_utterance_result->>'changed')::integer, 0)
  );
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_claim(p_job_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_job ai.admin_ai_learning_generation_jobs%rowtype;
  v_token uuid := extensions.gen_random_uuid();
begin
  select * into v_job from ai.admin_ai_learning_generation_jobs
   where id = p_job_id for update;
  if not found then raise exception 'learning generation job not found' using errcode = 'P0002'; end if;
  if v_job.status = 'running' and v_job.lease_expires_at > now() then
    raise exception 'learning generation job lease is active' using errcode = '55P03';
  end if;
  if v_job.status not in ('pending','running') or v_job.claim_count >= 5 then
    raise exception 'learning generation job cannot be claimed' using errcode = '22023';
  end if;
  update ai.admin_ai_learning_generation_jobs
     set status = 'running',
         claim_count = claim_count + 1,
         lease_generation = lease_generation + 1,
         lease_token_hash = extensions.digest(convert_to(v_token::text, 'UTF8'), 'sha256'),
         lease_expires_at = now() + interval '90 seconds',
         heartbeat_at = now(),
         started_at = coalesce(started_at, now()),
         updated_at = now()
   where id = p_job_id returning * into v_job;
  return jsonb_build_object(
    'job_id', v_job.id,
    'lease_token', v_token,
    'lease_generation', v_job.lease_generation,
    'cursor', v_job.cursor,
    'lease_expires_at', v_job.lease_expires_at
  );
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_heartbeat(
  p_job_id uuid,
  p_lease_token uuid,
  p_lease_generation bigint
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_expiry timestamptz;
begin
  update ai.admin_ai_learning_generation_jobs
     set heartbeat_at = now(), lease_expires_at = now() + interval '90 seconds', updated_at = now()
   where id = p_job_id
     and status = 'running'
     and lease_generation = p_lease_generation
     and lease_expires_at > now()
     and lease_token_hash = extensions.digest(convert_to(p_lease_token::text, 'UTF8'), 'sha256')
  returning lease_expires_at into v_expiry;
  if v_expiry is null then raise exception 'learning generation lease is stale' using errcode = '40001'; end if;
  return v_expiry;
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_fail(
  p_job_id uuid,
  p_lease_token uuid,
  p_lease_generation bigint,
  p_error_code text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_job ai.admin_ai_learning_generation_jobs%rowtype;
begin
  if p_error_code is null or p_error_code !~ '^[a-z][a-z0-9_]{0,79}$' then
    raise exception 'invalid learning worker error code' using errcode = '22023';
  end if;
  update ai.admin_ai_learning_generation_jobs
     set status = 'failed',
         last_error_code = p_error_code,
         lease_token_hash = null,
         lease_expires_at = null,
         finished_at = now(),
         updated_at = now()
   where id = p_job_id
     and status = 'running'
     and lease_generation = p_lease_generation
     and lease_expires_at > now()
     and lease_token_hash = extensions.digest(convert_to(p_lease_token::text, 'UTF8'), 'sha256')
  returning * into v_job;
  if not found then raise exception 'learning generation lease is stale' using errcode = '40001'; end if;
  return jsonb_build_object(
    'id', v_job.id, 'status', v_job.status,
    'claim_count', v_job.claim_count,
    'lease_generation', v_job.lease_generation,
    'last_error_code', v_job.last_error_code
  );
end;
$fn$;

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
  return jsonb_build_object(
    'job_id', p_job_id,
    'generated', v_batch_count,
    'inserted', v_inserted,
    'duplicates', v_batch_count - v_inserted,
    'cursor', p_next_cursor,
    'done', p_done
  );
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_control(
  p_job_id uuid,
  p_action text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_job ai.admin_ai_learning_generation_jobs%rowtype;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_action not in ('pause','resume','retry','cancel') then
    raise exception 'invalid generation job action' using errcode = '22023';
  end if;
  select * into v_job from ai.admin_ai_learning_generation_jobs where id = p_job_id for update;
  if not found then raise exception 'learning generation job not found' using errcode = 'P0002'; end if;
  if p_action = 'pause' and v_job.status = 'running' then
    update ai.admin_ai_learning_generation_jobs
       set status = 'paused', lease_generation = lease_generation + 1,
           lease_token_hash = null, lease_expires_at = null, updated_at = now()
     where id = p_job_id returning * into v_job;
  elsif p_action = 'resume' and v_job.status = 'paused' then
    update ai.admin_ai_learning_generation_jobs
       set status = 'pending', updated_at = now()
     where id = p_job_id returning * into v_job;
  elsif p_action = 'retry' and v_job.status = 'failed' and v_job.claim_count < 5 then
    update ai.admin_ai_learning_generation_jobs
       set status = 'pending', lease_generation = lease_generation + 1,
           lease_token_hash = null, lease_expires_at = null,
           last_error_code = null, finished_at = null, updated_at = now()
     where id = p_job_id returning * into v_job;
  elsif p_action = 'cancel' and v_job.status in ('pending','running','paused','failed') then
    update ai.admin_ai_learning_generation_jobs
       set status = 'cancelled', lease_generation = lease_generation + 1,
           lease_token_hash = null, lease_expires_at = null, finished_at = now(), updated_at = now()
     where id = p_job_id returning * into v_job;
  else
    raise exception 'generation job action is invalid for its current state' using errcode = '22023';
  end if;
  return jsonb_build_object(
    'id', v_job.id, 'status', v_job.status, 'cursor', v_job.cursor,
    'generated_count', v_job.generated_count, 'inserted_count', v_job.inserted_count,
    'duplicate_count', v_job.duplicate_count, 'lease_generation', v_job.lease_generation
  );
end;
$fn$;

create or replace function public.admin_ai_learning_generation_job_list(p_limit integer default 50)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  return query
  select jsonb_build_object(
    'id', j.id, 'dataset_version', j.dataset_version,
    'generator_version', j.generator_version, 'status', j.status,
    'cursor', j.cursor, 'generated_count', j.generated_count,
    'inserted_count', j.inserted_count, 'duplicate_count', j.duplicate_count,
    'claim_count', j.claim_count, 'lease_generation', j.lease_generation,
    'heartbeat_at', j.heartbeat_at, 'last_error_code', j.last_error_code,
    'created_at', j.created_at, 'updated_at', j.updated_at
  )
  from ai.admin_ai_learning_generation_jobs j
  order by j.created_at desc, j.id desc
  limit greatest(1, least(coalesce(p_limit, 50), 100));
end;
$fn$;

create or replace function public.admin_ai_learning_corpus_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'canonical_scenarios', (select count(*) from ai.admin_ai_learning_scenarios),
    'unique_utterances', count(*),
    'candidate', count(*) filter (where u.status = 'candidate'),
    'validated', count(*) filter (where u.status = 'validated'),
    'pending_review', count(*) filter (where u.status = 'pending_review'),
    'approved', count(*) filter (where u.status = 'approved'),
    'published', count(*) filter (where u.status = 'published'),
    'rejected', count(*) filter (where u.status = 'rejected'),
    'dialects', count(distinct u.dialect),
    'domains', (select count(distinct s.domain) from ai.admin_ai_learning_scenarios s),
    'tools', (select count(distinct s.source_tool) from ai.admin_ai_learning_scenarios s),
    'active_jobs', (select count(*) from ai.admin_ai_learning_generation_jobs where status in ('pending','running','paused'))
  ) into v_result
  from ai.admin_ai_learning_utterances u;
  return coalesce(v_result, '{}'::jsonb);
end;
$fn$;

create or replace function public.admin_ai_learning_utterance_page(
  p_after_id uuid default null,
  p_status text default null,
  p_domain text default null,
  p_dialect text default null,
  p_query text default null,
  p_limit integer default 50
)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_query text := ai.admin_ai_learning_normalize_text(left(coalesce(p_query, ''), 500));
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_status is not null and p_status not in ('candidate','validated','pending_review','approved','published','rejected','archived') then
    raise exception 'invalid learning status' using errcode = '22023';
  end if;
  return query
  select jsonb_build_object(
    'id', u.id, 'scenario_id', s.id,
    'candidate_key', u.candidate_key, 'scenario_key', s.scenario_key,
    'source_tool', s.source_tool, 'domain', s.domain, 'intent', s.intent,
    'risk', s.risk, 'required_permissions', s.required_permissions,
    'dialect', u.dialect, 'label', u.label, 'utterance', u.utterance,
    'question_ar', s.question_ar, 'question_en', s.question_en,
    'expected_steps', s.expected_steps, 'status', u.status,
    'generator_version', u.generator_version, 'created_at', u.created_at,
    'updated_at', u.updated_at
  )
  from ai.admin_ai_learning_utterances u
  join ai.admin_ai_learning_scenarios s on s.id = u.scenario_id
  where (p_after_id is null or u.id > p_after_id)
    and (p_status is null or u.status = p_status)
    and (p_domain is null or s.domain = p_domain)
    and (p_dialect is null or u.dialect = p_dialect)
    and (v_query = '' or to_tsvector('simple'::regconfig, u.normalized_text)
      @@ plainto_tsquery('simple', v_query))
  order by u.id
  limit greatest(1, least(coalesce(p_limit, 50), 100));
end;
$fn$;

create or replace function public.admin_ai_learning_review_history(
  p_target text,
  p_target_id uuid,
  p_before_at timestamptz default null,
  p_before_id uuid default null,
  p_limit integer default 50
)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_target not in ('scenario','utterance') or p_target_id is null
     or ((p_before_at is null) <> (p_before_id is null)) then
    raise exception 'invalid learning review history cursor' using errcode = '22023';
  end if;
  return query
  select jsonb_build_object(
    'id', e.id, 'target', e.target_kind, 'target_id', e.target_id,
    'action', e.action, 'from_status', e.from_status,
    'to_status', e.to_status, 'actor_user_id', e.actor_user_id,
    'reason', e.reason, 'happened_at', e.happened_at
  )
  from ai.admin_ai_learning_review_events e
  where (
      (e.target_kind = p_target and e.target_id = p_target_id)
      or (
        p_target = 'utterance'
        and e.target_kind = 'scenario'
        and e.target_id = (
          select u.scenario_id from ai.admin_ai_learning_utterances u
           where u.id = p_target_id
        )
      )
    )
    and (p_before_at is null or (e.happened_at, e.id) < (p_before_at, p_before_id))
  order by e.happened_at desc, e.id desc
  limit greatest(1, least(coalesce(p_limit, 50), 100));
end;
$fn$;

create or replace function public.admin_ai_learning_near_duplicates(
  p_query text,
  p_threshold real default 0.82,
  p_limit integer default 10
)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_query text := ai.admin_ai_learning_normalize_text(left(coalesce(p_query, ''), 500));
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if length(v_query) < 8 or coalesce(p_threshold, 0) < 0.7 or coalesce(p_threshold, 2) > 1 then
    raise exception 'invalid near-duplicate query' using errcode = '22023';
  end if;
  return query
  select jsonb_build_object(
    'id', u.id, 'candidate_key', u.candidate_key, 'scenario_key', s.scenario_key,
    'utterance', u.utterance, 'status', u.status,
    'similarity', extensions.similarity(u.normalized_text, v_query)
  )
  from ai.admin_ai_learning_utterances u
  join ai.admin_ai_learning_scenarios s on s.id = u.scenario_id
  where u.normalized_text OPERATOR(extensions.%) v_query
    and extensions.similarity(u.normalized_text, v_query) >= p_threshold
  order by extensions.similarity(u.normalized_text, v_query) desc, u.id
  limit greatest(1, least(coalesce(p_limit, 10), 50));
end;
$fn$;

create or replace function public.admin_ai_learning_utterances_retrieve(
  p_query text,
  p_limit integer default 6
)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_query text := ai.admin_ai_learning_normalize_text(left(btrim(coalesce(p_query, '')), 500));
  v_tsquery tsquery;
begin
  if not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if v_query = '' then return; end if;
  v_tsquery := plainto_tsquery('simple', v_query);
  if numnode(v_tsquery) = 0 then return; end if;
  return query
  select jsonb_build_object(
    'knowledge_key', s.scenario_key,
    'version', 1,
    'payload', jsonb_build_object(
      'learning_schema_version', 1,
      'intent', s.intent,
      'dialect', u.dialect,
      'label', u.label,
      'question_ar', s.question_ar,
      'question_en', s.question_en,
      'utterance', u.utterance,
      'expected_steps', s.expected_steps,
      'required_permissions', s.required_permissions,
      'preconditions', '[]'::jsonb,
      'common_misunderstandings', '[]'::jsonb
    ),
    'lexical_score', ts_rank_cd(
      to_tsvector('simple'::regconfig, u.normalized_text), v_tsquery
    )
  )
  from ai.admin_ai_learning_utterances u
  join ai.admin_ai_learning_scenarios s on s.id = u.scenario_id
  where u.status = 'published'
    and s.status = 'published'
    and ai.admin_ai_learning_normalize_text(u.utterance) <> ''
    and to_tsvector('simple'::regconfig, u.normalized_text) @@ v_tsquery
  order by ts_rank_cd(to_tsvector('simple'::regconfig, u.normalized_text), v_tsquery) desc,
    s.scenario_key, u.id
  limit greatest(1, least(coalesce(p_limit, 6), 8));
end;
$fn$;

revoke all on function public.admin_ai_learning_generation_job_create(text, text)
  from public, anon;
revoke all on function public.admin_ai_learning_corpus_review_batch(text, uuid[], text, text)
  from public, anon, service_role;
revoke all on function public.admin_ai_learning_corpus_review_examples(uuid[], text, text)
  from public, anon, service_role;
revoke all on function public.admin_ai_learning_generation_job_claim(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_ai_learning_generation_job_heartbeat(uuid, uuid, bigint)
  from public, anon, authenticated;
revoke all on function public.admin_ai_learning_generation_job_fail(uuid, uuid, bigint, text)
  from public, anon, authenticated;
revoke all on function public.admin_ai_learning_generation_job_ingest(uuid, uuid, bigint, text, text, jsonb, boolean)
  from public, anon, authenticated;
revoke all on function public.admin_ai_learning_generation_job_control(uuid, text)
  from public, anon;
revoke all on function public.admin_ai_learning_generation_job_list(integer)
  from public, anon;
revoke all on function public.admin_ai_learning_corpus_stats()
  from public, anon;
revoke all on function public.admin_ai_learning_utterance_page(uuid, text, text, text, text, integer)
  from public, anon;
revoke all on function public.admin_ai_learning_review_history(text, uuid, timestamptz, uuid, integer)
  from public, anon;
revoke all on function public.admin_ai_learning_near_duplicates(text, real, integer)
  from public, anon;
revoke all on function public.admin_ai_learning_utterances_retrieve(text, integer)
  from public, anon;
grant execute on function public.admin_ai_learning_generation_job_create(text, text)
  to authenticated;
grant execute on function public.admin_ai_learning_corpus_review_batch(text, uuid[], text, text)
  to authenticated;
grant execute on function public.admin_ai_learning_corpus_review_examples(uuid[], text, text)
  to authenticated;
grant execute on function public.admin_ai_learning_generation_job_control(uuid, text)
  to authenticated;
grant execute on function public.admin_ai_learning_generation_job_list(integer)
  to authenticated;
grant execute on function public.admin_ai_learning_corpus_stats()
  to authenticated;
grant execute on function public.admin_ai_learning_utterance_page(uuid, text, text, text, text, integer)
  to authenticated;
grant execute on function public.admin_ai_learning_review_history(text, uuid, timestamptz, uuid, integer)
  to authenticated;
grant execute on function public.admin_ai_learning_near_duplicates(text, real, integer)
  to authenticated;
grant execute on function public.admin_ai_learning_utterances_retrieve(text, integer)
  to authenticated;
grant execute on function public.admin_ai_learning_generation_job_claim(uuid)
  to service_role;
grant execute on function public.admin_ai_learning_generation_job_heartbeat(uuid, uuid, bigint)
  to service_role;
grant execute on function public.admin_ai_learning_generation_job_fail(uuid, uuid, bigint, text)
  to service_role;
grant execute on function public.admin_ai_learning_generation_job_ingest(uuid, uuid, bigint, text, text, jsonb, boolean)
  to service_role;

comment on table ai.admin_ai_learning_scenarios is
  'Normalized canonical Admin AI scenarios. Capability-derived input is unreviewed until an explicit staff review transition.';
comment on table ai.admin_ai_learning_utterances is
  'One natural-language variation per row for scalable multilingual search and exact deduplication.';
comment on table ai.admin_ai_learning_generation_jobs is
  'Durable bounded generation/import checkpoints with expiring worker leases and fencing generations.';
