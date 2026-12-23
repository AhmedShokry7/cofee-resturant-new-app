-- Forward-only contract for the compact learning corpus indexes and RPCs.
-- Run on isolated PostgreSQL with the Admin AI learning base migration applied.
\set ON_ERROR_STOP on
begin;

\ir ../migrations/20261222165009_admin_ai_learning_index_capacity.sql
\ir ../migrations/20261222171023_admin_ai_learning_ingest_capacity_fence.sql

do $$
declare
  v_near_duplicate_index text;
  v_search_index text;
  v_search_predicate text;
begin
  if exists (
    select 1
      from pg_attribute
     where attrelid = 'ai.admin_ai_learning_utterances'::regclass
       and attname = 'normalized_text'
       and not attisdropped
  ) then
    raise exception 'generated normalized_text column still consumes corpus storage';
  end if;

  select pg_get_indexdef(indexrelid)
    into v_near_duplicate_index
    from pg_index
   where indexrelid = 'ai.ix_admin_ai_learning_utterances_near_duplicate'::regclass;
  if v_near_duplicate_index is null
     or v_near_duplicate_index !~* 'using gist'
     or v_near_duplicate_index !~* 'gist_trgm_ops' then
    raise exception 'near duplicate search is not backed by the expected GiST trigram index: %',
      v_near_duplicate_index;
  end if;

  select pg_get_indexdef(indexrelid), pg_get_expr(indpred, indrelid)
    into v_search_index, v_search_predicate
    from pg_index
   where indexrelid = 'ai.ix_admin_ai_learning_utterances_search'::regclass;
  if v_search_index is null
     or v_search_index !~* 'using gin'
     or v_search_predicate is null
     or position('published' in v_search_predicate) = 0 then
    raise exception 'full text search is not restricted to published utterances: index %, predicate %',
      v_search_index, v_search_predicate;
  end if;

  if not has_function_privilege(
       'authenticated',
       'public.admin_ai_learning_utterance_page(uuid,text,text,text,text,integer)',
       'execute'
     )
     or not has_function_privilege(
       'authenticated',
       'public.admin_ai_learning_near_duplicates(text,real,integer)',
       'execute'
     )
     or not has_function_privilege(
       'authenticated',
       'public.admin_ai_learning_utterances_retrieve(text,integer)',
       'execute'
     ) then
    raise exception 'authenticated lost an Admin AI learning RPC grant';
  end if;
  if not has_function_privilege(
       'service_role',
       'public.admin_ai_learning_generation_job_ingest(uuid,uuid,bigint,text,text,jsonb,boolean)',
       'execute'
     ) then
    raise exception 'service role lost the bounded learning ingestion RPC grant';
  end if;
  if has_function_privilege(
       'authenticated',
       'public.admin_ai_learning_generation_job_ingest(uuid,uuid,bigint,text,text,jsonb,boolean)',
       'execute'
     ) or has_function_privilege(
       'anon',
       'public.admin_ai_learning_generation_job_ingest(uuid,uuid,bigint,text,text,jsonb,boolean)',
       'execute'
     ) then
    raise exception 'untrusted role gained the learning ingestion RPC grant';
  end if;
  if has_function_privilege(
       'anon',
       'public.admin_ai_learning_utterance_page(uuid,text,text,text,text,integer)',
       'execute'
     )
     or has_function_privilege(
       'anon',
       'public.admin_ai_learning_near_duplicates(text,real,integer)',
       'execute'
     )
     or has_function_privilege(
       'anon',
       'public.admin_ai_learning_utterances_retrieve(text,integer)',
       'execute'
     ) then
    raise exception 'anonymous role gained an Admin AI learning RPC grant';
  end if;
end $$;

