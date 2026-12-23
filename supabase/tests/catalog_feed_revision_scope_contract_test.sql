-- Public catalog relations use their existing RLS; private product stock
-- invalidates through a permission-scoped branch counter.
-- Run against an isolated database. All fixtures roll back.
begin;

do $contract$
declare
  v_table text;
begin
  if not exists (
    select 1 from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'catalog'
      and c.relname = 'branch_stock_feed_revisions'
      and c.relrowsecurity
  ) then
    raise exception 'FAIL catalog branch-stock revision table is missing RLS';
  end if;
  if has_table_privilege('anon', 'catalog.branch_stock_feed_revisions', 'select')
     or not has_table_privilege('authenticated', 'catalog.branch_stock_feed_revisions', 'select') then
    raise exception 'FAIL catalog branch-stock revision grants are too broad or missing';
  end if;
  if has_table_privilege('anon', 'inventory.branch_stock', 'select')
     or has_table_privilege('authenticated', 'inventory.branch_stock', 'select') then
    raise exception 'FAIL product stock became directly readable';
  end if;

  foreach v_table in array array[
    'products', 'categories', 'product_images', 'branch_product_pricing',
    'bundles', 'bundle_items', 'option_groups', 'option_values',
    'option_group_categories', 'product_option_groups',
    'product_option_value_pricing'
  ] loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'catalog'
         and tablename = v_table
    ) then
      raise exception 'FAIL public catalog dependency is not published: %', v_table;
    end if;
    if not (select c.relrowsecurity from pg_class c
            where c.oid = to_regclass(format('catalog.%I', v_table)))
       or not has_table_privilege('anon', to_regclass(format('catalog.%I', v_table)), 'select')
       or not has_table_privilege('authenticated', to_regclass(format('catalog.%I', v_table)), 'select') then
      raise exception 'FAIL catalog dependency grants/RLS differ: %', v_table;
    end if;
  end loop;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'catalog'
       and tablename = 'branch_stock_feed_revisions'
  ) then
    raise exception 'FAIL catalog branch-stock revisions are not published';
  end if;
  if not exists (
    select 1 from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'inventory'
      and c.relname = 'branch_stock'
      and t.tgname = 'trg_branch_stock_catalog_feed_revision'
      and not t.tgisinternal
  ) then
    raise exception 'FAIL protected branch stock does not bump catalog revisions';
  end if;
end;
$contract$;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values
  ('a1900000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'CATALOG-SCOPE-A', 'فرع أ', 'Catalog A', 'A', true),
  ('a1900000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'CATALOG-SCOPE-B', 'فرع ب', 'Catalog B', 'B', true);

insert into auth.users (id, email, phone, phone_confirmed_at)
values
  ('a1900000-0000-4000-8000-000000000011', 'catalog-scope@test.local', null, null),
  ('a1900000-0000-4000-8000-000000000012', 'catalog-unscoped@test.local', null, null);

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('a1900000-0000-4000-8000-000000000021',
   'a1900000-0000-4000-8000-000000000011', 'active', 'Catalog manager', 'catalog-scope@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1900000-0000-4000-8000-000000000021', r.id,
       'a1900000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'manager';

insert into catalog.categories (id, slug, name_ar, name_en)
values (
  'a1900000-0000-4000-8000-000000000031',
  'catalog-scope-test-category', 'اختبار', 'Test'
);
insert into catalog.products (
  id, category_id, sku, slug, name_ar, name_en, base_price
)
values (
  'a1900000-0000-4000-8000-000000000032',
  'a1900000-0000-4000-8000-000000000031',
  'CATALOG-SCOPE-TEST', 'catalog-scope-test', 'منتج اختبار', 'Test product', 10
);
insert into inventory.branch_stock (branch_id, product_id, quantity_on_hand)
values (
  'a1900000-0000-4000-8000-000000000001',
  'a1900000-0000-4000-8000-000000000032', 4
);
update inventory.branch_stock
   set quantity_on_hand = 5
 where branch_id = 'a1900000-0000-4000-8000-000000000001'
   and product_id = 'a1900000-0000-4000-8000-000000000032';
insert into catalog.branch_stock_feed_revisions (branch_id, revision)
values ('a1900000-0000-4000-8000-000000000002', 9);

do $revision$
begin
  if (select revision from catalog.branch_stock_feed_revisions
      where branch_id = 'a1900000-0000-4000-8000-000000000001') <> 2 then
    raise exception 'FAIL branch stock writes did not bump the scoped catalog revision';
  end if;
end;
$revision$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a1900000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}', true);

do $scope$
declare v_ids uuid[];
begin
  select array_agg(branch_id order by branch_id)
    into v_ids from catalog.branch_stock_feed_revisions;
  if v_ids is distinct from array['a1900000-0000-4000-8000-000000000001'::uuid] then
    raise exception 'FAIL catalog reader saw revisions outside assigned branch: %', v_ids;
  end if;
end;
$scope$;

select set_config('request.jwt.claims',
  '{"sub":"a1900000-0000-4000-8000-000000000012","role":"authenticated","aud":"authenticated"}', true);

do $unscoped$
begin
  if exists (select 1 from catalog.branch_stock_feed_revisions) then
    raise exception 'FAIL non-staff identity read catalog revisions';
  end if;
end;
$unscoped$;

rollback;
