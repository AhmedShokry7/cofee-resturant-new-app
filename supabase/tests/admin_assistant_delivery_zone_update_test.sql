-- Rollback-only scenario for delivery-zone metadata preview, stale-state
-- rejection, geometry preservation, verified execution, and replay receipt.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_delivery.sql
create temporary table delivery_update_fixture on commit drop as
select dz.id zone_id, dzb.branch_id, dz.name_ar, dz.name_en, dz.description,
  dz.min_order_amount, dz.estimated_minutes, dz.radius_km, dz.polygon, dz.priority
from core.delivery_zones dz
join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
join core.branches b on b.id = dzb.branch_id and b.is_active
where (dz.polygon is not null or dz.radius_km is not null)
   and dz.id = :'assistant_zone_id'
order by dz.name_en, dz.id limit 1;
grant select on delivery_update_fixture to authenticated;
do $$ begin
  if not exists (select 1 from delivery_update_fixture) then
    raise exception 'an assigned delivery zone and active branch are required';
  end if;
end $$;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000095', 'assistant-zone-update@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000095', '97f20000-0000-4000-8000-000000000095', 'active', 'Zone Editor', 'assistant-zone-update@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_zone_update_test', 'اختبار تعديل المنطقة', 'Assistant Zone Update Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000095', r.id, f.branch_id
from identity.roles r cross join delivery_update_fixture f
where r.code = 'assistant_zone_update_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
on p.code = 'settings.write'
where r.code = 'assistant_zone_update_test' on conflict do nothing;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000095","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000095"}', true);
do $$
declare
  f record; v_preview jsonb; v_result jsonb; v_saved jsonb;
  v_stale jsonb; v_stale_rejected boolean := false; v_target uuid;
begin
  select * into f from delivery_update_fixture;
  v_stale := public.admin_assistant_prepare_delivery_zone_update(
    f.zone_id, f.branch_id, jsonb_build_object('min_order_amount', 23));
  update core.delivery_zones set description = coalesce(description, '') || ' concurrent edit'
   where id = f.zone_id;
  begin
    perform public.admin_assistant_execute_delivery_zone_update((v_stale->>'preview_id')::uuid);
  exception when sqlstate '40001' then v_stale_rejected := true;
  end;
  if not v_stale_rejected then raise exception 'stale delivery-zone preview was accepted'; end if;
  update core.delivery_zones set description = f.description where id = f.zone_id;

  v_preview := public.admin_assistant_prepare_delivery_zone_update(
    f.zone_id, f.branch_id,
    jsonb_build_object('min_order_amount', 25, 'estimated_minutes', null));
  if v_preview->'before'->>'min_order_amount' is distinct from f.min_order_amount::text
     or v_preview->'after'->>'min_order_amount' <> '25' then
    raise exception 'preview before/after values are incorrect: %', v_preview;
  end if;
  v_result := public.admin_assistant_execute_delivery_zone_update((v_preview->>'preview_id')::uuid);
  v_target := (v_result->>'zone_id')::uuid;
  if v_result->>'ok' <> 'true' or v_result->>'verified' <> 'true'
     or v_result->>'branch_id' <> f.branch_id::text
     or v_result->>'scope' <> 'this branch only'
     or v_result->'saved'->'min_order_amount' is distinct from '25'::jsonb
     or v_result->'saved'->'estimated_minutes' is distinct from 'null'::jsonb then
    raise exception 'delivery-zone update receipt did not verify: %', v_result;
  end if;
  if not exists (select 1 from core.delivery_zone_branches
      where zone_id = v_target and branch_id = f.branch_id) then
    raise exception 'updated zone is not assigned to the selected branch';
  end if;
  select to_jsonb(dz) into v_saved from core.delivery_zones dz where dz.id = v_target;
  if v_saved->'polygon' is distinct from coalesce(to_jsonb(f.polygon), 'null'::jsonb)
     or v_saved->'radius_km' is distinct from coalesce(to_jsonb(f.radius_km), 'null'::jsonb)
     or (v_saved->>'priority')::integer <> f.priority then
    raise exception 'delivery-zone update changed geometry or priority';
  end if;
  if public.admin_assistant_execute_delivery_zone_update((v_preview->>'preview_id')::uuid)
      is distinct from v_result then
    raise exception 'delivery-zone replay did not return the original receipt';
  end if;
end $$;
rollback;
