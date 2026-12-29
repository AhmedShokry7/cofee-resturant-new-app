-- Combine bounded trigram similarity with token-level full-text retrieval for
-- consented customer memories. This is hybrid lexical retrieval, not vector
-- semantics; the same owner, consent, expiry and secret-redaction gates apply.
create or replace function public.assistant_recall_memory(
  p_query text default '',
  p_limit integer default 12,
  p_customer uuid default null
)
returns table (
  id uuid,
  kind text,
  memory_key text,
  value text,
  confidence real,
  source text,
  last_seen timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_query text := left(btrim(coalesce(p_query, '')), 160);
  v_tsquery tsquery;
begin
  p_customer := coalesce(p_customer, auth.uid());
  if not public.assistant_may_touch(p_customer) then
    return;
  end if;
  if not coalesce(
    (select c.memory_enabled from ai.assistant_memory_consent c
      where c.customer_id = p_customer), false
  ) then
    return;
  end if;
  if v_query <> '' then
    v_tsquery := pg_catalog.websearch_to_tsquery('simple', v_query);
  end if;

  return query
    with candidates as (
      select m.*,
        greatest(
          extensions.similarity(m.memory_key, v_query),
          extensions.similarity(coalesce(m.value, ''), v_query),
          case when v_tsquery is not null and
            pg_catalog.to_tsvector(
              'simple', m.memory_key || ' ' || coalesce(m.value, '')
            ) @@ v_tsquery
            then 0.35::real else 0::real end
        )::real as relevance
      from ai.customer_memory m
      where m.customer_id = p_customer
        and m.status = 'active'
        and m.expires_at > now()
    )
    select c.id, c.kind, c.memory_key,
           case when c.is_secret then null else c.value end,
           c.confidence, c.source, c.last_seen
    from candidates c
    where v_query = '' or c.relevance > 0.15
    order by
      case when v_query = '' then 1 else c.relevance end desc,
      case c.kind when 'fact' then 4 when 'preference' then 3
                  when 'opinion' then 2 else 1 end desc,
      c.last_seen desc
    limit greatest(1, least(coalesce(p_limit, 12), 40));
end;
$fn$;

comment on function public.assistant_recall_memory(text, integer, uuid) is
  'Returns only consented, owner-scoped active memories that have not expired, ranked with trigram and full-text matching; secret values stay redacted.';

notify pgrst, 'reload schema';
