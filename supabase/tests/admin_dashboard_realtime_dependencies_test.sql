-- Isolated Supabase-compatible database only. All synthetic data rolls back.
\set ON_ERROR_STOP on
begin;

do $$
declare
  v_table record;
  v_oid regclass;
begin
  for v_table in
    select *
    from (values
      ('orders', 'orders'),
      ('orders', 'dashboard_feed_revisions'),
      ('core', 'app_settings'),
      ('catalog', 'products'),
      ('core', 'branches')
    ) as expected(schema_name, table_name)
  loop
    v_oid := to_regclass(format('%I.%I', v_table.schema_name, v_table.table_name));
    if v_oid is null then
      raise exception 'FAIL: dashboard source %.% is missing',
        v_table.schema_name, v_table.table_name;
    end if;

    if not exists (
      select 1
      from pg_publication_tables p
      where p.pubname = 'supabase_realtime'
        and p.schemaname = v_table.schema_name
        and p.tablename = v_table.table_name
    ) then
      raise exception 'FAIL: dashboard source %.% is not in Realtime publication',
        v_table.schema_name, v_table.table_name;
    end if;

    if not coalesce((select c.relrowsecurity from pg_class c where c.oid = v_oid), false)
       or not has_table_privilege('authenticated', v_oid, 'SELECT') then
      raise exception 'FAIL: dashboard source %.% must keep authenticated SELECT behind RLS',
        v_table.schema_name, v_table.table_name;
    end if;
  end loop;
  if has_table_privilege('anon', 'orders.dashboard_feed_revisions', 'select')
     or has_table_privilege('authenticated', 'orders.dashboard_feed_revisions',
                            'insert,update,delete,truncate,references,trigger')
     or has_function_privilege('authenticated', 'orders.bump_dashboard_feed_revision()', 'execute')
     or has_function_privilege('anon', 'orders.bump_dashboard_feed_revision()', 'execute') then
    raise exception 'FAIL dashboard revision data must be private and read-only';
  end if;
  for v_table in
    select * from (values
      ('orders', 'order_items'),
      ('identity', 'profiles')
    ) as expected(schema_name, table_name)
  loop
    v_oid := to_regclass(format('%I.%I', v_table.schema_name, v_table.table_name));
    if not coalesce((select c.relrowsecurity from pg_class c where c.oid = v_oid), false)
       or not has_table_privilege('authenticated', v_oid, 'SELECT')
       or not exists (
         select 1 from pg_trigger t where t.tgrelid = v_oid
           and t.tgfoid = 'orders.bump_dashboard_feed_revision()'::regprocedure
           and t.tgenabled = 'O'
       ) then
      raise exception 'FAIL dashboard private source lacks RLS, SELECT or trigger: %.%',
        v_table.schema_name, v_table.table_name;
    end if;
  end loop;
end
$$;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values
  ('a1300000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'DASH-SCOPE-A', 'فرع أ', 'Dashboard A', 'A', true),
  ('a1300000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'DASH-SCOPE-B', 'فرع ب', 'Dashboard B', 'B', true);
insert into auth.users (id, email)
values
  ('a1300000-0000-4000-8000-000000000011', 'dashboard-scope@test.local'),
  ('a1300000-0000-4000-8000-000000000012', 'dashboard-customer@test.local'),
  ('a1300000-0000-4000-8000-000000000013', 'dashboard-global@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('a1300000-0000-4000-8000-000000000021',
   'a1300000-0000-4000-8000-000000000011', 'active', 'Scoped manager', 'dashboard-scope@test.local'),
  ('a1300000-0000-4000-8000-000000000023',
   'a1300000-0000-4000-8000-000000000013', 'active', 'Global manager', 'dashboard-global@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1300000-0000-4000-8000-000000000021', r.id, 'a1300000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1300000-0000-4000-8000-000000000023', r.id, null
  from identity.roles r where r.code = 'manager';

insert into orders.orders
  (id, order_number, branch_id, fulfillment_type, status, subtotal, grand_total, idempotency_key)
values
  ('a1300000-0000-4000-8000-000000000031', 'DASH-ITEM-A',
   'a1300000-0000-4000-8000-000000000001', 'pickup', 'pending', 10, 10, 'dash-item-a'),
  ('a1300000-0000-4000-8000-000000000032', 'DASH-ITEM-B',
   'a1300000-0000-4000-8000-000000000002', 'pickup', 'pending', 10, 10, 'dash-item-b');
insert into orders.order_items
  (order_id, product_name_ar, product_name_en, sku_snapshot, unit_price, quantity, line_total)
values
  ('a1300000-0000-4000-8000-000000000031', 'اختبار', 'Test', 'DASH-A', 10, 1, 10),
  ('a1300000-0000-4000-8000-000000000032', 'اختبار', 'Test', 'DASH-B', 10, 1, 10);

do $profile$
declare
  v_revision bigint;
begin
  select revision into strict v_revision from orders.dashboard_feed_revisions where branch_id is null;
  update identity.profiles set full_name = 'Renamed'
    where id = 'a1300000-0000-4000-8000-000000000012';
  if (select revision from orders.dashboard_feed_revisions where branch_id is null)
       is distinct from v_revision + 1 then
    raise exception 'FAIL dashboard customer revision did not advance';
  end if;
end;
$profile$;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a1300000-0000-4000-8000-000000000011","role":"authenticated"}', true);
do $scoped$
begin
  if (select array_agg(branch_id) from orders.dashboard_feed_revisions)
       is distinct from array['a1300000-0000-4000-8000-000000000001'::uuid] then
    raise exception 'FAIL manager dashboard revision scope differs from assigned branch';
  end if;
end;
$scoped$;
select set_config('request.jwt.claims',
  '{"sub":"a1300000-0000-4000-8000-000000000012","role":"authenticated"}', true);
do $customer$
begin
  if exists (select 1 from orders.dashboard_feed_revisions) then
    raise exception 'FAIL customer can see dashboard revisions';
  end if;
end;
$customer$;
select set_config('request.jwt.claims',
  '{"sub":"a1300000-0000-4000-8000-000000000013","role":"authenticated"}', true);
do $global$
begin
  if (select count(*) from orders.dashboard_feed_revisions
      where branch_id is null or branch_id in (
        'a1300000-0000-4000-8000-000000000001', 'a1300000-0000-4000-8000-000000000002'
      )) <> 3 then
    raise exception 'FAIL global manager lost dashboard revision visibility';
  end if;
end;
$global$;

rollback;
select 'PASS: dashboard metric dependencies are published for scoped authenticated refresh'
  as admin_dashboard_realtime_dependencies;
