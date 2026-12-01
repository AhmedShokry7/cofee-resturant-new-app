-- Rollback-only scope scenario. Requires the additive managed-branch migration
-- and at least two branches in an isolated development database.
\set ON_ERROR_STOP on
begin;
create temporary table branch_fixture on commit drop as
select id, row_number() over (order by code, id) as position
from core.branches
order by code, id
limit 2;
grant select on branch_fixture to authenticated;
do $$ begin
  if (select count(*) from branch_fixture) <> 2 then
    raise exception 'two branches required for managed-branch scope test';
  end if;
end $$;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000098', 'assistant-managed-branch@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000098',
        '97f20000-0000-4000-8000-000000000098',
        'active', 'Managed Branch Reader', 'assistant-managed-branch@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_managed_branch_test', 'اختبار فرع محدد', 'Managed Branch Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000098', r.id, f.id
from identity.roles r cross join branch_fixture f
where r.code = 'assistant_managed_branch_test' and f.position = 1;
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
on p.code = 'settings.write'
where r.code = 'assistant_managed_branch_test' on conflict do nothing;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000099', 'assistant-branch-no-permission@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000099',
        '97f20000-0000-4000-8000-000000000099',
        'active', 'Branch No Permission', 'assistant-branch-no-permission@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_branch_no_permission_test', 'اختبار بدون صلاحية',
        'Branch No Permission Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000099', r.id, f.id
from identity.roles r cross join branch_fixture f
where r.code = 'assistant_branch_no_permission_test' and f.position = 1;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000098","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_result jsonb; v_managed uuid; v_other uuid; v_branch jsonb;
begin
  select id into v_managed from branch_fixture where position = 1;
  select id into v_other from branch_fixture where position = 2;
  v_result := public.admin_assistant_managed_branches();
  if (v_result->'metrics'->>'total')::integer <> 1
     or jsonb_array_length(v_result->'branches') <> 1
     or v_result->'branches'->0->>'id' <> v_managed::text
     or (v_result->>'truncated')::boolean then
    raise exception 'branch directory or aggregate escaped assigned scope: %', v_result;
  end if;
  if v_result::text like '%' || v_other::text || '%' then
    raise exception 'unmanaged branch ID leaked';
  end if;
  v_branch := v_result->'branches'->0;
  if v_branch ?| array['address', 'phone', 'latitude', 'longitude',
                       'staff_count', 'orders_30d', 'last_order_at'] then
    raise exception 'branch directory leaked private fields: %', v_branch;
  end if;
end $$;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000099","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_denied boolean := false;
begin
  begin
    perform public.admin_assistant_managed_branches();
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'staff without settings.write accessed branch directory';
  end if;
end $$;
rollback;
