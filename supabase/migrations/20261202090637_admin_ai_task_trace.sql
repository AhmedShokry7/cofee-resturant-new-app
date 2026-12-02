-- Retain a bounded task trace with each staff-owned conversation message.
-- Approval tokens, record payloads, tool results, and execution receipts are
-- deliberately excluded from this text-history RPC.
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

  select coalesce(jsonb_agg(
    jsonb_build_object('role', message->>'role', 'text', message->>'text') ||
    case when message->>'role' = 'assistant'
      and jsonb_typeof(message->'task') = 'object'
      and message->'task'->>'state' in
        ('completed', 'partially_completed', 'blocked', 'pending_confirmation')
    then jsonb_build_object('task', jsonb_build_object(
      'state', message->'task'->>'state',
      'iterations', case
        when jsonb_typeof(message->'task'->'iterations') = 'number'
        then message->'task'->'iterations' else '0'::jsonb end,
      'executions', coalesce((
        select jsonb_agg(jsonb_build_object('tool', step->>'tool', 'ok', step->'ok') order by n)
        from jsonb_array_elements(case
          when jsonb_typeof(message->'task'->'executions') = 'array'
          then message->'task'->'executions' else '[]'::jsonb end)
          with ordinality as steps(step, n)
        where n <= 8 and step->>'tool' ~ '^[a-z][a-z0-9_]{1,63}$'
          and jsonb_typeof(step->'ok') = 'boolean'
      ), '[]'::jsonb)
    )) else '{}'::jsonb end
    order by ordinal), '[]'::jsonb)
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
