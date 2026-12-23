-- Delivery screens need cross-client invalidation without publishing delivery
-- orders, cash receipts, representative details, or customer contact fields.
begin;

create table if not exists orders.delivery_feed_revisions (
  branch_id uuid primary key references core.branches(id) on delete cascade,
  revision bigint not null default 1 check (revision > 0),
  updated_at timestamptz not null default now()
);

alter table orders.delivery_feed_revisions enable row level security;
revoke all on table orders.delivery_feed_revisions from public, anon, authenticated;
grant select on table orders.delivery_feed_revisions to authenticated;

drop policy if exists delivery_feed_revisions_branch_read on orders.delivery_feed_revisions;
create policy delivery_feed_revisions_branch_read
on orders.delivery_feed_revisions
for select to authenticated
using (
  (select identity.is_staff())
  and (select identity.has_permission('delivery.manage'))
  and (select identity.can_manage_branch(branch_id))
);

create or replace function orders.bump_delivery_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_branch_ids uuid[];
  v_branch_id uuid;
begin
  if tg_op = 'DELETE' then
    v_branch_ids := array[old.branch_id];
  elsif tg_op = 'UPDATE' and old.branch_id is distinct from new.branch_id then
    v_branch_ids := array[old.branch_id, new.branch_id];
  elsif tg_op = 'UPDATE' then
    v_branch_ids := array[new.branch_id];
  else
    v_branch_ids := array[new.branch_id];
  end if;

  foreach v_branch_id in array v_branch_ids loop
    if v_branch_id is not null then
      insert into orders.delivery_feed_revisions(branch_id)
      values (v_branch_id)
      on conflict (branch_id) do update
        set revision = orders.delivery_feed_revisions.revision + 1,
            updated_at = clock_timestamp();
    end if;
  end loop;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$function$;

revoke all on function orders.bump_delivery_feed_revision()
  from public, anon, authenticated;

do $publication$
begin
  if not exists (
    select 1
      from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'orders'
       and tablename = 'delivery_feed_revisions'
  ) then
    alter publication supabase_realtime
      add table orders.delivery_feed_revisions;
  end if;
end;
$publication$;

do $triggers$
declare
  v_table text;
begin
  foreach v_table in array array[
    'delivery_assignments',
    'delivery_branch_settings',
    'delivery_cash_collections',
    'delivery_events',
    'delivery_handovers',
    'delivery_representatives'
  ] loop
    execute format(
      'drop trigger if exists %I on orders.%I',
      'trg_' || v_table || '_feed_revision', v_table
    );
    execute format(
      'create trigger %I after insert or update or delete on orders.%I '
      || 'for each row execute function orders.bump_delivery_feed_revision()',
      'trg_' || v_table || '_feed_revision', v_table
    );
  end loop;
end;
$triggers$;

commit;
