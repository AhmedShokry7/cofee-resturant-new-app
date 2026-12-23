-- Rollback-only scoped delivery-zone directory test. Requires the assistant
-- migration plus an existing assigned delivery zone in the target database.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_delivery.sql
create temporary table delivery_fixture on commit drop as
select dz.id zone_id, dzb.branch_id, dz.name_ar, dz.name_en
from core.delivery_zones dz
join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
join core.branches b on b.id = dzb.branch_id and b.is_active
where length(btrim(dz.name_en)) >= 2
   and dz.id = :'assistant_zone_id'
order by dz.name_en, dz.id limit 1;
grant select on delivery_fixture to authenticated;
do $$ begin
  if not exists (select 1 from delivery_fixture) then
    raise exception 'an assigned delivery zone and active branch are required';
  end if;
end $$;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000096', 'assistant-zone@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000096', '97f20000-0000-4000-8000-000000000096', 'active', 'Zone Reader', 'assistant-zone@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_zone_test', 'اختبار مناطق التوصيل', 'Assistant Zone Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000096', r.id, f.branch_id
from identity.roles r cross join delivery_fixture f
where r.code = 'assistant_zone_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
on p.code = 'settings.write'
where r.code = 'assistant_zone_test' on conflict do nothing;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000096","role":"authenticated","aud":"authenticated"}', true);
do $$
declare f record; v_result jsonb; v_row jsonb;
begin
  select * into f from delivery_fixture;
  v_result := public.admin_assistant_delivery_zone_directory(f.name_en, f.branch_id, 30);
  select z into v_row from jsonb_array_elements(v_result->'zones') z
   where z->>'id' = f.zone_id::text;
  if v_row is null then raise exception 'exact zone was omitted: %', v_result; end if;
  if not (v_row->'branch_ids' ? f.branch_id::text) then
    raise exception 'zone result did not include its managed branch';
  end if;
  if v_row ? 'polygon' or v_row ? 'center_latitude' or v_row ? 'center_longitude' then
    raise exception 'zone result leaked geometry coordinates: %', v_row;
  end if;
  if (v_result->>'truncated')::boolean then
    raise exception 'single-branch result was unexpectedly truncated';
  end if;
end $$;
rollback;
