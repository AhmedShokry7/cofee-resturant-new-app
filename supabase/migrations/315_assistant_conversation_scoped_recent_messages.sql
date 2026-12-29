-- Read transcript turns from the active Customer conversation only. The
-- older assistant_recent_messages RPC intentionally returns the latest chat
-- for account-wide recall; Agent requests need an explicit conversation scope.
create or replace function public.assistant_recent_conversation_messages(
  p_conversation_id uuid,
  p_limit integer default 8
)
returns table (
  id uuid,
  conversation_id uuid,
  role text,
  text text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_customer uuid := auth.uid();
begin
  if v_customer is null or p_conversation_id is null then
    return;
  end if;

  if not exists (
    select 1
      from ai.assistant_conversations conversation
     where conversation.id = p_conversation_id
       and conversation.customer_id = v_customer
  ) then
    return;
  end if;

  return query
    select message.id, message.conversation_id, message.role,
           message.text, message.created_at
      from ai.assistant_messages message
     where message.conversation_id = p_conversation_id
       and message.customer_id = v_customer
     order by message.created_at desc
     limit greatest(1, least(coalesce(p_limit, 8), 40));
end;
$fn$;

revoke all on function public.assistant_recent_conversation_messages(uuid, integer)
  from public, anon;
grant execute on function public.assistant_recent_conversation_messages(uuid, integer)
  to authenticated;
