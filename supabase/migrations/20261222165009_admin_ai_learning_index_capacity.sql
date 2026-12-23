-- Reduce candidate storage while keeping exact deduplication, near-duplicate
-- lookup, review search, and published-only retrieval indexed.
-- normalized_text is a deterministic derivative already computed by the hash
-- trigger; storing it twice costs space, so indexes now use the expression.

drop index if exists ai.ix_admin_ai_learning_utterances_near_duplicate;
drop index if exists ai.ix_admin_ai_learning_utterances_search;
alter table ai.admin_ai_learning_utterances drop column if exists normalized_text;

create index ix_admin_ai_learning_utterances_near_duplicate
  on ai.admin_ai_learning_utterances using gist (
    ai.admin_ai_learning_normalize_text(utterance)
    extensions.gist_trgm_ops(siglen=8)
  );

create index ix_admin_ai_learning_utterances_search
  on ai.admin_ai_learning_utterances using gin (
    to_tsvector('simple'::regconfig,
      ai.admin_ai_learning_normalize_text(utterance))
  ) where status = 'published';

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
    and (v_query = '' or
      ai.admin_ai_learning_normalize_text(u.utterance)
        OPERATOR(extensions.%) v_query)
  order by u.id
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
    'similarity', extensions.similarity(
      ai.admin_ai_learning_normalize_text(u.utterance), v_query
    )
  )
  from ai.admin_ai_learning_utterances u
  join ai.admin_ai_learning_scenarios s on s.id = u.scenario_id
  where ai.admin_ai_learning_normalize_text(u.utterance)
      OPERATOR(extensions.%) v_query
    and extensions.similarity(
      ai.admin_ai_learning_normalize_text(u.utterance), v_query
    ) >= p_threshold
  order by ai.admin_ai_learning_normalize_text(u.utterance)
      OPERATOR(extensions.<->) v_query, u.id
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
      to_tsvector('simple'::regconfig,
        ai.admin_ai_learning_normalize_text(u.utterance)), v_tsquery
    )
  )
  from ai.admin_ai_learning_utterances u
  join ai.admin_ai_learning_scenarios s on s.id = u.scenario_id
  where u.status = 'published'
    and s.status = 'published'
    and to_tsvector('simple'::regconfig,
      ai.admin_ai_learning_normalize_text(u.utterance)) @@ v_tsquery
  order by ts_rank_cd(
    to_tsvector('simple'::regconfig,
      ai.admin_ai_learning_normalize_text(u.utterance)), v_tsquery
  ) desc, u.id
  limit greatest(1, least(coalesce(p_limit, 6), 20));
end;
$fn$;
