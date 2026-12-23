-- Publish only catalog relations whose current RLS and SELECT grants already
-- define them as public catalog data. Product stock stays behind an RLS-scoped
-- branch revision counter instead of exposing inventory.branch_stock.

do $preflight$
declare
  v_table text;
  v_oid regclass;
begin
  foreach v_table in array array[
    'products',
    'categories',
    'product_images',
    'branch_product_pricing',
    'bundles',
    'bundle_items',
    'option_groups',
    'option_values',
    'option_group_categories',
    'product_option_groups',
    'product_option_value_pricing'
  ] loop
    v_oid := to_regclass(format('catalog.%I', v_table));
    if v_oid is null then
      raise exception 'catalog Realtime dependency is missing: %', v_table;
    end if;
    if not (select c.relrowsecurity from pg_class c where c.oid = v_oid) then
      raise exception 'catalog Realtime dependency has RLS disabled: %', v_table;
    end if;
    if not has_table_privilege('anon', v_oid, 'select')
       or not has_table_privilege('authenticated', v_oid, 'select') then
      raise exception 'catalog Realtime dependency grants changed: %', v_table;
    end if;
  end loop;

  if to_regclass('inventory.branch_stock') is null
     or not (select c.relrowsecurity from pg_class c
              where c.oid = 'inventory.branch_stock'::regclass)
     or has_table_privilege('anon', 'inventory.branch_stock', 'select')
     or has_table_privilege('authenticated', 'inventory.branch_stock', 'select') then
    raise exception 'product stock source is not protected by its expected RLS/grants';
  end if;
end;
$preflight$;

create table if not exists catalog.branch_stock_feed_revisions (
  branch_id uuid primary key references core.branches(id) on delete cascade,
  revision bigint not null default 0 check (revision >= 0),
  updated_at timestamptz not null default now()
);

comment on table catalog.branch_stock_feed_revisions is
  'Branch-scoped catalog stock invalidation. Contains no product or stock values.';

alter table catalog.branch_stock_feed_revisions enable row level security;
revoke all on table catalog.branch_stock_feed_revisions from public, anon, authenticated;
grant select on table catalog.branch_stock_feed_revisions to authenticated;

drop policy if exists branch_stock_feed_revisions_catalog_read
  on catalog.branch_stock_feed_revisions;
create policy branch_stock_feed_revisions_catalog_read
  on catalog.branch_stock_feed_revisions
  for select to authenticated
  using (
    identity.is_staff()
    and (
      identity.has_permission('catalog.read')
      or identity.has_permission('catalog.product.write')
    )
    and identity.can_manage_branch(branch_id)
  );

insert into catalog.branch_stock_feed_revisions (branch_id)
select b.id from core.branches b
on conflict (branch_id) do nothing;

create or replace function catalog.bump_branch_stock_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old_branch_id uuid;
  v_new_branch_id uuid;
begin
  if tg_op <> 'INSERT' then
    v_old_branch_id := old.branch_id;
  end if;
  if tg_op <> 'DELETE' then
    v_new_branch_id := new.branch_id;
  end if;

  -- A branch deletion cascades to stock and its revision row together.
  if v_old_branch_id is not null
     and (tg_op <> 'DELETE' or exists (
       select 1 from core.branches where id = v_old_branch_id
     )) then
    insert into catalog.branch_stock_feed_revisions (branch_id, revision, updated_at)
    values (v_old_branch_id, 1, clock_timestamp())
    on conflict (branch_id) do update
      set revision = catalog.branch_stock_feed_revisions.revision + 1,
          updated_at = excluded.updated_at;
  end if;
  if v_new_branch_id is not null
     and v_new_branch_id is distinct from v_old_branch_id then
    insert into catalog.branch_stock_feed_revisions (branch_id, revision, updated_at)
    values (v_new_branch_id, 1, clock_timestamp())
    on conflict (branch_id) do update
      set revision = catalog.branch_stock_feed_revisions.revision + 1,
          updated_at = excluded.updated_at;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$fn$;

revoke all on function catalog.bump_branch_stock_feed_revision()
  from public, anon, authenticated;

drop trigger if exists trg_branch_stock_catalog_feed_revision
  on inventory.branch_stock;
create trigger trg_branch_stock_catalog_feed_revision
  after insert or update or delete on inventory.branch_stock
  for each row execute function catalog.bump_branch_stock_feed_revision();

do $publication$
declare
  v_table text;
begin
  foreach v_table in array array[
    'products',
    'categories',
    'product_images',
    'branch_product_pricing',
    'bundles',
    'bundle_items',
    'option_groups',
    'option_values',
    'option_group_categories',
    'product_option_groups',
    'product_option_value_pricing'
  ] loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'catalog'
         and tablename = v_table
    ) then
      execute format(
        'alter publication supabase_realtime add table catalog.%I',
        v_table
      );
    end if;
  end loop;

  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'catalog'
       and tablename = 'branch_stock_feed_revisions'
  ) then
    alter publication supabase_realtime
      add table catalog.branch_stock_feed_revisions;
  end if;
end;
$publication$;
