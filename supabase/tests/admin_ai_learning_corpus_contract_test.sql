-- Rollback-only contract for normalized Admin AI learning corpus ingestion,
-- review, retrieval, and worker fencing. Run only on isolated loopback PG.
\set ON_ERROR_STOP on
begin;

-- The canonical replay installs the complete migration chain before tests.
-- Exercise that deployed contract, including the later dispatch and ingest
-- fences, without recreating triggers or replacing newer RPCs with older ones.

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
end $$;

insert into auth.users (id, email) values
  ('98f20000-0000-4000-8000-000000000021', 'ai-corpus-author@test.local'),
  ('98f20000-0000-4000-8000-000000000022', 'ai-corpus-reviewer@test.local'),
  ('98f20000-0000-4000-8000-000000000023', 'ai-corpus-reader@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('98f30000-0000-4000-8000-000000000021', '98f20000-0000-4000-8000-000000000021', 'active', 'Corpus Author', 'ai-corpus-author@test.local'),
  ('98f30000-0000-4000-8000-000000000022', '98f20000-0000-4000-8000-000000000022', 'active', 'Corpus Reviewer', 'ai-corpus-reviewer@test.local'),
  ('98f30000-0000-4000-8000-000000000023', '98f20000-0000-4000-8000-000000000023', 'active', 'Corpus Reader', 'ai-corpus-reader@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select staff.id, role.id, null
  from identity.staff_members staff
  join identity.roles role on role.code = 'owner'
 where staff.user_id in (
   '98f20000-0000-4000-8000-000000000021',
   '98f20000-0000-4000-8000-000000000022'
 );

do $$ begin
  if has_function_privilege('anon', 'public.admin_ai_learning_corpus_review_batch(text,uuid[],text,text)', 'execute') then
    raise exception 'anon can execute learning corpus review';
  end if;
  if has_function_privilege('service_role', 'public.admin_ai_learning_corpus_review_batch(text,uuid[],text,text)', 'execute') then
    raise exception 'service_role can bypass human review';
  end if;
  if has_function_privilege('service_role', 'public.admin_ai_learning_corpus_review_examples(uuid[],text,text)', 'execute') then
    raise exception 'service_role can bypass bundled human review';
  end if;
  if not has_function_privilege('authenticated', 'public.admin_ai_learning_corpus_review_batch(text,uuid[],text,text)', 'execute') then
    raise exception 'authenticated cannot execute staff review';
  end if;
  if has_table_privilege('authenticated', 'ai.admin_ai_learning_utterances', 'select')
     or has_table_privilege('service_role', 'ai.admin_ai_learning_utterances', 'select') then
    raise exception 'learning corpus table has a direct read grant';
  end if;
end $$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_generation_job_create(
  'contract-v1', 'admin-ai-learning-seeds-v1'
) as corpus_job_id \gset

reset role;
set local role service_role;
with claim as (
  select public.admin_ai_learning_generation_job_claim(:'corpus_job_id'::uuid) as body
)
select body->>'lease_token' as corpus_lease_token,
       body->>'lease_generation' as corpus_lease_generation
  from claim \gset

select set_config('ai_test.corpus_job', :'corpus_job_id', true);
select set_config('ai_test.corpus_token', :'corpus_lease_token', true);
select set_config('ai_test.corpus_generation', :'corpus_lease_generation', true);

do $$
declare v_denied boolean := false; v_oversized jsonb;
begin
  begin
    perform public.admin_ai_learning_generation_job_ingest(
      current_setting('ai_test.corpus_job')::uuid,
      current_setting('ai_test.corpus_token')::uuid,
      current_setting('ai_test.corpus_generation')::bigint,
      null, null, '[]'::jsonb, false
    );
  exception when sqlstate '22023' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'unfinished batch accepted an unchanged null cursor';
  end if;
  select jsonb_agg('{}'::jsonb) into v_oversized from generate_series(1, 251);
  v_denied := false;
  begin
    perform public.admin_ai_learning_generation_job_ingest(
      current_setting('ai_test.corpus_job')::uuid,
      current_setting('ai_test.corpus_token')::uuid,
      current_setting('ai_test.corpus_generation')::bigint,
      null, 'contract:oversized', v_oversized, false
    );
  exception when sqlstate '22023' then v_denied := true;
  end;
  if not v_denied then raise exception 'learning ingestion accepted more than 250 rows'; end if;
end $$;

select public.admin_ai_learning_generation_job_ingest(
  :'corpus_job_id'::uuid,
  :'corpus_lease_token'::uuid,
  :'corpus_lease_generation'::bigint,
  null,
  'contract:1',
  '[
    {
      "candidate_key":"contract_orders_lookup_en_1",
      "canonical_scenario_key":"contract_orders_lookup_v1",
      "source_tool":"search_orders",
      "domain":"orders",
      "intent":"orders.search",
      "risk":"read_only",
      "required_permissions":["orders.read"],
      "dialect":"en",
      "label":"positive",
      "utterance":"Find the synthetic example order by its number",
      "question_ar":"ابحث عن الطلب التجريبي برقم الطلب",
      "question_en":"Find the synthetic example order by its number",
      "expected_steps":[{"tool":"search_orders","arguments":{"query":"<order_number>","limit":10},"depends_on":[]}],
      "generator_version":"admin-ai-learning-seeds-v1",
      "review_status":"candidate",
      "synthetic_fixture":true
    }
  ]'::jsonb,
  true
);

do $$ declare v_denied boolean := false;
begin
  begin
    perform public.admin_ai_learning_generation_job_ingest(
      current_setting('ai_test.corpus_job')::uuid,
      current_setting('ai_test.corpus_token')::uuid,
      current_setting('ai_test.corpus_generation')::bigint,
      null, 'contract:1', '[]'::jsonb, true
    );
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then raise exception 'consumed corpus cursor was replayed'; end if;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select result as corpus_candidate
  from public.admin_ai_learning_utterance_page(null, 'candidate', 'orders', 'en', null, 10) result
 limit 1 \gset
select (:'corpus_candidate'::jsonb->>'id') as corpus_utterance_id,
       (:'corpus_candidate'::jsonb->>'scenario_id') as corpus_scenario_id \gset
select set_config('ai_test.corpus_scenario', :'corpus_scenario_id', true);
select set_config('ai_test.corpus_utterance', :'corpus_utterance_id', true);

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

select public.admin_ai_learning_corpus_review_examples(
  array[:'corpus_utterance_id'::uuid], 'submit', null);

do $$ declare v_denied boolean := false;
begin
  begin
    perform public.admin_ai_learning_corpus_review_examples(
      array[current_setting('ai_test.corpus_utterance')::uuid], 'approve', null
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'submitter was allowed to approve a scenario'; end if;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000022","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_corpus_review_examples(
  array[:'corpus_utterance_id'::uuid], 'approve', null);
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_corpus_review_examples(
  array[:'corpus_utterance_id'::uuid], 'publish', null);

reset role;
insert into ai.admin_ai_learning_utterances(
  id, scenario_id, candidate_key, dialect, label, utterance,
  generator_version, status, synthetic_fixture, created_by
)
select '98f40000-0000-4000-8000-000000000021',
       :'corpus_scenario_id'::uuid,
       'contract_orders_lookup_en_2', 'en', 'positive',
       'Show the later synthetic example order by number',
       'admin-ai-learning-seeds-v1', 'candidate', true,
       '98f20000-0000-4000-8000-000000000021';

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_corpus_review_examples(
  array['98f40000-0000-4000-8000-000000000021'::uuid], 'submit', null);

do $$
declare v_stats jsonb; v_results jsonb; v_review_events integer;
  v_example_events integer; v_late_events integer;
begin
  v_stats := public.admin_ai_learning_corpus_stats();
  select coalesce(jsonb_agg(result), '[]'::jsonb) into v_results
    from public.admin_ai_learning_utterances_retrieve(
      'Find the synthetic example order by its number', 6
    ) result;
  if (v_stats->>'unique_utterances')::bigint <> 2
     or (v_stats->>'published')::bigint <> 1
     or (v_stats->>'pending_review')::bigint <> 1 then
    raise exception 'unexpected reviewed corpus metrics: %', v_stats;
  end if;
  if jsonb_array_length(v_results) <> 1
     or v_results->0 #>> '{payload,expected_steps,0,tool}' <> 'search_orders' then
    raise exception 'published corpus example missing or changed in retrieval: %', v_results;
  end if;
  select count(*) into v_review_events
    from public.admin_ai_learning_review_history(
      'scenario', current_setting('ai_test.corpus_scenario')::uuid, null, null, 10
    );
  if v_review_events <> 3 then
    raise exception 'scenario review audit trail expected three rows, found %', v_review_events;
  end if;
  select count(*) into v_example_events
    from public.admin_ai_learning_review_history(
      'utterance', current_setting('ai_test.corpus_utterance')::uuid, null, null, 10
    );
  if v_example_events <> 6 then
    raise exception 'example audit trail did not include scenario events: %', v_example_events;
  end if;
  select count(*) into v_late_events
    from public.admin_ai_learning_review_history(
      'utterance', '98f40000-0000-4000-8000-000000000021', null, null, 10
    );
  if v_late_events <> 4 then
    raise exception 'new candidate under a published scenario could not be submitted atomically: %', v_late_events;
  end if;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000023","role":"authenticated","aud":"authenticated"}', true);
do $$ declare v_denied boolean := false;
begin
  begin
    perform public.admin_ai_learning_corpus_stats();
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'staff without settings.write accessed corpus statistics'; end if;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_generation_job_create(
  'retry-contract-v1', 'admin-ai-learning-seeds-v1'
) as retry_job_id \gset
reset role;

set local role service_role;
with claim as (
  select public.admin_ai_learning_generation_job_claim(:'retry_job_id'::uuid) as body
)
select body->>'lease_token' as retry_first_token,
       body->>'lease_generation' as retry_first_generation
  from claim \gset
select public.admin_ai_learning_generation_job_fail(
  :'retry_job_id'::uuid,
  :'retry_first_token'::uuid,
  :'retry_first_generation'::bigint,
  'synthetic_transient_error'
);
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_generation_job_control(:'retry_job_id'::uuid, 'retry');
reset role;

set local role service_role;
with claim as (
  select public.admin_ai_learning_generation_job_claim(:'retry_job_id'::uuid) as body
)
select body->>'lease_token' as retry_second_token,
       body->>'lease_generation' as retry_second_generation
  from claim \gset
select set_config('ai_test.retry_job', :'retry_job_id', true);
select set_config('ai_test.retry_token', :'retry_second_token', true);
select set_config('ai_test.retry_generation', :'retry_second_generation', true);
reset role;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"98f20000-0000-4000-8000-000000000021","role":"authenticated","aud":"authenticated"}', true);
select public.admin_ai_learning_generation_job_control(:'retry_job_id'::uuid, 'cancel');
reset role;

set local role service_role;
do $$ declare v_denied boolean := false;
begin
  begin
    perform public.admin_ai_learning_generation_job_heartbeat(
      current_setting('ai_test.retry_job')::uuid,
      current_setting('ai_test.retry_token')::uuid,
      current_setting('ai_test.retry_generation')::bigint
    );
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then raise exception 'cancelled learning worker retained a valid lease'; end if;
end $$;
reset role;

rollback;
