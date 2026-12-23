-- Customer shell invalidation uses existing public RLS for storefront data
-- and owner-scoped RLS for customer rows. Sensitive product stock is never
-- granted to clients; only branch-level revision counters are published.

do $preflight$
declare
  v_dependency record;
  v_oid regclass;
begin
  for v_dependency in
    select * from (values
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
    v_oid := to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name));
    if v_oid is null then
      raise exception 'Customer Realtime dependency is missing: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not (select c.relrowsecurity from pg_class c where c.oid = v_oid) then
      raise exception 'Customer Realtime dependency has RLS disabled: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not has_table_privilege('authenticated', v_oid, 'select') then
      raise exception 'Authenticated SELECT is missing for customer feed dependency %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if v_dependency.is_public then
      if not has_table_privilege('anon', v_oid, 'select') then
        raise exception 'Public customer feed dependency lost its existing anon SELECT: %.%',
          v_dependency.schema_name, v_dependency.table_name;
      end if;
    elsif has_table_privilege('anon', v_oid, 'select') then
      raise exception 'Private customer feed dependency is readable by anon: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
  end loop;

  if to_regclass('inventory.branch_stock') is null
     or not (select c.relrowsecurity from pg_class c
              where c.oid = 'inventory.branch_stock'::regclass)
     or has_table_privilege('anon', 'inventory.branch_stock', 'select')
     or has_table_privilege('authenticated', 'inventory.branch_stock', 'select') then
    raise exception 'Customer feed preflight found direct product-stock SELECT access';
  end if;

  if to_regclass('core.branches') is null
     or to_regclass('core.brands') is null
     or to_regclass('core.delivery_zones') is null
     or to_regclass('core.delivery_zone_branches') is null then
    raise exception 'Customer branch/storefront signal source table is missing';
  end if;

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
      raise exception 'Customer feed owner policy is missing or changed: %.% (%).',
        v_dependency.schema_name, v_dependency.table_name, v_dependency.policy_name;
    end if;
  end loop;
end;
$preflight$;

create table if not exists catalog.customer_shell_feed_revisions (
  id boolean primary key default true check (id),
  revision bigint not null default 0 check (revision >= 0),
  updated_at timestamptz not null default now()
);

comment on table catalog.customer_shell_feed_revisions is
  'Public storefront/branch configuration invalidation only; contains no business rows.';

alter table catalog.customer_shell_feed_revisions enable row level security;
revoke all on table catalog.customer_shell_feed_revisions from public, anon, authenticated;
grant select on table catalog.customer_shell_feed_revisions to anon, authenticated;
drop policy if exists customer_shell_feed_revisions_read
  on catalog.customer_shell_feed_revisions;
create policy customer_shell_feed_revisions_read
  on catalog.customer_shell_feed_revisions
  for select to anon, authenticated
  using (id);

insert into catalog.customer_shell_feed_revisions (id)
values (true)
on conflict (id) do nothing;

create table if not exists catalog.customer_loyalty_feed_revisions (
  id boolean primary key default true check (id),
  revision bigint not null default 0 check (revision >= 0),
  updated_at timestamptz not null default now()
);

comment on table catalog.customer_loyalty_feed_revisions is
  'Public loyalty configuration invalidation only; contains no account or ledger data.';

alter table catalog.customer_loyalty_feed_revisions enable row level security;
revoke all on table catalog.customer_loyalty_feed_revisions from public, anon, authenticated;
grant select on table catalog.customer_loyalty_feed_revisions to anon, authenticated;
drop policy if exists customer_loyalty_feed_revisions_read
  on catalog.customer_loyalty_feed_revisions;
create policy customer_loyalty_feed_revisions_read
  on catalog.customer_loyalty_feed_revisions
  for select to anon, authenticated
  using (id);

insert into catalog.customer_loyalty_feed_revisions (id)
values (true)
on conflict (id) do nothing;

create table if not exists catalog.customer_branch_stock_feed_revisions (
  branch_id uuid primary key references core.branches(id) on delete cascade,
  revision bigint not null default 0 check (revision >= 0),
  updated_at timestamptz not null default now()
);

comment on table catalog.customer_branch_stock_feed_revisions is
  'Customer-visible branch stock invalidation counter; no product IDs or quantities.';

alter table catalog.customer_branch_stock_feed_revisions enable row level security;
revoke all on table catalog.customer_branch_stock_feed_revisions from public, anon, authenticated;
grant select on table catalog.customer_branch_stock_feed_revisions to anon, authenticated;
drop policy if exists customer_branch_stock_feed_revisions_active_branch_read
  on catalog.customer_branch_stock_feed_revisions;
create policy customer_branch_stock_feed_revisions_active_branch_read
  on catalog.customer_branch_stock_feed_revisions
  for select to anon, authenticated
  using (
    exists (
      select 1 from core.branches b
       where b.id = branch_id and b.is_active
    )
  );

