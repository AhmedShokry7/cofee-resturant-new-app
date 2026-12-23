-- Rollback-only integration test for server-bound assistant campaign drafts.
-- Run only against an isolated development database after the campaign engine
-- and 20261130190000_admin_assistant_campaign_drafts.sql are applied.
\set ON_ERROR_STOP on

begin;
\ir fixtures/admin_assistant_branch.sql

insert into auth.users (id, email)
values
  ('97f20000-0000-4000-8000-000000000091', 'assistant-campaign-author@test.local'),
  ('97f20000-0000-4000-8000-000000000092', 'assistant-campaign-denied@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('97f30000-0000-4000-8000-000000000091', '97f20000-0000-4000-8000-000000000091', 'active', 'Campaign Author', 'assistant-campaign-author@test.local'),
  ('97f30000-0000-4000-8000-000000000092', '97f20000-0000-4000-8000-000000000092', 'active', 'Campaign Denied', 'assistant-campaign-denied@test.local');

insert into identity.roles (code, name_ar, name_en, is_system)
values
  ('assistant_campaign_draft_test', 'اختبار مسودة الحملة', 'Assistant Campaign Draft Test', false),
  ('assistant_campaign_denied_test', 'اختبار منع الحملة', 'Assistant Campaign Denied Test', false);

insert into identity.staff_roles (staff_id, role_id, branch_id)
select s.id, r.id, :'assistant_branch_id'::uuid
  from identity.staff_members s
  join identity.roles r on r.code = case s.user_id
    when '97f20000-0000-4000-8000-000000000091'::uuid then 'assistant_campaign_draft_test'
    else 'assistant_campaign_denied_test'
  end
 where s.user_id in (
   '97f20000-0000-4000-8000-000000000091',
   '97f20000-0000-4000-8000-000000000092'
 );

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  join identity.permissions p on p.code = 'marketing.create'
 where r.code = 'assistant_campaign_draft_test'
on conflict do nothing;
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  join identity.permissions p on p.code = 'marketing.audience.read'
 where r.code = 'assistant_campaign_draft_test'
on conflict do nothing;

insert into marketing.campaign_segments (name, description, definition, created_by)
values (
  'Assistant campaign target test',
  'A test audience segment for the assistant draft flow',
  '{"version":"1","logic":"and","conditions":[{"field":"order_count","operator":"gte","value":2}]}',
  '97f20000-0000-4000-8000-000000000091'
);

create temporary table assistant_campaign_preview_test_token (
  preview_id uuid primary key
) on commit drop;
grant select, insert on assistant_campaign_preview_test_token to authenticated;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000091","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000090"}',
  true
);

do $$
declare
  v_payload jsonb := jsonb_build_object(
    'name', 'Assistant draft test 20261130',
    'channel', 'push',
    'purpose', 'offers',
    'title_ar', 'عرض تجريبي',
    'title_en', 'Test offer',
    'body_ar', 'نص عربي تجريبي',
    'body_en', 'English test body'
  );
  v_targeted_payload jsonb := jsonb_build_object(
    'name', 'Assistant targeted draft test 20261130',
    'channel', 'push',
    'purpose', 'loyalty_marketing',
    'title_ar', 'شكراً لولائكم',
    'title_en', 'Thank you for your loyalty',
    'body_ar', 'نقدّر زيارتكم المتكررة',
    'body_en', 'We appreciate your visits'
  );
  v_preview jsonb;
  v_result jsonb;
  v_replay jsonb;
  v_campaign_id uuid;
  v_preview_id uuid;
  v_targeted_preview jsonb;
  v_targeted_result jsonb;
  v_targeted_id uuid;
  v_segment_id uuid;
  v_count integer;
  v_rejected boolean;
