-- Add token-level recall to the authenticated staff conversation history.
-- This remains staff-private historical context, never shared learning.
create or replace function public.admin_ai_conversation_recall(
  p_query text,
  p_limit integer default 4,
  p_exclude_conversation_id text default null
)
returns table (
  conversation_id text,
  title text,
  user_message text,
  assistant_message text,
  updated_at timestamptz,
  score real
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_query text := left(btrim(coalesce(p_query, '')), 160);
  v_tsquery tsquery;
  v_limit integer := greatest(1, least(coalesce(p_limit, 4), 6));
  v_staff_id uuid := auth.uid();
begin
  if v_staff_id is null or not identity.is_staff() then
    return;
  end if;
  if length(v_query) < 2 then
    return;
  end if;
  v_tsquery := pg_catalog.websearch_to_tsquery('simple', v_query);

  return query
  with owned_conversations as (
    select c.id, c.title, c.updated_at, c.messages
    from public.admin_ai_conversations c
    where c.staff_user_id = v_staff_id
      and (p_exclude_conversation_id is null or
        c.id <> p_exclude_conversation_id)
    order by c.updated_at desc
    limit 30
  ),
  messages as (
    select c.id, c.title, c.updated_at, entry.ordinality,
           entry.message ->> 'role' as role,
           entry.message ->> 'text' as content
    from owned_conversations c
    cross join lateral jsonb_array_elements(c.messages)
      with ordinality as entry(message, ordinality)
  ),
  matched as (
    select user_turn.id, user_turn.title, user_turn.updated_at,
           user_turn.ordinality, user_turn.content,
           greatest(
             extensions.similarity(user_turn.content, v_query),
             case when user_turn.content ilike '%' || v_query || '%'
               then 0.6::real else 0::real end,
             case when pg_catalog.to_tsvector(
               'simple', user_turn.content
             ) @@ v_tsquery then 0.35::real else 0::real end
           )::real as relevance
    from messages user_turn
    where user_turn.role = 'user'
      and user_turn.content is not null
  )
  select matched.id, matched.title,
         left(matched.content, 600),
         left(coalesce(answer.content, ''), 800),
         matched.updated_at, matched.relevance
  from matched
  left join messages answer
    on answer.id = matched.id
   and answer.ordinality = matched.ordinality + 1
   and answer.role = 'assistant'
  where matched.relevance >= 0.12
  order by matched.relevance desc, matched.updated_at desc,
           matched.ordinality desc
  limit v_limit;
end;
$fn$;

revoke all on function public.admin_ai_conversation_recall(text, integer, text)
  from public, anon;
grant execute on function public.admin_ai_conversation_recall(text, integer, text)
  to authenticated;

comment on function public.admin_ai_conversation_recall(text, integer, text) is
  'Returns bounded token- and trigram-relevant excerpts only from the current staff member''s saved Admin conversations; never adds them to shared operational learning.';