insert into catalog.customer_branch_stock_feed_revisions (branch_id)
select b.id from core.branches b
on conflict (branch_id) do nothing;

create or replace function catalog.bump_customer_shell_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  update catalog.customer_shell_feed_revisions
     set revision = revision + 1,
         updated_at = clock_timestamp()
   where id;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$fn$;

revoke all on function catalog.bump_customer_shell_feed_revision()
  from public, anon, authenticated;

drop trigger if exists trg_customer_shell_branch_feed_revision
  on core.branches;
create trigger trg_customer_shell_branch_feed_revision
  after insert or update or delete on core.branches
  for each row execute function catalog.bump_customer_shell_feed_revision();

drop trigger if exists trg_customer_shell_delivery_zone_feed_revision
  on core.delivery_zones;
create trigger trg_customer_shell_delivery_zone_feed_revision
  after insert or update or delete on core.delivery_zones
  for each row execute function catalog.bump_customer_shell_feed_revision();

drop trigger if exists trg_customer_shell_delivery_zone_branch_feed_revision
  on core.delivery_zone_branches;
create trigger trg_customer_shell_delivery_zone_branch_feed_revision
  after insert or update or delete on core.delivery_zone_branches
  for each row execute function catalog.bump_customer_shell_feed_revision();

create or replace function catalog.bump_customer_loyalty_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  update catalog.customer_loyalty_feed_revisions
     set revision = revision + 1,
         updated_at = clock_timestamp()
   where id;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$fn$;

revoke all on function catalog.bump_customer_loyalty_feed_revision()
  from public, anon, authenticated;

drop trigger if exists trg_customer_loyalty_brand_feed_revision
  on core.brands;
create trigger trg_customer_loyalty_brand_feed_revision
  after insert or update or delete on core.brands
  for each row execute function catalog.bump_customer_loyalty_feed_revision();

create or replace function catalog.bump_customer_branch_stock_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old_branch_id uuid;
  v_new_branch_id uuid;
begin
  if tg_op <> 'INSERT' then v_old_branch_id := old.branch_id; end if;
  if tg_op <> 'DELETE' then v_new_branch_id := new.branch_id; end if;

  -- A branch deletion cascades to stock and its revision row together.
  if v_old_branch_id is not null
     and (tg_op <> 'DELETE' or exists (
       select 1 from core.branches where id = v_old_branch_id
     )) then
    insert into catalog.customer_branch_stock_feed_revisions
      (branch_id, revision, updated_at)
    values (v_old_branch_id, 1, clock_timestamp())
    on conflict (branch_id) do update
      set revision = catalog.customer_branch_stock_feed_revisions.revision + 1,
          updated_at = excluded.updated_at;
  end if;
  if v_new_branch_id is not null
     and v_new_branch_id is distinct from v_old_branch_id then
    insert into catalog.customer_branch_stock_feed_revisions
      (branch_id, revision, updated_at)
    values (v_new_branch_id, 1, clock_timestamp())
    on conflict (branch_id) do update
      set revision = catalog.customer_branch_stock_feed_revisions.revision + 1,
          updated_at = excluded.updated_at;
  end if;

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$fn$;

revoke all on function catalog.bump_customer_branch_stock_feed_revision()
  from public, anon, authenticated;

drop trigger if exists trg_customer_stock_feed_revision
  on inventory.branch_stock;
create trigger trg_customer_stock_feed_revision
  after insert or update or delete on inventory.branch_stock
  for each row execute function catalog.bump_customer_branch_stock_feed_revision();

do $publication$
declare
  v_dependency record;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    raise exception 'supabase_realtime publication is missing';
  end if;

  for v_dependency in
    select * from (values
      ('catalog', 'customer_shell_feed_revisions'),
      ('catalog', 'customer_loyalty_feed_revisions'),
      ('catalog', 'customer_branch_stock_feed_revisions'),
      ('marketing', 'banners'),
      ('marketing', 'banner_categories'),
      ('marketing', 'banner_products'),
      ('loyalty', 'loyalty_rewards'),
      ('loyalty', 'loyalty_rules'),
      ('loyalty', 'loyalty_tier_thresholds'),
      ('engagement', 'customer_favorites'),
      ('identity', 'profiles'),
      ('identity', 'customer_addresses'),
      ('orders', 'carts'),
      ('orders', 'cart_items'),
      ('orders', 'cart_item_options'),
      ('loyalty', 'loyalty_accounts'),
      ('loyalty', 'loyalty_transactions')
    ) as dependencies(schema_name, table_name)
  loop
    if not exists (
      select 1 from pg_publication_tables p
       where p.pubname = 'supabase_realtime'
         and p.schemaname = v_dependency.schema_name
         and p.tablename = v_dependency.table_name
    ) then
      execute format(
        'alter publication supabase_realtime add table %I.%I',
        v_dependency.schema_name,
        v_dependency.table_name
      );
    end if;
  end loop;
end;
$publication$;