begin
  -- marketing.create permits drafting, not unrestricted campaign reads.
  -- Inspect storage as the test harness only, with every RPC still executed
  -- as the original branch-scoped staff member and no additional grants.
  reset role;
  select count(*) into v_count from marketing.campaigns
   where name = 'Assistant draft test 20261130';
  set local role authenticated;
  if v_count <> 0 then raise exception 'FAIL: test campaign unexpectedly exists before preview'; end if;

  v_preview := public.admin_assistant_prepare_campaign_draft(v_payload);
  v_preview_id := (v_preview->>'preview_id')::uuid;
  insert into assistant_campaign_preview_test_token values (v_preview_id);
  reset role;
  select count(*) into v_count from marketing.campaigns
   where name = 'Assistant draft test 20261130';
  set local role authenticated;
  if v_count <> 0 then raise exception 'FAIL: preview created a campaign before confirmation'; end if;

  -- A different auth session cannot consume the preview.
  perform set_config(
    'request.jwt.claims',
    '{"sub":"97f20000-0000-4000-8000-000000000091","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000091"}',
    true
  );
  v_rejected := false;
  begin
    perform public.admin_assistant_execute_campaign_draft(v_preview_id);
  exception when sqlstate '42501' then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'FAIL: campaign preview crossed auth sessions'; end if;
  perform set_config(
    'request.jwt.claims',
    '{"sub":"97f20000-0000-4000-8000-000000000091","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000090"}',
    true
  );

  v_result := public.admin_assistant_execute_campaign_draft(v_preview_id);
  v_campaign_id := (v_result->>'campaign_id')::uuid;
  if v_result->>'ok' <> 'true' or v_result->>'verified' <> 'true'
     or v_result->>'status' <> 'draft'
     or v_result->>'version_status' <> 'draft'
     or v_result->>'name' <> 'Assistant draft test 20261130'
     or v_result->>'body_en' <> 'English test body'
     or v_result->>'segment_id' is not null
     or v_result->>'scheduled_for' is not null then
    raise exception 'FAIL: verified draft receipt is incomplete: %', v_result;
  end if;
  reset role;
  if not exists (
    select 1 from marketing.campaigns c
    join marketing.campaign_versions v on v.id = c.current_version_id
     where c.id = v_campaign_id
       and c.created_by = auth.uid()
       and c.status = 'draft'
       and c.segment_id is null
       and c.scheduled_for is null
       and v.version_status = 'draft'
       and v.title_ar = 'عرض تجريبي'
       and v.title_en = 'Test offer'
       and v.body_ar = 'نص عربي تجريبي'
       and v.body_en = 'English test body'
  ) then raise exception 'FAIL: campaign and initial version did not persist as an untargeted draft'; end if;
  set local role authenticated;

  v_replay := public.admin_assistant_execute_campaign_draft(v_preview_id);
  if v_replay->>'campaign_id' <> v_campaign_id::text then
    raise exception 'FAIL: replay returned a different campaign: %', v_replay;
  end if;
  reset role;
  select count(*) into v_count from marketing.campaigns
   where name = 'Assistant draft test 20261130';
  set local role authenticated;
  if v_count <> 1 then raise exception 'FAIL: replay duplicated campaign rows: %', v_count; end if;

  select (segment->>'id')::uuid into strict v_segment_id
    from jsonb_array_elements(public.admin_assistant_audience_segment_directory(
      'Assistant campaign target test', 10)->'segments') segment
   where segment->>'name' = 'Assistant campaign target test';
  v_targeted_preview := public.admin_assistant_prepare_targeted_campaign_draft(
    v_targeted_payload, v_segment_id);
  reset role;
  select count(*) into v_count from marketing.campaigns
   where name = 'Assistant targeted draft test 20261130';
  set local role authenticated;
  if v_count <> 0 then raise exception 'FAIL: targeted preview created a campaign before confirmation'; end if;
  v_targeted_result := public.admin_assistant_execute_targeted_campaign_draft(
    (v_targeted_preview->>'preview_id')::uuid);
  v_targeted_id := (v_targeted_result->>'campaign_id')::uuid;
  if v_targeted_result->>'ok' <> 'true'
     or v_targeted_result->>'verified' <> 'true'
     or (v_targeted_result->>'segment_id')::uuid <> v_segment_id
     or v_targeted_result->>'segment_name' <> 'Assistant campaign target test'
     or v_targeted_result->>'status' <> 'draft'
     or v_targeted_result->>'scheduled_for' is not null then
    raise exception 'FAIL: targeted draft receipt did not verify: %', v_targeted_result;
  end if;
  reset role;
  if not exists (select 1 from marketing.campaigns c
    join marketing.campaign_versions v on v.id = c.current_version_id
    where c.id = v_targeted_id and c.segment_id = v_segment_id
      and c.status = 'draft' and c.scheduled_for is null
      and v.version_status = 'draft') then
    raise exception 'FAIL: targeted campaign did not persist as a scheduled-free draft';
  end if;
  set local role authenticated;
  v_replay := public.admin_assistant_execute_targeted_campaign_draft(
    (v_targeted_preview->>'preview_id')::uuid);
  if v_replay->>'campaign_id' <> v_targeted_id::text then
    raise exception 'FAIL: targeted draft replay returned a different campaign';
  end if;

  -- Unknown input fields are rejected before a preview is stored.
  v_rejected := false;
  begin
    perform public.admin_assistant_prepare_campaign_draft(v_payload || '{"segment_id":"97f00000-0000-4000-8000-000000000001"}'::jsonb);
  exception when sqlstate '22023' then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'FAIL: campaign segment was accepted outside the reviewed scope'; end if;
end;
$$;

-- A second authenticated staff identity without marketing.create is denied.
select set_config(
  'request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000092","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000092"}',
  true
);
do $$
declare v_rejected boolean := false;
begin
  begin
    perform public.admin_assistant_prepare_campaign_draft('{"name":"Denied"}'::jsonb);
  exception when sqlstate '42501' then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'FAIL: staff without marketing.create prepared a campaign'; end if;
end;
$$;

rollback;
