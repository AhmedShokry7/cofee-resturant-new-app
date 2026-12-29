begin;
insert into auth.users(id, email) values
  ('20000000-0000-4000-8000-000000000001', 'admin-recall-a@test.local'),
  ('20000000-0000-4000-8000-000000000002', 'admin-recall-b@test.local');
insert into public.admin_ai_conversations(staff_user_id, id, title, messages)
values
  ('20000000-0000-4000-8000-000000000001', 'conversation-a', 'A history',
   '[{"role":"user","text":"show weekly sales for my branch"},{"role":"assistant","text":"I will compare verified weekly sales."}]'::jsonb),
  ('20000000-0000-4000-8000-000000000001', 'conversation-semantic-en', 'English tokens',
   '[{"role":"user","text":"Compare monthly product returns across all branches"},{"role":"assistant","text":"I found the saved comparison request."}]'::jsonb),
  ('20000000-0000-4000-8000-000000000001', 'conversation-semantic-ar', 'Arabic tokens',
   '[{"role":"user","text":"أقارن مبيعات المنتجات الشهرية بين الفروع"},{"role":"assistant","text":"وجدت طلب المقارنة المحفوظ."}]'::jsonb),
  ('20000000-0000-4000-8000-000000000001', 'conversation-current', 'Current',
   '[{"role":"user","text":"show weekly sales for my branch"}]'::jsonb),
  ('20000000-0000-4000-8000-000000000002', 'conversation-b', 'B private history',
   '[{"role":"user","text":"show weekly sales for my branch"},{"role":"assistant","text":"private staff B response"}]'::jsonb);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"20000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

do $test$
declare
  result record;
  result_count integer;
begin
  select * into result
  from public.admin_ai_conversation_recall(
    'weekly sales', 4, 'conversation-current'
  );
  if result.conversation_id <> 'conversation-a' or
     result.user_message <> 'show weekly sales for my branch' or
     result.assistant_message <> 'I will compare verified weekly sales.' then
    raise exception 'staff recall did not return the owned turn pair';
  end if;

  select count(*) into result_count
  from public.admin_ai_conversation_recall(
    'weekly sales', 4, 'conversation-current'
  );
  if result_count <> 1 then
    raise exception 'staff recall crossed owner boundary';
  end if;

  select * into result
  from public.admin_ai_conversation_recall(
    'branches monthly returns', 4, 'conversation-current'
  );
  if result.conversation_id <> 'conversation-semantic-en' or
     result.score < 0.34 then
    raise exception 'English token-order recall did not match: id %, score %, message %',
      result.conversation_id, result.score, result.user_message;
  end if;

  select * into result
  from public.admin_ai_conversation_recall(
    'الفروع المنتجات الشهرية', 4, 'conversation-current'
  );
  if result.conversation_id <> 'conversation-semantic-ar' or
     result.score < 0.34 then
    raise exception 'Arabic token-order recall did not match';
  end if;

  if has_table_privilege('authenticated', 'public.admin_ai_conversations', 'SELECT') then
    raise exception 'authenticated role can bypass the owner-scoped recall RPC';
  end if;

  if exists (
    select 1 from public.admin_ai_conversation_recall('x', 4)
  ) then
    raise exception 'short query was not bounded out';
  end if;
end
$test$;
rollback;
