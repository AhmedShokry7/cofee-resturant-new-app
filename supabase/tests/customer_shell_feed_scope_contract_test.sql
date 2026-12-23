-- Customer shell dependencies are published only with their established RLS.
-- Stock changes use a branch-only revision signal, never direct stock access.
begin;

do $contract$
declare
  v_dependency record;
begin
  for v_dependency in
    select * from (values
      ('catalog', 'customer_shell_feed_revisions', true),
      ('catalog', 'customer_loyalty_feed_revisions', true),
      ('catalog', 'customer_branch_stock_feed_revisions', true),
      ('marketing', 'banners', true),
      ('marketing', 'banner_categories', true),
      ('marketing', 'banner_products', true),
      ('loyalty', 'loyalty_rewards', true),
      ('loyalty', 'loyalty_rules', true),
      ('loyalty', 'loyalty_tier_thresholds', true),
      ('engagement', 'customer_favorites', false),
      ('identity', 'profiles', false),
      ('identity', 'customer_addresses', false),
      ('orders', 'carts', false),
      ('orders', 'cart_items', false),
      ('orders', 'cart_item_options', false),
      ('loyalty', 'loyalty_accounts', false),
      ('loyalty', 'loyalty_transactions', false)
    ) as dependencies(schema_name, table_name, is_public)
  loop
    if not exists (
      select 1 from pg_publication_tables p
       where p.pubname = 'supabase_realtime'
         and p.schemaname = v_dependency.schema_name
         and p.tablename = v_dependency.table_name
    ) then
      raise exception 'FAIL customer dependency is not published: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not (select c.relrowsecurity from pg_class c
             where c.oid = to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)))
       or not has_table_privilege(
         'authenticated',
         to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
         'select'
       ) then
      raise exception 'FAIL customer dependency RLS/SELECT changed: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if v_dependency.is_public then
      if not has_table_privilege(
        'anon',
        to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
        'select'
      ) then
        raise exception 'FAIL public dependency lost its existing anon SELECT: %.%',
          v_dependency.schema_name, v_dependency.table_name;
      end if;
    elsif has_table_privilege(
      'anon',
      to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
      'select'
    ) then
      raise exception 'FAIL private dependency is readable by anon: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
  end loop;

  for v_dependency in
    select * from (values
      ('engagement', 'customer_favorites', 'customer_favorites_all_own'),
      ('identity', 'profiles', 'profiles_select_own'),
      ('identity', 'customer_addresses', 'addresses_all_own'),
      ('orders', 'carts', 'carts_select_own'),
      ('orders', 'cart_items', 'cart_items_select_own'),
      ('orders', 'cart_item_options', 'cart_item_options_select_own'),
      ('loyalty', 'loyalty_accounts', 'loyalty_accounts_select_own'),
      ('loyalty', 'loyalty_transactions', 'loyalty_tx_select_own')
    ) as owner_policies(schema_name, table_name, policy_name)
  loop
    if not exists (
      select 1 from pg_policies p
       where p.schemaname = v_dependency.schema_name
         and p.tablename = v_dependency.table_name
         and p.policyname = v_dependency.policy_name
         and 'authenticated' = any(p.roles)
         and lower(coalesce(p.qual, '')) like '%auth.uid%'
    ) then
      raise exception 'FAIL owner RLS policy is absent or changed: %.% (%)',
        v_dependency.schema_name, v_dependency.table_name, v_dependency.policy_name;
    end if;
  end loop;

  if has_table_privilege('anon', 'inventory.branch_stock', 'select')
     or has_table_privilege('authenticated', 'inventory.branch_stock', 'select') then
    raise exception 'FAIL raw product stock is directly readable';
  end if;
  if not (select c.relrowsecurity from pg_class c
           where c.oid = 'catalog.customer_shell_feed_revisions'::regclass)
     or not (select c.relrowsecurity from pg_class c
              where c.oid = 'catalog.customer_loyalty_feed_revisions'::regclass)
     or not (select c.relrowsecurity from pg_class c
              where c.oid = 'catalog.customer_branch_stock_feed_revisions'::regclass) then
    raise exception 'FAIL customer revision counters must have RLS enabled';
  end if;
  if not exists (
    select 1 from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'inventory'
      and c.relname = 'branch_stock'
      and t.tgname = 'trg_customer_stock_feed_revision'
      and not t.tgisinternal
  ) then
    raise exception 'FAIL protected stock does not bump customer revisions';
  end if;
  if not exists (
    select 1 from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'core'
      and c.relname = 'branches'
      and t.tgname = 'trg_customer_shell_branch_feed_revision'
      and not t.tgisinternal
  ) or not exists (
    select 1 from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'core'
      and c.relname = 'delivery_zones'
      and t.tgname = 'trg_customer_shell_delivery_zone_feed_revision'
      and not t.tgisinternal
  ) or not exists (
    select 1 from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'core'
      and c.relname = 'delivery_zone_branches'
      and t.tgname = 'trg_customer_shell_delivery_zone_branch_feed_revision'
      and not t.tgisinternal
  ) then
    raise exception 'FAIL branch/delivery configuration does not bump the public revision';
  end if;
  if not exists (
    select 1 from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'core'
      and c.relname = 'brands'
      and t.tgname = 'trg_customer_loyalty_brand_feed_revision'
      and not t.tgisinternal
  ) then
    raise exception 'FAIL brand changes do not bump the loyalty revision';
  end if;
