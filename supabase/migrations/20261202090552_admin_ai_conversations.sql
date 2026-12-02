-- Staff-owned conversation history for the admin AI workspace.
-- This is separate from ai.assistant_conversations, which belongs to customers.
create table if not exists public.admin_ai_conversations (
  id text not null,
  staff_user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default 'New conversation',
  messages jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (staff_user_id, id),
  constraint admin_ai_conversations_message_array check (jsonb_typeof(messages) = 'array'),
  constraint admin_ai_conversations_message_limit check (jsonb_array_length(messages) <= 100)
);

create index if not exists ix_admin_ai_conversations_owner_updated
  on public.admin_ai_conversations (staff_user_id, updated_at desc);

alter table public.admin_ai_conversations enable row level security;
revoke all on public.admin_ai_conversations from public, anon, authenticated;

create or replace function public.admin_ai_conversations_list()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', id, 'title', title, 'messages', messages, 'updated_at', updated_at
    ) order by updated_at desc)
    from (
      select id, title, messages, updated_at
      from public.admin_ai_conversations
      where staff_user_id = v_uid
      order by updated_at desc
      limit 30
    ) recent
  ), '[]'::jsonb);
end;
$$;

create or replace function public.admin_ai_conversation_save(
  p_id text, p_title text, p_messages jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_uid uuid := auth.uid(); v_messages jsonb;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_id is null or length(p_id) < 1 or length(p_id) > 80
     or p_title is null or length(p_title) > 200
     or p_messages is null or jsonb_typeof(p_messages) <> 'array'
     or jsonb_array_length(p_messages) > 100
     or pg_column_size(p_messages) > 65536 then
    raise exception 'invalid conversation payload' using errcode = '22023';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'role', message->>'role', 'text', message->>'text'
    ) order by ordinal), '[]'::jsonb)
    into v_messages
    from jsonb_array_elements(p_messages) with ordinality as entry(message, ordinal)
   where message->>'role' in ('user', 'assistant')
     and jsonb_typeof(message->'text') = 'string'
     and length(message->>'text') <= 4000;

  insert into public.admin_ai_conversations (staff_user_id, id, title, messages, updated_at)
  values (v_uid, p_id, p_title, v_messages, now())
  on conflict (staff_user_id, id) do update
    set title = excluded.title, messages = excluded.messages, updated_at = now();
  return jsonb_build_object('saved', true);
end;
$$;

revoke all on function public.admin_ai_conversations_list() from public, anon;
revoke all on function public.admin_ai_conversation_save(text, text, jsonb) from public, anon;
grant execute on function public.admin_ai_conversations_list() to authenticated;
grant execute on function public.admin_ai_conversation_save(text, text, jsonb) to authenticated;

comment on table public.admin_ai_conversations is
  'Private admin AI conversation history, isolated by authenticated staff user.';
