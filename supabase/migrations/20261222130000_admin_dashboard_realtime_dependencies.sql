-- Private source DELETE events can expose their primary keys through Realtime.
-- Publish opaque invalidations only. A null branch represents customer counts.
create table if not exists orders.dashboard_feed_revisions (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid unique nulls not distinct references core.branches(id) on delete cascade,
  revision bigint not null default 1 check (revision > 0)
);
alter table orders.dashboard_feed_revisions enable row level security;
revoke all on orders.dashboard_feed_revisions from public, anon, authenticated;
grant select on orders.dashboard_feed_revisions to authenticated;
drop policy if exists dashboard_feed_revisions_read on orders.dashboard_feed_revisions;
create policy dashboard_feed_revisions_read on orders.dashboard_feed_revisions
for select to authenticated using (
  (select identity.is_staff())
  and (select identity.has_permission('orders.read'))
  and case when branch_id is null then
    (select identity.has_permission('customers.read'))
    and (select identity.manages_all_branches())
  else identity.can_manage_branch(branch_id) end
);

create or replace function orders.bump_dashboard_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old_order_id uuid;
  v_new_order_id uuid;
begin
  if tg_table_name = 'profiles' then
    insert into orders.dashboard_feed_revisions(branch_id) values (null)
      on conflict (branch_id) do update
      set revision = orders.dashboard_feed_revisions.revision + 1;
  else
    if tg_op <> 'INSERT' then v_old_order_id := old.order_id; end if;
    if tg_op <> 'DELETE' then v_new_order_id := new.order_id; end if;
    -- A cascaded delete of the parent already emitted an order event.
    insert into orders.dashboard_feed_revisions(branch_id)
      select distinct o.branch_id from orders.orders o
       where o.id in (v_old_order_id, v_new_order_id)
         and o.test_only is not true
       order by o.branch_id
      on conflict (branch_id) do update
      set revision = orders.dashboard_feed_revisions.revision + 1;
  end if;
  return null;
end;
$fn$;
revoke all on function orders.bump_dashboard_feed_revision() from public, anon, authenticated;

drop trigger if exists trg_dashboard_profile_revision on identity.profiles;
create trigger trg_dashboard_profile_revision
after insert or update of full_name, created_at or delete on identity.profiles
for each row execute function orders.bump_dashboard_feed_revision();
drop trigger if exists trg_dashboard_item_revision on orders.order_items;
create trigger trg_dashboard_item_revision
after insert or update or delete on orders.order_items
for each row execute function orders.bump_dashboard_feed_revision();

do $$
declare
  v_table record;
begin
  if not exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) then
    raise exception 'supabase_realtime publication is required';
  end if;

  for v_table in
    select * from (values
      ('orders', 'dashboard_feed_revisions'),
      ('catalog', 'products'),
      ('core', 'branches')
    ) as sources(schema_name, table_name)
  loop
    if not exists (
      select 1
      from pg_publication_tables p
      where p.pubname = 'supabase_realtime'
        and p.schemaname = v_table.schema_name
        and p.tablename = v_table.table_name
    ) then
      execute format(
        'alter publication supabase_realtime add table %I.%I',
        v_table.schema_name, v_table.table_name
      );
    end if;
  end loop;
end
$$;
