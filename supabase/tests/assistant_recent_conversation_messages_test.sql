-- Rollback-only test for owner and conversation scoping.
begin;

insert into auth.users (id, email) values
  ('97e40000-0000-4000-8000-000000000001', 'assistant-transcript-a@test.local'),
  ('97e40000-0000-4000-8000-000000000002', 'assistant-transcript-b@test.local');
insert into identity.profiles (id, full_name, email) values
  ('97e40000-0000-4000-8000-000000000001', 'Transcript A', 'assistant-transcript-a@test.local'),
  ('97e40000-0000-4000-8000-000000000002', 'Transcript B', 'assistant-transcript-b@test.local')
on conflict (id) do nothing;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97e40000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v_first uuid;
  v_second uuid;
  v_count integer;
begin
  select logged.conversation_id into v_first
    from public.assistant_log_message(
      p_role => 'user', p_text => 'first conversation question') as logged;
  perform public.assistant_log_message(
    p_role => 'assistant', p_text => 'first conversation answer',
    p_conversation_id => v_first);
  select logged.conversation_id into v_second
    from public.assistant_log_message(
      p_role => 'user', p_text => 'second conversation question') as logged;
  perform public.assistant_log_message(
    p_role => 'assistant', p_text => 'second conversation answer',
    p_conversation_id => v_second);

  select count(*) into v_count
    from public.assistant_recent_conversation_messages(v_first, 8);
  if v_count <> 2 then
    raise exception 'FAIL: selected conversation returned % messages, expected 2', v_count;
  end if;
  if exists (
    select 1 from public.assistant_recent_conversation_messages(v_first, 8)
     where text like 'second conversation%'
  ) then
    raise exception 'FAIL: a separate conversation leaked into the selected history';
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"97e40000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  select count(*) into v_count
    from public.assistant_recent_conversation_messages(v_first, 8);
  if v_count <> 0 then
    raise exception 'FAIL: another customer read % transcript messages', v_count;
  end if;
end;
$$;

rollback;
