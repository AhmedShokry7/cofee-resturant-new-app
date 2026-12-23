-- Inventory Realtime exposes only a branch counter under inventory.read RLS.
-- Run against an isolated database. All fixtures roll back.
begin;

do $contract$
declare
  v_expected_triggers integer;
begin
  if not exists (
    select 1 from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'inventory'
      and c.relname = 'inventory_feed_revisions'
      and c.relrowsecurity
  ) then
    raise exception 'FAIL inventory revision table is missing RLS';
  end if;

  if has_table_privilege('anon', 'inventory.inventory_feed_revisions', 'select') then
    raise exception 'FAIL anonymous can read inventory revisions';
  end if;
  if not has_table_privilege('authenticated', 'inventory.inventory_feed_revisions', 'select') then
    raise exception 'FAIL authenticated cannot subscribe to inventory revisions';
  end if;
  if has_table_privilege('authenticated', 'inventory.raw_material_stock', 'select')
     or has_table_privilege('authenticated', 'inventory.raw_material_movements', 'select') then
    raise exception 'FAIL authenticated can read protected inventory source rows directly';
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'inventory'
      and tablename = 'inventory_feed_revisions'
  ) then
    raise exception 'FAIL inventory revisions are absent from Realtime publication';
  end if;

  v_expected_triggers := 3 + case
    when to_regclass('inventory.raw_material_categories') is null then 0
    else 1
  end;
  if (select count(*) from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'inventory'
        and c.relname in (
          'raw_materials', 'raw_material_categories',
          'raw_material_stock', 'raw_material_movements'
        )
        and not t.tgisinternal
        and t.tgname like 'trg_%_feed_revision') <> v_expected_triggers then
    raise exception 'FAIL not every inventory source invalidates a branch';
  end if;
end;
$contract$;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values
  ('a1800000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'INVENTORY-SCOPE-A', 'فرع أ', 'Inventory A', 'A', true),
  ('a1800000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'INVENTORY-SCOPE-B', 'فرع ب', 'Inventory B', 'B', true);

insert into auth.users (id, email, phone, phone_confirmed_at)
values
  ('a1800000-0000-4000-8000-000000000011', 'inventory-scope@test.local', null, null),
  ('a1800000-0000-4000-8000-000000000012', 'inventory-unscoped@test.local', null, null);

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('a1800000-0000-4000-8000-000000000021',
   'a1800000-0000-4000-8000-000000000011', 'active', 'Inventory manager', 'inventory-scope@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1800000-0000-4000-8000-000000000021', r.id,
       'a1800000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'manager';

insert into inventory.raw_materials (id, name_ar, category)
values ('a1800000-0000-4000-8000-000000000031', 'بن اختبار', '');
insert into inventory.raw_material_stock (branch_id, material_id, quantity_on_hand)
values (
  'a1800000-0000-4000-8000-000000000001',
  'a1800000-0000-4000-8000-000000000031', 4
);
update inventory.raw_material_stock
   set quantity_on_hand = 5
 where branch_id = 'a1800000-0000-4000-8000-000000000001'
   and material_id = 'a1800000-0000-4000-8000-000000000031';

do $revision$
begin
  if (select revision from inventory.inventory_feed_revisions
      where branch_id = 'a1800000-0000-4000-8000-000000000001') <> 3 then
    raise exception 'FAIL global material and branch stock writes did not bump expected revision';
  end if;
  if (select revision from inventory.inventory_feed_revisions
      where branch_id = 'a1800000-0000-4000-8000-000000000002') <> 1 then
    raise exception 'FAIL global material change did not invalidate the other branch';
  end if;
end;
$revision$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a1800000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}', true);

do $scope$
declare v_ids uuid[];
begin
  select array_agg(branch_id order by branch_id)
    into v_ids from inventory.inventory_feed_revisions;
  if v_ids is distinct from array['a1800000-0000-4000-8000-000000000001'::uuid] then
    raise exception 'FAIL inventory manager read revisions outside assigned branch: %', v_ids;
  end if;
end;
$scope$;

select set_config('request.jwt.claims',
  '{"sub":"a1800000-0000-4000-8000-000000000012","role":"authenticated","aud":"authenticated"}', true);

do $unscoped$
begin
  if exists (select 1 from inventory.inventory_feed_revisions) then
    raise exception 'FAIL non-staff identity read inventory revisions';
  end if;
end;
$unscoped$;

reset role;
insert into inventory.raw_material_stock (branch_id, material_id, quantity_on_hand)
values ('a1800000-0000-4000-8000-000000000002',
        'a1800000-0000-4000-8000-000000000031', 2);
delete from core.branches where id = 'a1800000-0000-4000-8000-000000000002';
do $cascade$
begin
  if exists (select 1 from inventory.inventory_feed_revisions
             where branch_id = 'a1800000-0000-4000-8000-000000000002') then
    raise exception 'FAIL deleted branch kept an inventory revision';
  end if;
end;
$cascade$;

rollback;
