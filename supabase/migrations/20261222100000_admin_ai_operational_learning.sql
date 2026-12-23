-- Operational learning examples extend the existing versioned Admin knowledge
-- workflow. Draft/review data stays out of runtime retrieval.

create or replace function ai.is_valid_admin_operational_learning_example(
  p_kind text,
  p_payload jsonb
)
returns boolean
language sql
immutable
set search_path = ''
as $fn$
  select case
    when coalesce(p_payload->>'learning_schema_version', '') <> '1' then true
    else coalesce(p_kind = 'example'
      and nullif(btrim(p_payload->>'intent'), '') is not null
      and length(p_payload->>'intent') <= 120
      and nullif(btrim(p_payload->>'question_ar'), '') is not null
      and length(p_payload->>'question_ar') <= 500
      and nullif(btrim(p_payload->>'question_en'), '') is not null
      and length(p_payload->>'question_en') <= 500
      and p_payload->>'dialect' in (
        'en', 'ar_msa', 'ar_egyptian', 'ar_saudi', 'ar_gulf', 'mixed'
      )
      and p_payload->>'label' in ('positive', 'negative', 'clarify')
      and jsonb_typeof(p_payload->'expected_steps') = 'array'
      and jsonb_array_length(p_payload->'expected_steps') <= 6
      and not exists (
        select 1
          from jsonb_array_elements(p_payload->'expected_steps') as step(value)
         where jsonb_typeof(step.value) <> 'object'
            or jsonb_typeof(step.value->'tool') <> 'string'
            or nullif(btrim(step.value->>'tool'), '') is null
            or length(step.value->>'tool') > 100
            or jsonb_typeof(step.value->'arguments') <> 'object'
            or (
              step.value ? 'depends_on'
              and (
                jsonb_typeof(step.value->'depends_on') <> 'array'
                or jsonb_array_length(step.value->'depends_on') > 6
                or exists (
                  select 1
                    from jsonb_array_elements(step.value->'depends_on') as dependency(value)
                   where jsonb_typeof(dependency.value) <> 'string'
                      or nullif(btrim(dependency.value #>> '{}'), '') is null
                      or length(dependency.value #>> '{}') > 100
                )
              )
            )
      )
      and jsonb_typeof(p_payload->'required_permissions') = 'array'
      and jsonb_array_length(p_payload->'required_permissions') <= 12
      and jsonb_typeof(p_payload->'preconditions') = 'array'
      and jsonb_array_length(p_payload->'preconditions') <= 12
      and jsonb_typeof(p_payload->'common_misunderstandings') = 'array'
      and jsonb_array_length(p_payload->'common_misunderstandings') <= 12
      and (
        (p_payload->>'label' = 'positive'
          and jsonb_array_length(p_payload->'expected_steps') between 1 and 6)
        or (p_payload->>'label' <> 'positive'
          and jsonb_array_length(p_payload->'expected_steps') <= 6)
      ), false)
  end;
$fn$;

create or replace function ai.validate_admin_operational_learning_example()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if not ai.is_valid_admin_operational_learning_example(new.kind, new.payload) then
    raise exception 'invalid operational learning example' using errcode = '22023';
  end if;
  return new;
end;
$fn$;

drop trigger if exists trg_validate_admin_operational_learning_example
  on ai.admin_knowledge_versions;
create trigger trg_validate_admin_operational_learning_example
before insert or update of kind, payload on ai.admin_knowledge_versions
for each row execute function ai.validate_admin_operational_learning_example();

create index if not exists ix_admin_operational_learning_published_search
  on ai.admin_knowledge_versions using gin (
    to_tsvector('simple'::regconfig,
      coalesce(payload->>'intent', '') || ' ' ||
      coalesce(payload->>'question_ar', '') || ' ' ||
      coalesce(payload->>'question_en', '') || ' ' ||
      coalesce(payload->>'dialect', '') || ' ' ||
      coalesce(payload->'tags', '[]'::jsonb)::text || ' ' ||
      coalesce(payload->'common_misunderstandings', '[]'::jsonb)::text
    )
  )
  where status = 'published'
    and kind = 'example'
    and payload->>'learning_schema_version' = '1';

create or replace function public.admin_ai_operational_learning_retrieve(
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
  v_query text := left(btrim(coalesce(p_query, '')), 500);
  v_tsquery tsquery;
begin
  -- Published examples contain reviewed, non-business training content. Any
  -- active staff member may use them; draft/approval controls remain gated by
  -- settings.write in the existing version workflow and stats RPC.
  if not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if v_query = '' then return; end if;
  v_tsquery := plainto_tsquery('simple', v_query);
  if numnode(v_tsquery) = 0 then return; end if;

  -- The normalized corpus stores one utterance per row. It is queried first
  -- through its indexed search path; the older reviewed-version examples
  -- remain available below during the compatibility period.
  return query
  select learned
    from public.admin_ai_learning_utterances_retrieve(
      v_query, greatest(1, least(coalesce(p_limit, 6), 4))
    ) as learned;

  return query
  select jsonb_build_object(
    'knowledge_key', ranked.knowledge_key,
    'version', ranked.version,
    'payload', ranked.payload,
    'lexical_score', ranked.lexical_score
  )
  from (
    select v.knowledge_key,
      v.version,
      v.payload,
      ts_rank_cd(
        to_tsvector('simple'::regconfig,
          coalesce(v.payload->>'intent', '') || ' ' ||
          coalesce(v.payload->>'question_ar', '') || ' ' ||
          coalesce(v.payload->>'question_en', '') || ' ' ||
          coalesce(v.payload->>'dialect', '') || ' ' ||
          coalesce(v.payload->'tags', '[]'::jsonb)::text || ' ' ||
          coalesce(v.payload->'common_misunderstandings', '[]'::jsonb)::text
        ),
        v_tsquery
      ) as lexical_score
    from ai.admin_knowledge_versions v
    where v.status = 'published'
      and v.kind = 'example'
      and ai.is_valid_admin_operational_learning_example(v.kind, v.payload)
      and to_tsvector('simple'::regconfig,
        coalesce(v.payload->>'intent', '') || ' ' ||
        coalesce(v.payload->>'question_ar', '') || ' ' ||
        coalesce(v.payload->>'question_en', '') || ' ' ||
        coalesce(v.payload->>'dialect', '') || ' ' ||
        coalesce(v.payload->'tags', '[]'::jsonb)::text || ' ' ||
        coalesce(v.payload->'common_misunderstandings', '[]'::jsonb)::text
      ) @@ v_tsquery
  ) ranked
  order by ranked.lexical_score desc, ranked.knowledge_key, ranked.version desc
  limit greatest(1, least(coalesce(p_limit, 6), 8));
end;
$fn$;

create or replace function public.admin_ai_operational_learning_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'draft', count(*) filter (where v.status = 'draft'),
    'pending_review', count(*) filter (where v.status = 'pending_review'),
    'approved', count(*) filter (where v.status = 'approved'),
    'published', count(*) filter (where v.status = 'published'),
    'archived', count(*) filter (where v.status = 'archived'),
    'intents', count(distinct v.payload->>'intent'),
    'dialects', count(distinct v.payload->>'dialect'),
    'latest_updated_at', max(v.updated_at)
  ) into v_result
  from ai.admin_knowledge_versions v
  where v.kind = 'example'
    and ai.is_valid_admin_operational_learning_example(v.kind, v.payload);
  return coalesce(v_result, '{}'::jsonb);
end;
$fn$;

revoke all on function public.admin_ai_operational_learning_retrieve(text, integer)
  from public, anon;
revoke all on function public.admin_ai_operational_learning_stats()
  from public, anon;
revoke all on function ai.is_valid_admin_operational_learning_example(text, jsonb)
  from public, anon, authenticated, service_role;
revoke all on function ai.validate_admin_operational_learning_example()
  from public, anon, authenticated, service_role;
grant execute on function public.admin_ai_operational_learning_retrieve(text, integer)
  to authenticated;
grant execute on function public.admin_ai_operational_learning_stats()
  to authenticated;

comment on function public.admin_ai_operational_learning_retrieve(text, integer) is
  'Bounded lexical retrieval of published, schema-valid operational examples for the authenticated Admin AI agent. Examples never grant capabilities.';

notify pgrst, 'reload schema';