insert into auth.users (id, email) values
  ('98f60000-0000-4000-8000-000000000021', 'ai-index-owner@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('98f70000-0000-4000-8000-000000000021',
   '98f60000-0000-4000-8000-000000000021', 'active', 'Index Owner', 'ai-index-owner@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '98f70000-0000-4000-8000-000000000021', role.id, null
  from identity.roles role
 where role.code = 'owner';

insert into ai.admin_ai_learning_scenarios (
  id, scenario_key, source_tool, domain, intent, risk, required_permissions,
  question_ar, question_en, expected_steps, generator_version,
  canonical_hash, status, synthetic_fixture, created_by
) values (
  '98f80000-0000-4000-8000-000000000021',
  'index_capacity_order_lookup_v1', 'search_orders', 'orders', 'orders.search',
  'read_only', array['orders.read'],
  'ابحث عن الطلب التجريبي برقم الطلب',
  'Find the synthetic example order by its number',
  '[{"tool":"search_orders","arguments":{"query":"<order_number>","limit":10},"depends_on":[]}]'::jsonb,
  'admin-ai-learning-index-contract-v1',
  decode(md5('index_capacity_order_lookup_v1'), 'hex'),
  'candidate', true, '98f60000-0000-4000-8000-000000000021'
);
insert into ai.admin_ai_learning_utterances (
  id, scenario_id, candidate_key, dialect, label, utterance,
  generator_version, status, synthetic_fixture, created_by
) values (
  '98f90000-0000-4000-8000-000000000021',
  '98f80000-0000-4000-8000-000000000021',
  'index_capacity_order_lookup_en_1', 'en', 'positive',
  'Find the synthetic example order by its number',
  'admin-ai-learning-index-contract-v1', 'candidate', true,
  '98f60000-0000-4000-8000-000000000021'
);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f60000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_page_matches integer;
  v_duplicate_matches integer;
begin
  select count(*) into v_page_matches
    from public.admin_ai_learning_utterance_page(
      null, 'candidate', 'orders', 'en',
      'Find the synthetic example order by its number', 10
    );
  if v_page_matches <> 1 then
    raise exception 'candidate utterance trigram search returned % rows', v_page_matches;
  end if;

  select count(*) into v_duplicate_matches
    from public.admin_ai_learning_near_duplicates(
      'Find the synthetic example order by its number', 0.99, 10
    );
  if v_duplicate_matches <> 1 then
    raise exception 'near-duplicate lookup returned % exact rows', v_duplicate_matches;
  end if;
end $$;
reset role;

update ai.admin_ai_learning_scenarios
   set status = 'published', published_by = '98f60000-0000-4000-8000-000000000021',
       published_at = now()
 where id = '98f80000-0000-4000-8000-000000000021';
update ai.admin_ai_learning_utterances
   set status = 'published', published_by = '98f60000-0000-4000-8000-000000000021',
       published_at = now()
 where id = '98f90000-0000-4000-8000-000000000021';

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f60000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_results jsonb;
begin
  select coalesce(jsonb_agg(result), '[]'::jsonb) into v_results
    from public.admin_ai_learning_utterances_retrieve(
      'Find the synthetic example order by its number', 6
    ) result;
  if jsonb_array_length(v_results) <> 1
     or v_results->0 #>> '{payload,expected_steps,0,tool}' <> 'search_orders' then
    raise exception 'published utterance retrieval failed with the compact indexes: %', v_results;
  end if;
end $$;
reset role;

-- Simulate a size boundary just below the current database footprint. The
-- production constraint is restored by transaction rollback; this forces the
-- same post-insert branch without allocating large test data.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f60000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_generation_job_create(
  'capacity-fence-contract-v1', 'admin-ai-learning-index-contract-v1'
) as capacity_job_id \gset
select set_config('ai_test.capacity_job_id', :'capacity_job_id', true);
reset role;

set local role service_role;
with claim as (
  select public.admin_ai_learning_dispatch_claim(:'capacity_job_id'::uuid, false) as body
)
select body->>'lease_token' as capacity_lease_token,
       body->>'lease_generation' as capacity_lease_generation,
       body->>'dispatch_token' as capacity_dispatch_token,
       body->>'dispatch_generation' as capacity_dispatch_generation
  from claim \gset
select set_config('ai_test.capacity_lease_generation', :'capacity_lease_generation', true);
select set_config('ai_test.capacity_dispatch_generation', :'capacity_dispatch_generation', true);
reset role;

alter table ai.admin_ai_learning_dispatch_state
  drop constraint admin_ai_learning_dispatch_state_max_database_bytes_check;
update ai.admin_ai_learning_dispatch_state
   set max_database_bytes = pg_database_size(current_database()) - 1
 where singleton;

set local role service_role;
select public.admin_ai_learning_generation_job_ingest(
  :'capacity_job_id'::uuid,
  :'capacity_lease_token'::uuid,
  :'capacity_lease_generation'::bigint,
  null,
  'capacity:complete',
  '[{
    "candidate_key":"capacity_guard_order_en_1",
    "canonical_scenario_key":"capacity_guard_order_lookup_v1",
    "source_tool":"search_orders",
    "domain":"orders",
    "intent":"orders.search",
    "risk":"read_only",
    "required_permissions":["orders.read"],
    "dialect":"en",
    "label":"positive",
    "utterance":"Find the capacity guard synthetic order",
    "question_ar":"ابحث عن الطلب التجريبي لاختبار حد السعة",
    "question_en":"Find the capacity guard synthetic order",
    "expected_steps":[{"tool":"search_orders","arguments":{"query":"<order_number>","limit":10},"depends_on":[]}],
    "generator_version":"admin-ai-learning-index-contract-v1",
    "review_status":"candidate",
    "synthetic_fixture":true
  }]'::jsonb,
  true
) as capacity_result \gset
select set_config('ai_test.capacity_result', :'capacity_result', true);
select public.admin_ai_learning_dispatch_release(
  :'capacity_dispatch_token'::uuid,
  :'capacity_dispatch_generation'::bigint
) as stale_dispatch_release \gset
select set_config('ai_test.stale_dispatch_release', :'stale_dispatch_release', true);
reset role;

