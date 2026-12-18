-- Durable IDs for bounded conversation task traces. These traces originate
-- from client-saved history and are never evidence that a business write ran.
create table if not exists public.admin_ai_conversation_task_runs (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_user_id uuid not null,
  conversation_id text not null,
  message_ordinal integer not null check (message_ordinal between 1 and 100),
  message_hash text not null check (message_hash ~ '^[a-f0-9]{64}$'),
  state text not null check (state in (
    'completed', 'partially_completed', 'blocked', 'pending_confirmation'
  )),
  iterations integer not null check (iterations between 0 and 3),
  executions jsonb not null default '[]'::jsonb,
  provenance text not null default 'client_conversation_trace'
    check (provenance = 'client_conversation_trace'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (staff_user_id, conversation_id)
    references public.admin_ai_conversations(staff_user_id, id) on delete cascade,
  unique (staff_user_id, conversation_id, message_ordinal),
  check (jsonb_typeof(executions) = 'array' and jsonb_array_length(executions) <= 8)
);

create index if not exists ix_admin_ai_conversation_task_runs_owner
  on public.admin_ai_conversation_task_runs
  (staff_user_id, conversation_id, message_ordinal);
alter table public.admin_ai_conversation_task_runs enable row level security;
revoke all on public.admin_ai_conversation_task_runs from public, anon, authenticated;

create or replace function public.admin_ai_conversation_task_capture(
  p_conversation_id text, p_message_ordinal integer
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_messages jsonb;
  v_message jsonb;
  v_task jsonb;
  v_hash text;
  v_id uuid;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or p_message_ordinal is null or p_message_ordinal not between 1 and 100 then
    raise exception 'invalid task reference' using errcode = '22023';
  end if;
  select messages into v_messages
    from public.admin_ai_conversations
   where staff_user_id = v_uid and id = p_conversation_id;
  if v_messages is null then
    raise exception 'conversation not found' using errcode = '42501';
  end if;
  v_message := v_messages->(p_message_ordinal - 1);
  v_task := v_message->'task';
  if v_message->>'role' is distinct from 'assistant'
     or jsonb_typeof(v_task) is distinct from 'object'
     or coalesce(v_task->>'state', '') not in (
       'completed', 'partially_completed', 'blocked', 'pending_confirmation'
     ) then
    raise exception 'task trace not found' using errcode = '22023';
  end if;
  v_hash := encode(extensions.digest(convert_to(v_message::text, 'UTF8'), 'sha256'), 'hex');
  insert into public.admin_ai_conversation_task_runs (
    staff_user_id, conversation_id, message_ordinal, message_hash, state, iterations,
    executions
  ) values (
    v_uid, p_conversation_id, p_message_ordinal, v_hash, v_task->>'state',
    case when coalesce(v_task->>'iterations', '') ~ '^[0-3]$'
      then (v_task->>'iterations')::integer else 0 end,
    coalesce(v_task->'executions', '[]'::jsonb)
  )
  on conflict (staff_user_id, conversation_id, message_ordinal)
  do update set id = case
      when public.admin_ai_conversation_task_runs.message_hash = excluded.message_hash
      then public.admin_ai_conversation_task_runs.id
      else extensions.gen_random_uuid() end,
    message_hash = excluded.message_hash, state = excluded.state,
    iterations = excluded.iterations, executions = excluded.executions,
    updated_at = now()
  returning id into v_id;
  return jsonb_build_object('id', v_id, 'provenance', 'client_conversation_trace');
end;
$$;

create or replace function public.admin_ai_conversation_tasks_list(
  p_conversation_id text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80 then
    raise exception 'invalid conversation reference' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', task.id, 'message_ordinal', task.message_ordinal, 'state', task.state,
      'iterations', task.iterations, 'executions', task.executions,
      'provenance', task.provenance, 'updated_at', task.updated_at
    ) order by task.message_ordinal)
    from public.admin_ai_conversation_task_runs task
    join public.admin_ai_conversations conversation
      on conversation.staff_user_id = task.staff_user_id
     and conversation.id = task.conversation_id
    where task.staff_user_id = v_uid
      and task.conversation_id = p_conversation_id
      and encode(extensions.digest(
        convert_to((conversation.messages->(task.message_ordinal - 1))::text, 'UTF8'),
        'sha256'
      ), 'hex') = task.message_hash
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_ai_conversation_task_capture(text, integer)
  from public, anon;
revoke all on function public.admin_ai_conversation_tasks_list(text)
  from public, anon;
grant execute on function public.admin_ai_conversation_task_capture(text, integer)
  to authenticated;
grant execute on function public.admin_ai_conversation_tasks_list(text)
  to authenticated;
