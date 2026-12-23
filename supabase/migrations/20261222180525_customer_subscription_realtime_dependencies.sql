-- Customer subscription screens use owner-checked RPCs. Keep those RPCs as the
-- source of truth and publish only an owner-readable revision counter for
-- private entitlement, usage, schedule, and run changes.

do $preflight$
declare
  v_dependency record;
  v_oid regclass;
begin
  for v_dependency in
    select * from (values
      ('subscriptions', 'subscriptions', false),
      ('subscriptions', 'subscription_usage', false),
      ('subscriptions', 'customer_product_subscriptions', false),
      ('subscriptions', 'customer_product_subscription_items', false),
      ('subscriptions', 'customer_product_subscription_runs', false),
      ('subscriptions', 'plans', true),
      ('subscriptions', 'plan_branches', true),
      ('subscriptions', 'plan_products', true),
      ('catalog', 'products', true)
    ) as dependencies(schema_name, table_name, is_public)
  loop
    v_oid := to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name));
    if v_oid is null then
      raise exception 'Customer subscription dependency is missing: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not (select c.relrowsecurity from pg_class c where c.oid = v_oid) then
      raise exception 'Customer subscription dependency has RLS disabled: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not has_table_privilege('authenticated', v_oid, 'select') then
      raise exception 'Authenticated SELECT is missing for customer subscription dependency %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if v_dependency.is_public then
      if not has_table_privilege('anon', v_oid, 'select') then
        raise exception 'Public subscription dependency lost its existing anon SELECT: %.%',
          v_dependency.schema_name, v_dependency.table_name;
      end if;
    elsif has_table_privilege('anon', v_oid, 'select') then
      raise exception 'Private subscription dependency is readable by anon: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
  end loop;

  if not exists (
    select 1 from pg_policies
     where schemaname = 'subscriptions'
       and tablename = 'subscriptions'
       and policyname = 'subscriptions_read'
       and 'authenticated' = any(roles)
       and lower(coalesce(qual, '')) like '%auth.uid%'
  ) or not exists (
    select 1 from pg_policies
     where schemaname = 'subscriptions'
       and tablename = 'customer_product_subscriptions'
       and policyname = 'cps_select_own'
       and 'authenticated' = any(roles)
       and lower(coalesce(qual, '')) like '%auth.uid%'
  ) then
    raise exception 'Customer subscription owner RLS contracts changed';
  end if;
  if not has_schema_privilege('authenticated', 'subscriptions', 'usage') then
    raise exception 'Authenticated Realtime schema access for subscriptions is missing';
  end if;
end;
$preflight$;

create table if not exists subscriptions.customer_subscription_feed_revisions (
  -- DELETE payloads may include the primary key even with owner RLS.
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  revision bigint not null default 1 check (revision > 0),
  updated_at timestamptz not null default clock_timestamp()
);

do $identity$
begin
  if not exists (
    select 1 from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attname = 'id'
    where c.conrelid = 'subscriptions.customer_subscription_feed_revisions'::regclass
      and c.contype = 'p' and c.conkey = array[a.attnum]
  ) then
    raise exception 'Subscription revision publication requires an opaque primary key';
  end if;
end;
$identity$;

comment on table subscriptions.customer_subscription_feed_revisions is
  'Owner-scoped invalidation only for customer plan and product subscriptions; it contains no subscription or usage data.';

alter table subscriptions.customer_subscription_feed_revisions enable row level security;
revoke all on table subscriptions.customer_subscription_feed_revisions
  from public, anon, authenticated;
grant select on table subscriptions.customer_subscription_feed_revisions
  to authenticated;
drop policy if exists customer_subscription_feed_revisions_select_own
  on subscriptions.customer_subscription_feed_revisions;
create policy customer_subscription_feed_revisions_select_own
  on subscriptions.customer_subscription_feed_revisions
  for select to authenticated
  using (user_id = (select auth.uid()));

create table if not exists subscriptions.customer_plan_feed_revisions (
  id boolean primary key default true check (id),
  revision bigint not null default 1 check (revision > 0),
  updated_at timestamptz not null default clock_timestamp()
);

comment on table subscriptions.customer_plan_feed_revisions is
  'Public plan configuration invalidation only; contains no plan, price, or subscription rows.';

alter table subscriptions.customer_plan_feed_revisions enable row level security;
revoke all on table subscriptions.customer_plan_feed_revisions
  from public, anon, authenticated;
grant select on table subscriptions.customer_plan_feed_revisions
  to anon, authenticated;
drop policy if exists customer_plan_feed_revisions_read
  on subscriptions.customer_plan_feed_revisions;
create policy customer_plan_feed_revisions_read
  on subscriptions.customer_plan_feed_revisions
  for select to anon, authenticated
  using (id);

insert into subscriptions.customer_plan_feed_revisions (id)
values (true)
on conflict (id) do nothing;

