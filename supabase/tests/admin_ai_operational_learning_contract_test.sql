-- Rollback-only contract for reviewed operational learning retrieval.
-- Run only against the isolated loopback PostgreSQL test database.
\set ON_ERROR_STOP on
begin;

\ir ../migrations/20261222100000_admin_ai_operational_learning.sql

insert into auth.users (id, email) values
  ('98f20000-0000-4000-8000-000000000011', 'ai-learning-author@test.local'),
  ('98f20000-0000-4000-8000-000000000012', 'ai-learning-reviewer@test.local'),
  ('98f20000-0000-4000-8000-000000000013', 'ai-learning-reader@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('98f30000-0000-4000-8000-000000000011', '98f20000-0000-4000-8000-000000000011', 'active', 'Learning Author', 'ai-learning-author@test.local'),
  ('98f30000-0000-4000-8000-000000000012', '98f20000-0000-4000-8000-000000000012', 'active', 'Learning Reviewer', 'ai-learning-reviewer@test.local'),
  ('98f30000-0000-4000-8000-000000000013', '98f20000-0000-4000-8000-000000000013', 'active', 'Learning Reader', 'ai-learning-reader@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select staff.id, role.id, null
  from identity.staff_members staff
  join identity.roles role on role.code = 'owner'
 where staff.user_id in (
   '98f20000-0000-4000-8000-000000000011',
   '98f20000-0000-4000-8000-000000000012'
 );

do $$ begin
  if to_regclass('ai.ix_admin_operational_learning_published_search') is null then
    raise exception 'published learning search index is missing';
  end if;
end $$;

set local role authenticated;
do $$
declare
  v_author_claims text := '{"sub":"98f20000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}';
  v_reviewer_claims text := '{"sub":"98f20000-0000-4000-8000-000000000012","role":"authenticated","aud":"authenticated"}';
  v_reader_claims text := '{"sub":"98f20000-0000-4000-8000-000000000013","role":"authenticated","aud":"authenticated"}';
  v_result jsonb;
  v_id uuid;
  v_retrieved jsonb;
  v_denied boolean;
begin
  if has_function_privilege('anon', 'public.admin_ai_operational_learning_retrieve(text,integer)', 'execute') then
    raise exception 'anon can execute operational learning retrieval';
  end if;
  if not has_function_privilege('authenticated', 'public.admin_ai_operational_learning_retrieve(text,integer)', 'execute') then
    raise exception 'authenticated role cannot execute operational learning retrieval';
  end if;
  perform set_config('request.jwt.claims', v_author_claims, true);
  v_result := public.admin_ai_knowledge_version_save_draft(
    'learning_order_search_positive', 'example',
    '{
      "learning_schema_version": 1,
      "intent": "orders.search",
      "dialect": "ar_egyptian",
      "label": "positive",
      "question_ar": "ابحث عن طلب تجريبي بالرقم",
      "question_en": "Find an example order by its number",
      "expected_steps": [{"tool":"search_orders","arguments":{"query":"<order_number>","limit":10}}],
      "required_permissions": ["orders.read"],
      "preconditions": ["Use the order number provided by staff."],
      "common_misunderstandings": ["Search does not change order state."],
      "tags": ["orders", "lookup"]
    }'::jsonb
  );
  v_id := (v_result->>'id')::uuid;
  v_result := public.admin_ai_knowledge_version_transition(
    v_id, 'submit', (v_result->>'updated_at')::timestamptz, null
  );

  perform set_config('request.jwt.claims', v_reviewer_claims, true);
  v_result := public.admin_ai_knowledge_version_transition(
    v_id, 'approve', (v_result->>'updated_at')::timestamptz, null
  );
  perform set_config('request.jwt.claims', v_author_claims, true);
  v_result := public.admin_ai_knowledge_version_transition(
    v_id, 'publish', (v_result->>'updated_at')::timestamptz, null
  );

  -- A complete but unpublished draft must not enter retrieval results.
  perform public.admin_ai_knowledge_version_save_draft(
    'learning_order_search_draft', 'example',
    '{
      "learning_schema_version": 1,
      "intent": "orders.search",
      "dialect": "en",
      "label": "positive",
      "question_ar": "ابحث عن طلب تجريبي بالرقم",
      "question_en": "Find an example order by its number",
      "expected_steps": [{"tool":"search_orders","arguments":{"query":"<order_number>"}}],
      "required_permissions": ["orders.read"],
      "preconditions": [],
      "common_misunderstandings": []
    }'::jsonb
  );
  v_denied := false;
  begin
    perform public.admin_ai_knowledge_version_save_draft(
      'learning_invalid_schema', 'example',
      '{"learning_schema_version":1,"intent":"orders.search","question_ar":"x","question_en":"x"}'::jsonb
    );
  exception when sqlstate '22023' then v_denied := true;
  end;
  if not v_denied then raise exception 'malformed operational example passed database validation'; end if;

  v_denied := false;
  begin
    perform public.admin_ai_knowledge_version_save_draft(
      'learning_invalid_step', 'example',
      '{
        "learning_schema_version":1,
        "intent":"orders.search",
        "dialect":"en",
        "label":"positive",
        "question_ar":"ابحث عن الطلب التجريبي",
        "question_en":"Find the example order",
        "expected_steps":[{"tool":"search_orders","arguments":"not-an-object"}],
        "required_permissions":[],
        "preconditions":[],
        "common_misunderstandings":[]
      }'::jsonb
    );
  exception when sqlstate '22023' then v_denied := true;
  end;
  if not v_denied then raise exception 'non-object expected tool arguments passed validation'; end if;

  -- Published examples are usable by active staff without settings.write.
  perform set_config('request.jwt.claims', v_reader_claims, true);
  select coalesce(jsonb_agg(result), '[]'::jsonb) into v_retrieved
    from public.admin_ai_operational_learning_retrieve('example order number', 6) result;
  if jsonb_array_length(v_retrieved) <> 1
     or v_retrieved->0->>'knowledge_key' <> 'learning_order_search_positive'
     or v_retrieved->0 #>> '{payload,expected_steps,0,tool}' <> 'search_orders' then
    raise exception 'retrieval included a draft, omitted the published example, or changed its tool sequence: %', v_retrieved;
  end if;

  v_denied := false;
  begin
    perform public.admin_ai_operational_learning_stats();
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'staff without settings.write read learning management metrics'; end if;
end;
$$;

rollback;
