-- Rollback-only verification for audience-segment permission and projection.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_branch.sql

insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000098', 'assistant-segments@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000098', '97f20000-0000-4000-8000-000000000098', 'active', 'Audience Reader', 'assistant-segments@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_audience_segments_test', 'اختبار شرائح العملاء', 'Assistant Audience Segments Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000098', r.id, :'assistant_branch_id'::uuid
from identity.roles r where r.code = 'assistant_audience_segments_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
  on p.code = 'marketing.audience.read'
where r.code = 'assistant_audience_segments_test' on conflict do nothing;

insert into marketing.campaign_segments (name, description, definition, created_by)
values (
  'Assistant loyalty segment test',
  'Customers with a loyalty balance',
  '{"version":"1","logic":"and","conditions":[{"field":"loyalty_points","operator":"gte","value":20}]}',
  '97f20000-0000-4000-8000-000000000098'
);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000098","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000098"}', true);

do $$
declare v_result jsonb; v_row jsonb;
begin
  v_result := public.admin_assistant_audience_segment_directory('loyalty', 10);
  if v_result->>'total' <> '1' or v_result->>'truncated' <> 'false'
     or jsonb_array_length(v_result->'segments') <> 1 then
    raise exception 'segment directory search returned unexpected rows: %', v_result;
  end if;
  v_row := v_result->'segments'->0;
  if v_row->>'name' <> 'Assistant loyalty segment test'
     or v_row->>'condition_count' <> '1'
     or v_row ? 'definition' then
    raise exception 'segment directory exposed the wrong projection: %', v_row;
  end if;
end;
$$;

rollback;
