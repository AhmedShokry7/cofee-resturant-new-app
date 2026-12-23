-- Private subscription records remain behind RPCs. Realtime publishes only an
-- owner-readable revision plus public invalidation for plan/product changes.
begin;

do $contract$
declare
  v_dependency record;
begin
  for v_dependency in
    select * from (values
      ('subscriptions', 'customer_subscription_feed_revisions', false),
      ('subscriptions', 'customer_plan_feed_revisions', true),
      ('catalog', 'products', true)
    ) as dependencies(schema_name, table_name, is_public)
  loop
    if not exists (
      select 1 from pg_publication_tables p
       where p.pubname = 'supabase_realtime'
         and p.schemaname = v_dependency.schema_name
         and p.tablename = v_dependency.table_name
    ) then
      raise exception 'FAIL customer subscription feed dependency is not published: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not (select c.relrowsecurity from pg_class c
             where c.oid = to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)))
       or not has_table_privilege(
         'authenticated',
         to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
         'select'
       ) then
      raise exception 'FAIL customer subscription feed RLS/SELECT changed: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if v_dependency.is_public then
      if not has_table_privilege(
        'anon',
        to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
        'select'
      ) then
        raise exception 'FAIL public subscription configuration lost anon SELECT: %.%',
          v_dependency.schema_name, v_dependency.table_name;
      end if;
    elsif has_table_privilege(
      'anon',
      to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
      'select'
    ) then
      raise exception 'FAIL subscription revision is readable by anon';
    end if;
  end loop;

  for v_dependency in
    select * from (values
      ('subscriptions', 'subscriptions'),
      ('subscriptions', 'subscription_usage'),
      ('subscriptions', 'customer_product_subscriptions'),
      ('subscriptions', 'customer_product_subscription_items'),
      ('subscriptions', 'customer_product_subscription_runs')
    ) as private_sources(schema_name, table_name)
  loop
    if exists (
      select 1 from pg_publication_tables p
       where p.pubname = 'supabase_realtime'
         and p.schemaname = v_dependency.schema_name
         and p.tablename = v_dependency.table_name
    ) then
      raise exception 'FAIL private subscription source was published directly: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
    if not (select c.relrowsecurity from pg_class c
             where c.oid = to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)))
       or not has_table_privilege(
         'authenticated',
         to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
         'select'
       )
       or has_table_privilege(
         'anon',
         to_regclass(format('%I.%I', v_dependency.schema_name, v_dependency.table_name)),
         'select'
       ) then
      raise exception 'FAIL private subscription source RLS/ACL changed: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
  end loop;

  if not exists (
    select 1 from pg_policies p
     where p.schemaname = 'subscriptions'
       and p.tablename = 'customer_subscription_feed_revisions'
       and p.policyname = 'customer_subscription_feed_revisions_select_own'
       and 'authenticated' = any(p.roles)
       and lower(coalesce(p.qual, '')) like '%auth.uid%'
  ) then
    raise exception 'FAIL revision table is not owner-scoped';
  end if;
  if not has_schema_privilege('authenticated', 'subscriptions', 'usage') then
    raise exception 'FAIL authenticated subscription schema usage is missing';
  end if;
  if not exists (
    select 1 from pg_constraint c
    join pg_attribute a on a.attrelid = c.conrelid and a.attname = 'id'
    join pg_class t on t.oid = c.conrelid
    where c.conrelid = 'subscriptions.customer_subscription_feed_revisions'::regclass
      and c.contype = 'p' and c.conkey = array[a.attnum]
      and t.relreplident = 'd'
  ) then
    raise exception 'FAIL subscription DELETE events must use only the opaque revision id';
  end if;

  for v_dependency in
    select * from (values
      ('subscriptions', 'subscriptions', 'trg_customer_subscription_feed_revision'),
      ('subscriptions', 'subscription_usage', 'trg_customer_subscription_usage_feed_revision'),
      ('subscriptions', 'customer_product_subscriptions', 'trg_customer_product_subscription_feed_revision'),
      ('subscriptions', 'customer_product_subscription_items', 'trg_customer_product_subscription_items_feed_revision'),
      ('subscriptions', 'customer_product_subscription_runs', 'trg_customer_product_subscription_runs_feed_revision'),
      ('subscriptions', 'plans', 'trg_customer_plan_feed_revision'),
      ('subscriptions', 'plan_branches', 'trg_customer_plan_branch_feed_revision'),
      ('subscriptions', 'plan_products', 'trg_customer_plan_product_feed_revision')
    ) as source_triggers(schema_name, table_name, trigger_name)
  loop
    if not exists (
      select 1 from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = v_dependency.schema_name
        and c.relname = v_dependency.table_name
        and t.tgname = v_dependency.trigger_name
        and not t.tgisinternal
    ) then
      raise exception 'FAIL subscription source does not invalidate owner revision: %.%',
        v_dependency.schema_name, v_dependency.table_name;
    end if;
  end loop;

  if has_function_privilege(
       'anon',
       'subscriptions.bump_customer_subscription_feed_revision(uuid)',
       'execute'
     )
     or has_function_privilege(
       'authenticated',
       'subscriptions.bump_customer_subscription_feed_revision(uuid)',
       'execute'
     )
     or has_function_privilege(
       'anon',
       'subscriptions.capture_customer_subscription_feed_revision()',
       'execute'
     )
     or has_function_privilege(
       'authenticated',
       'subscriptions.capture_customer_subscription_feed_revision()',
       'execute'
     )
     or has_function_privilege(
       'anon',
       'subscriptions.bump_customer_plan_feed_revision()',
       'execute'
     )
     or has_function_privilege(
       'authenticated',
       'subscriptions.bump_customer_plan_feed_revision()',
       'execute'
     ) then
    raise exception 'FAIL subscription revision trigger helpers are client executable';
  end if;
end;
$contract$;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values ('a2300000-0000-4000-8000-000000000001',
        '00000000-0000-4000-8000-000000000001', 'SUBS-FEED', 'اختبار', 'Test', 'A', true);
insert into auth.users (id, email)
values ('a2300000-0000-4000-8000-000000000011', 'subscriber@test.local'),
       ('a2300000-0000-4000-8000-000000000012', 'other-subscriber@test.local');
insert into subscriptions.customer_product_subscriptions
  (user_id, recurrence_type, start_date, branch_id, fulfillment_type)
values ('a2300000-0000-4000-8000-000000000011', 'weekly', current_date,
        'a2300000-0000-4000-8000-000000000001', 'pickup');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a2300000-0000-4000-8000-000000000011","role":"authenticated"}', true);
do $owner$
begin
  if (select revision from subscriptions.customer_subscription_feed_revisions
      where user_id = 'a2300000-0000-4000-8000-000000000011') is distinct from 1 then
    raise exception 'FAIL owner did not see initial subscription revision';
  end if;
end;
$owner$;
select set_config('request.jwt.claims',
  '{"sub":"a2300000-0000-4000-8000-000000000012","role":"authenticated"}', true);
do $other$
begin
  if exists (select 1 from subscriptions.customer_subscription_feed_revisions
             where user_id = 'a2300000-0000-4000-8000-000000000011') then
    raise exception 'FAIL another user saw a private subscription revision';
  end if;
end;
$other$;

reset role;
delete from auth.users where id = 'a2300000-0000-4000-8000-000000000011';
do $cascade$
begin
  if exists (select 1 from subscriptions.customer_subscription_feed_revisions
             where user_id = 'a2300000-0000-4000-8000-000000000011') then
    raise exception 'FAIL deleted subscriber kept a revision';
  end if;
end;
$cascade$;

rollback;