end;
$contract$;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values
  ('a2100000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'CUSTOMER-FEED-A', 'فرع أ', 'Customer Feed A', 'A', true),
  ('a2100000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'CUSTOMER-FEED-INACTIVE', 'فرع ب', 'Customer Feed B', 'B', false);

insert into catalog.categories (id, slug, name_ar, name_en)
values (
  'a2100000-0000-4000-8000-000000000011',
  'customer-feed-test-category', 'اختبار', 'Customer feed test'
);
insert into catalog.products (
  id, category_id, sku, slug, name_ar, name_en, base_price
)
values (
  'a2100000-0000-4000-8000-000000000012',
  'a2100000-0000-4000-8000-000000000011',
  'CUSTOMER-FEED-TEST', 'customer-feed-test', 'منتج اختبار', 'Customer feed test', 10
);

insert into inventory.branch_stock (branch_id, product_id, quantity_on_hand)
values (
  'a2100000-0000-4000-8000-000000000001',
  'a2100000-0000-4000-8000-000000000012', 4
);
update inventory.branch_stock
   set quantity_on_hand = 5
 where branch_id = 'a2100000-0000-4000-8000-000000000001'
   and product_id = 'a2100000-0000-4000-8000-000000000012';
update core.branches
   set name_en = 'Customer Feed A updated'
 where id = 'a2100000-0000-4000-8000-000000000001';
update core.brands
   set name_en = 'Customer Feed Brand updated'
 where id = '00000000-0000-4000-8000-000000000001';

do $revision$
begin
  if (select revision from catalog.customer_branch_stock_feed_revisions
      where branch_id = 'a2100000-0000-4000-8000-000000000001') <> 2 then
    raise exception 'FAIL stock insert/update did not bump the branch revision';
  end if;
  if (select revision from catalog.customer_shell_feed_revisions where id) < 3 then
    raise exception 'FAIL branch/delivery configuration did not bump global revision';
  end if;
  if (select revision from catalog.customer_loyalty_feed_revisions where id) <> 1 then
    raise exception 'FAIL brand changes did not bump loyalty configuration revision';
  end if;
end;
$revision$;

set local role anon;
do $anonymous_scope$
begin
  if not exists (
    select 1 from catalog.customer_branch_stock_feed_revisions
     where branch_id = 'a2100000-0000-4000-8000-000000000001'
  ) then
    raise exception 'FAIL anonymous customer cannot read active-branch invalidation';
  end if;
  if exists (
    select 1 from catalog.customer_branch_stock_feed_revisions
     where branch_id = 'a2100000-0000-4000-8000-000000000002'
  ) then
    raise exception 'FAIL inactive branch invalidation is visible to customers';
  end if;
  if not exists (select 1 from catalog.customer_shell_feed_revisions where id) then
    raise exception 'FAIL public storefront revision is not readable';
  end if;
  if not exists (select 1 from catalog.customer_loyalty_feed_revisions where id) then
    raise exception 'FAIL public loyalty revision is not readable';
  end if;
end;
$anonymous_scope$;

-- Deleting a stocked branch cascades through inventory.branch_stock.
-- Neither storefront nor Admin triggers may recreate the removed branch key.
reset role;
delete from core.branches where id = 'a2100000-0000-4000-8000-000000000001';
do $cascade$
begin
  if exists (select 1 from catalog.customer_branch_stock_feed_revisions
             where branch_id = 'a2100000-0000-4000-8000-000000000001')
     or exists (select 1 from catalog.branch_stock_feed_revisions
                where branch_id = 'a2100000-0000-4000-8000-000000000001') then
    raise exception 'FAIL deleted branch kept stock revision rows';
  end if;
end;
$cascade$;

rollback;
