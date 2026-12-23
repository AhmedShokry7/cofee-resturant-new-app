-- Permission-scoped invalidation for Admin raw-material inventory.
-- Raw stock, movement and material rows remain behind their existing RPCs.

create table if not exists inventory.inventory_feed_revisions (
  branch_id uuid primary key references core.branches(id) on delete cascade,
  revision bigint not null default 0 check (revision >= 0),
  updated_at timestamptz not null default now()
);

comment on table inventory.inventory_feed_revisions is
  'Branch-scoped invalidation counters; contains no inventory quantities, costs, or movement details.';

alter table inventory.inventory_feed_revisions enable row level security;
revoke all on table inventory.inventory_feed_revisions from public, anon, authenticated;
grant select on table inventory.inventory_feed_revisions to authenticated;

drop policy if exists inventory_feed_revisions_staff_read
  on inventory.inventory_feed_revisions;
create policy inventory_feed_revisions_staff_read
  on inventory.inventory_feed_revisions
  for select to authenticated
  using (
    identity.is_staff()
    and identity.has_permission('inventory.read')
    and identity.can_manage_branch(branch_id)
  );

insert into inventory.inventory_feed_revisions (branch_id)
select b.id from core.branches b
on conflict (branch_id) do nothing;

create or replace function inventory.bump_inventory_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_branch_id uuid;
  v_old_branch_id uuid;
  v_new_branch_id uuid;
begin
  if tg_table_name in ('raw_material_stock', 'raw_material_movements') then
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
      insert into inventory.inventory_feed_revisions (branch_id, revision, updated_at)
      values (v_old_branch_id, 1, clock_timestamp())
      on conflict (branch_id) do update
        set revision = inventory.inventory_feed_revisions.revision + 1,
            updated_at = excluded.updated_at;
    end if;
    if v_new_branch_id is not null
       and v_new_branch_id is distinct from v_old_branch_id then
      insert into inventory.inventory_feed_revisions (branch_id, revision, updated_at)
      values (v_new_branch_id, 1, clock_timestamp())
      on conflict (branch_id) do update
        set revision = inventory.inventory_feed_revisions.revision + 1,
            updated_at = excluded.updated_at;
    end if;
  else
    -- Material and category definitions are global. Invalidate each branch
    -- under its own RLS scope so branch managers receive only their counters.
    for v_branch_id in select b.id from core.branches b loop
      insert into inventory.inventory_feed_revisions (branch_id, revision, updated_at)
      values (v_branch_id, 1, clock_timestamp())
      on conflict (branch_id) do update
        set revision = inventory.inventory_feed_revisions.revision + 1,
            updated_at = excluded.updated_at;
    end loop;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$fn$;

revoke all on function inventory.bump_inventory_feed_revision()
  from public, anon, authenticated;

do $triggers$
declare
  v_table text;
begin
  foreach v_table in array array[
    'raw_materials',
    'raw_material_categories',
    'raw_material_stock',
    'raw_material_movements'
  ] loop
    if to_regclass(format('inventory.%I', v_table)) is not null then
      execute format(
        'drop trigger if exists %I on inventory.%I',
        'trg_' || v_table || '_feed_revision', v_table
      );
      execute format(
        'create trigger %I after insert or update or delete on inventory.%I '
        'for each row execute function inventory.bump_inventory_feed_revision()',
        'trg_' || v_table || '_feed_revision', v_table
      );
    end if;
  end loop;
end;
$triggers$;

do $publication$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'inventory'
          and tablename = 'inventory_feed_revisions'
     ) then
    alter publication supabase_realtime
      add table inventory.inventory_feed_revisions;
  end if;
end;
$publication$;