create or replace function subscriptions.bump_customer_subscription_feed_revision(
  p_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  -- Account deletion can anonymize a subscription after auth.users has
  -- already removed its owner. The revision row cascades with that owner.
  if p_user_id is null or not exists (
    select 1 from auth.users where id = p_user_id
  ) then
    return;
  end if;
  insert into subscriptions.customer_subscription_feed_revisions
    (user_id, revision, updated_at)
  values (p_user_id, 1, clock_timestamp())
  on conflict (user_id) do update
    set revision = subscriptions.customer_subscription_feed_revisions.revision + 1,
        updated_at = excluded.updated_at;
end;
$fn$;

create or replace function subscriptions.capture_customer_subscription_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old_owner uuid;
  v_new_owner uuid;
  v_old_parent uuid;
  v_new_parent uuid;
begin
  if tg_table_name in (
    'subscriptions',
    'customer_product_subscriptions',
    'customer_product_subscription_runs'
  ) then
    if tg_op <> 'INSERT' then v_old_owner := old.user_id; end if;
    if tg_op <> 'DELETE' then v_new_owner := new.user_id; end if;
  elsif tg_table_name = 'subscription_usage' then
    if tg_op <> 'INSERT' then v_old_parent := old.subscription_id; end if;
    if tg_op <> 'DELETE' then v_new_parent := new.subscription_id; end if;
    if v_old_parent is not null then
      select s.user_id into v_old_owner
        from subscriptions.subscriptions s where s.id = v_old_parent;
    end if;
    if v_new_parent is not null then
      select s.user_id into v_new_owner
        from subscriptions.subscriptions s where s.id = v_new_parent;
    end if;
  elsif tg_table_name = 'customer_product_subscription_items' then
    if tg_op <> 'INSERT' then v_old_parent := old.subscription_id; end if;
    if tg_op <> 'DELETE' then v_new_parent := new.subscription_id; end if;
    if v_old_parent is not null then
      select s.user_id into v_old_owner
        from subscriptions.customer_product_subscriptions s
       where s.id = v_old_parent;
    end if;
    if v_new_parent is not null then
      select s.user_id into v_new_owner
        from subscriptions.customer_product_subscriptions s
       where s.id = v_new_parent;
    end if;
  end if;

  perform subscriptions.bump_customer_subscription_feed_revision(v_old_owner);
  if v_new_owner is distinct from v_old_owner then
    perform subscriptions.bump_customer_subscription_feed_revision(v_new_owner);
  end if;

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$fn$;

create or replace function subscriptions.bump_customer_plan_feed_revision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  update subscriptions.customer_plan_feed_revisions
     set revision = revision + 1,
         updated_at = clock_timestamp()
   where id;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$fn$;

revoke all on function subscriptions.bump_customer_subscription_feed_revision(uuid)
  from public, anon, authenticated;
revoke all on function subscriptions.capture_customer_subscription_feed_revision()
  from public, anon, authenticated;
revoke all on function subscriptions.bump_customer_plan_feed_revision()
  from public, anon, authenticated;

drop trigger if exists trg_customer_subscription_feed_revision
  on subscriptions.subscriptions;
create trigger trg_customer_subscription_feed_revision
  after insert or update or delete on subscriptions.subscriptions
  for each row execute function subscriptions.capture_customer_subscription_feed_revision();

drop trigger if exists trg_customer_subscription_usage_feed_revision
  on subscriptions.subscription_usage;
create trigger trg_customer_subscription_usage_feed_revision
  after insert or update or delete on subscriptions.subscription_usage
  for each row execute function subscriptions.capture_customer_subscription_feed_revision();

drop trigger if exists trg_customer_product_subscription_feed_revision
  on subscriptions.customer_product_subscriptions;
create trigger trg_customer_product_subscription_feed_revision
  after insert or update or delete on subscriptions.customer_product_subscriptions
  for each row execute function subscriptions.capture_customer_subscription_feed_revision();

drop trigger if exists trg_customer_product_subscription_items_feed_revision
  on subscriptions.customer_product_subscription_items;
create trigger trg_customer_product_subscription_items_feed_revision
  after insert or update or delete on subscriptions.customer_product_subscription_items
  for each row execute function subscriptions.capture_customer_subscription_feed_revision();

drop trigger if exists trg_customer_product_subscription_runs_feed_revision
  on subscriptions.customer_product_subscription_runs;
create trigger trg_customer_product_subscription_runs_feed_revision
  after insert or update or delete on subscriptions.customer_product_subscription_runs
  for each row execute function subscriptions.capture_customer_subscription_feed_revision();

drop trigger if exists trg_customer_plan_feed_revision on subscriptions.plans;
create trigger trg_customer_plan_feed_revision
  after insert or update or delete on subscriptions.plans
  for each row execute function subscriptions.bump_customer_plan_feed_revision();

drop trigger if exists trg_customer_plan_branch_feed_revision on subscriptions.plan_branches;
create trigger trg_customer_plan_branch_feed_revision
  after insert or update or delete on subscriptions.plan_branches
  for each row execute function subscriptions.bump_customer_plan_feed_revision();

drop trigger if exists trg_customer_plan_product_feed_revision on subscriptions.plan_products;
create trigger trg_customer_plan_product_feed_revision
  after insert or update or delete on subscriptions.plan_products
  for each row execute function subscriptions.bump_customer_plan_feed_revision();

do $publication$
declare
  v_dependency record;
begin
  for v_dependency in
    select * from (values
      ('subscriptions', 'customer_subscription_feed_revisions'),
      ('subscriptions', 'customer_plan_feed_revisions'),
      ('catalog', 'products')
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
