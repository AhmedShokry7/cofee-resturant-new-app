-- Preserve bounded task metadata in staff-owned conversation messages so the
-- following task-capture RPC can read it. Task traces remain client-reported;
-- they are not evidence that a business operation executed.
create or replace function public.admin_ai_conversation_save(
  p_id text, p_title text, p_messages jsonb
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_messages jsonb;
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
    jsonb_build_object('role', message->>'role', 'text', message->>'text')
    || case
      when message->>'role' = 'assistant'
       and jsonb_typeof(message->'task') = 'object'
       and message #>> '{task,state}' in (
         'completed', 'partially_completed', 'blocked', 'pending_confirmation'
       )
      then jsonb_build_object('task', jsonb_build_object(
        'state', message #>> '{task,state}',
        'iterations', case
          when coalesce(message #>> '{task,iterations}', '') ~ '^[0-3]$'
          then (message #>> '{task,iterations}')::integer
          else 0
        end,
        'executions', (
          select coalesce(jsonb_agg(
            jsonb_build_object('tool', step.value->>'tool', 'ok',
              (step.value->>'ok')::boolean)
            order by step.ordinal
          ), '[]'::jsonb)
          from jsonb_array_elements(case
            when jsonb_typeof(message #> '{task,executions}') = 'array'
            then message #> '{task,executions}'
            else '[]'::jsonb
          end) with ordinality as step(value, ordinal)
          where step.ordinal <= 8
            and jsonb_typeof(step.value) = 'object'
            and jsonb_typeof(step.value->'tool') = 'string'
            and length(step.value->>'tool') between 1 and 80
            and jsonb_typeof(step.value->'ok') = 'boolean'
        ),
        'planningSources', (
          select coalesce(jsonb_agg(to_jsonb(source.value)
            order by source.ordinal), '[]'::jsonb)
          from jsonb_array_elements_text(case
            when jsonb_typeof(message #> '{task,planningSources}') = 'array'
            then message #> '{task,planningSources}'
            else '[]'::jsonb
          end) with ordinality as source(value, ordinal)
          where source.ordinal <= 3
            and source.value in (
              'native_tool_call', 'structured_model', 'deterministic_recovery'
            )
        ),
        'retryAfterSeconds', case
          when coalesce(message #>> '{task,retryAfterSeconds}', '') ~ '^[0-9]{1,4}$'
          then greatest(1, least(3600,
            (message #>> '{task,retryAfterSeconds}')::integer))
          else null
        end,
        'recoveryReason', case
          when message #>> '{task,recoveryReason}' in (
            'provider_rate_limited', 'provider_timeout',
            'provider_network_error', 'invalid_provider_response',
            'invalid_provider_tool_call', 'invalid_structured_plan',
            'structured_plan_empty', 'model_omitted_tool_call',
            'deterministic_recovery_unclassified'
          ) then message #>> '{task,recoveryReason}'
          else null
        end
      ))
      else '{}'::jsonb
    end
    order by ordinal
  ), '[]'::jsonb)
    into v_messages
    from jsonb_array_elements(p_messages) with ordinality as entry(message, ordinal)
   where message->>'role' in ('user', 'assistant')
     and jsonb_typeof(message->'text') = 'string'
     and length(message->>'text') <= 4000;

  insert into public.admin_ai_conversations
    (staff_user_id, id, title, messages, updated_at)
  values (v_uid, p_id, p_title, v_messages, now())
  on conflict (staff_user_id, id) do update
    set title = excluded.title, messages = excluded.messages, updated_at = now();
  return jsonb_build_object('saved', true);
end;
$$;

revoke all on function public.admin_ai_conversation_save(text, text, jsonb)
  from public, anon;
grant execute on function public.admin_ai_conversation_save(text, text, jsonb)
  to authenticated;
