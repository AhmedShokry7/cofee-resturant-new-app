-- Delivery Realtime exposes only a branch revision, scoped by staff permission.
-- Run against an isolated database. All fixtures roll back.
begin;

do $contract$
begin
  if not exists (
    select 1 from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'orders'
      and c.relname = 'delivery_feed_revisions'
      and c.relrowsecurity
  ) then
    raise exception 'FAIL delivery revision table is missing RLS';
  end if;

  if has_table_privilege('anon', 'orders.delivery_feed_revisions', 'select') then
    raise exception 'FAIL anonymous can read delivery revisions';
  end if;
  if not has_table_privilege('authenticated', 'orders.delivery_feed_revisions', 'select') then
    raise exception 'FAIL authenticated cannot subscribe to delivery revisions';
  end if;
  if has_table_privilege('authenticated', 'orders.delivery_feed_revisions',
                         'insert,update,delete,truncate,references,trigger') then
    raise exception 'FAIL authenticated inherited a non-read delivery revision privilege';
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'orders'
      and tablename = 'delivery_feed_revisions'
  ) then
    raise exception 'FAIL delivery revisions are absent from Realtime publication';
  end if;

  if (select count(*) from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'orders'
        and c.relname like 'delivery_%'
        and not t.tgisinternal
        and t.tgname like 'trg_delivery\_%\_feed_revision' escape '\') <> 6 then
    raise exception 'FAIL not every delivery source invalidates its branch';
  end if;
end;
$contract$;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values
  ('a1700000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'DELIVERY-SCOPE-A', 'فرع أ', 'Delivery A', 'A', true),
  ('a1700000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'DELIVERY-SCOPE-B', 'فرع ب', 'Delivery B', 'B', true);

insert into auth.users (id, email, phone, phone_confirmed_at)
values
  ('a1700000-0000-4000-8000-000000000011', 'delivery-scope@test.local', null, null),
  ('a1700000-0000-4000-8000-000000000012', 'delivery-unscoped@test.local', null, null);

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('a1700000-0000-4000-8000-000000000021',
   'a1700000-0000-4000-8000-000000000011', 'active', 'Delivery manager', 'delivery-scope@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1700000-0000-4000-8000-000000000021', r.id,
       'a1700000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'manager';

insert into orders.delivery_feed_revisions (branch_id, revision)
values ('a1700000-0000-4000-8000-000000000002', 8);

insert into orders.delivery_representatives (branch_id, staff_id)
values ('a1700000-0000-4000-8000-000000000001',
        'a1700000-0000-4000-8000-000000000021');

do $revision$
begin
  if (select revision from orders.delivery_feed_revisions
      where branch_id = 'a1700000-0000-4000-8000-000000000001') <> 1 then
    raise exception 'FAIL delivery representative insert did not create a revision';
  end if;
  update orders.delivery_representatives
     set notes = 'synthetic update'
   where branch_id = 'a1700000-0000-4000-8000-000000000001'
     and staff_id = 'a1700000-0000-4000-8000-000000000021';
  if (select revision from orders.delivery_feed_revisions
      where branch_id = 'a1700000-0000-4000-8000-000000000001') <> 2 then
    raise exception 'FAIL delivery representative update did not bump the revision';
  end if;
end;
$revision$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a1700000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}', true);

do $scope$
declare v_ids uuid[];
begin
  select array_agg(branch_id order by branch_id)
    into v_ids from orders.delivery_feed_revisions;
  if v_ids is distinct from array['a1700000-0000-4000-8000-000000000001'::uuid] then
    raise exception 'FAIL delivery manager read revisions outside assigned branch: %', v_ids;
  end if;
end;
$scope$;

select set_config('request.jwt.claims',
  '{"sub":"a1700000-0000-4000-8000-000000000012","role":"authenticated","aud":"authenticated"}', true);

do $unscoped$
begin
  if exists (select 1 from orders.delivery_feed_revisions) then
    raise exception 'FAIL non-staff identity read delivery revisions';
  end if;
end;
$unscoped$;

rollback;