do $$
declare
  v_result jsonb := current_setting('ai_test.capacity_result')::jsonb;
  v_job ai.admin_ai_learning_generation_jobs%rowtype;
  v_dispatch ai.admin_ai_learning_dispatch_state%rowtype;
begin
  select * into v_job from ai.admin_ai_learning_generation_jobs
   where id = current_setting('ai_test.capacity_job_id', true)::uuid;
  if v_result->>'status' <> 'paused'
     or v_result->>'reason' <> 'database_size_limit'
     or (v_result->>'inserted')::integer <> 0 then
    raise exception 'capacity boundary did not return a safe pause: %', v_result;
  end if;
  if v_job.status <> 'paused' or v_job.generated_count <> 0
     or v_job.inserted_count <> 0 or v_job.cursor is not null
     or v_job.lease_token_hash is not null
     or v_job.last_error_code <> 'database_size_limit'
     or v_job.lease_generation <>
       current_setting('ai_test.capacity_lease_generation')::bigint + 1 then
    raise exception 'capacity boundary persisted a partial batch or active lease: %', row_to_json(v_job);
  end if;
  if exists (
    select 1 from ai.admin_ai_learning_scenarios
     where scenario_key = 'capacity_guard_order_lookup_v1'
  ) or exists (
    select 1 from ai.admin_ai_learning_utterances
     where candidate_key = 'capacity_guard_order_en_1'
  ) then
    raise exception 'capacity boundary committed scenario or utterance rows';
  end if;
  select * into v_dispatch from ai.admin_ai_learning_dispatch_state where singleton;
  if v_dispatch.enabled or v_dispatch.suspended_reason <> 'database_size_limit'
     or v_dispatch.dispatch_generation <>
       current_setting('ai_test.capacity_dispatch_generation')::bigint + 1
     or v_dispatch.dispatch_token_hash is not null
     or v_dispatch.dispatch_lease_expires_at is not null
     or coalesce(current_setting('ai_test.stale_dispatch_release', true)::boolean, true) then
    raise exception 'capacity boundary did not suspend the dispatcher: state %, stale release %',
      row_to_json(v_dispatch), current_setting('ai_test.stale_dispatch_release', true);
  end if;
end $$;
reset role;

rollback;
