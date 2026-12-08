-- RLS contract for customer_websites.read and the customer-owned CRUD path.
-- Run only against an isolated Supabase-compatible database after migrations
-- 059 and 20261207090750_customer_websites_admin_read_permission.sql.
-- Fixtures roll back. Runtime checks require the real auth.uid(), permission
-- helper, and project roles; catalog checks alone do not prove runtime RLS.
\set ON_ERROR_STOP on

begin;

-- Default permission registry, grants, invoker view, and policy contract.
do $catalog$
declare
  v_policy_count integer;
begin
  if not exists (
    select 1 from identity.permissions
    where code = 'customer_websites.read'
      and name_en = 'Read customer websites'
      and name_ar = 'قراءة مواقع العملاء'
  ) then
    raise exception 'FAIL: customer_websites.read permission or localized labels are missing';
  end if;
  if not exists (
    select 1 from identity.role_permissions rp
    join identity.roles r on r.id = rp.role_id
    join identity.permissions p on p.id = rp.permission_id
    where r.code = 'manager' and p.code = 'customer_websites.read'
  ) then
    raise exception 'FAIL: manager is missing customer_websites.read';
  end if;
  if exists (
    select 1 from identity.role_permissions rp
    join identity.roles r on r.id = rp.role_id
    join identity.permissions p on p.id = rp.permission_id
    where r.code in ('branch_manager', 'staff', 'cashier')
      and p.code = 'customer_websites.read'
  ) then
    raise exception 'FAIL: a restricted default role received customer_websites.read';
  end if;
  if not coalesce((
    select c.relrowsecurity from pg_class c
    where c.oid = 'engagement.customer_websites'::regclass
  ), false) then
    raise exception 'FAIL: customer_websites RLS is disabled';
  end if;
  if not coalesce((
    select c.relkind = 'v'
       and coalesce(c.reloptions, array[]::text[]) @> array['security_invoker=true']::text[]
    from pg_class c where c.oid = 'public.customer_websites'::regclass
  ), false) then
    raise exception 'FAIL: public.customer_websites must be a security_invoker view';
  end if;

  if not has_table_privilege('authenticated', 'public.customer_websites', 'SELECT')
     or has_table_privilege('anon', 'public.customer_websites', 'SELECT')
     or has_table_privilege('authenticated', 'public.customer_websites', 'INSERT')
     or has_table_privilege('authenticated', 'public.customer_websites', 'UPDATE')
     or has_table_privilege('authenticated', 'public.customer_websites', 'DELETE') then
    raise exception 'FAIL: public bridge must be SELECT-only for authenticated and unavailable to anon';
  end if;
  if has_table_privilege('anon', 'engagement.customer_websites', 'SELECT')
     or has_table_privilege('anon', 'engagement.customer_websites', 'INSERT')
     or has_table_privilege('anon', 'engagement.customer_websites', 'UPDATE')
     or has_table_privilege('anon', 'engagement.customer_websites', 'DELETE') then
    raise exception 'FAIL: anon retains direct base-table privileges';
  end if;

  -- 059's customer CRUD grants stay in place; admin does not receive a new
  -- base-table write privilege from this read-only permission.
  if not has_table_privilege('authenticated', 'engagement.customer_websites', 'SELECT')
     or not has_table_privilege('authenticated', 'engagement.customer_websites', 'INSERT')
     or not has_table_privilege('authenticated', 'engagement.customer_websites', 'UPDATE')
     or not has_table_privilege('authenticated', 'engagement.customer_websites', 'DELETE')
     or has_table_privilege('authenticated', 'engagement.customer_websites', 'TRUNCATE')
     or has_table_privilege('authenticated', 'engagement.customer_websites', 'REFERENCES')
     or has_table_privilege('authenticated', 'engagement.customer_websites', 'TRIGGER') then
    raise exception 'FAIL: authenticated base-table privileges exceed existing customer CRUD';
  end if;

  select count(*) into v_policy_count from pg_policies
   where schemaname = 'engagement' and tablename = 'customer_websites';
  if v_policy_count <> 5 then
    raise exception 'FAIL: expected four owner policies and one admin read policy, got %', v_policy_count;
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname = 'engagement' and tablename = 'customer_websites'
      and policyname = 'customer_websites_admin_read'
      and cmd = 'SELECT'
      and roles::text[] = array['authenticated']::text[]
      and coalesce(qual, '') ilike '%customer_websites.read%'
  ) then
    raise exception 'FAIL: admin policy must be authenticated-only SELECT with customer_websites.read';
  end if;
  if not exists (
    select 1 from pg_policies
    where schemaname = 'engagement' and tablename = 'customer_websites'
      and policyname = 'customer_websites_select_own'
      and cmd = 'SELECT' and coalesce(qual, '') ilike '%auth.uid()%'
  ) or not exists (
    select 1 from pg_policies
    where schemaname = 'engagement' and tablename = 'customer_websites'
      and policyname = 'customer_websites_insert_own'
      and cmd = 'INSERT' and coalesce(with_check, '') ilike '%auth.uid()%'
  ) or not exists (
    select 1 from pg_policies
    where schemaname = 'engagement' and tablename = 'customer_websites'
      and policyname = 'customer_websites_update_own'
      and cmd = 'UPDATE'
      and coalesce(qual, '') ilike '%auth.uid()%'
      and coalesce(with_check, '') ilike '%auth.uid()%'
  ) or not exists (
    select 1 from pg_policies
    where schemaname = 'engagement' and tablename = 'customer_websites'
      and policyname = 'customer_websites_delete_own'
      and cmd = 'DELETE' and coalesce(qual, '') ilike '%auth.uid()%'
  ) then
    raise exception 'FAIL: customer-owned CRUD policies changed';
  end if;
end
$catalog$;

-- Fixtures: Auth creates customer profiles; staff have distinct identities.
insert into auth.users (id, email) values
  ('ce000000-0000-4000-8000-000000000001', 'cw-owner@test.local'),
  ('ce000000-0000-4000-8000-000000000002', 'cw-manager@test.local'),
  ('ce000000-0000-4000-8000-000000000003', 'cw-branch-manager@test.local'),
  ('ce000000-0000-4000-8000-000000000004', 'cw-customer-a@test.local'),
  ('ce000000-0000-4000-8000-000000000005', 'cw-customer-b@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('ce100000-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000001', 'active', 'CW Owner', 'cw-owner@test.local'),
  ('ce100000-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000002', 'active', 'CW Manager', 'cw-manager@test.local'),
  ('ce100000-0000-4000-8000-000000000003', 'ce000000-0000-4000-8000-000000000003', 'active', 'CW Branch Manager', 'cw-branch-manager@test.local');

insert into core.branches (id, brand_id, code, name_ar, name_en, address)
values (
  'ce200000-0000-4000-8000-000000000010',
  '00000000-0000-4000-8000-000000000001',
  'CW_ADMIN_READ_BRANCH', 'فرع اختبار المواقع', 'Customer Websites Test Branch', 'Synthetic fixture'
);

insert into identity.staff_roles (staff_id, role_id, branch_id)
select fixture.staff_id, r.id,
       case when fixture.role_code = 'branch_manager' then b.id else null end
from (values
  ('ce100000-0000-4000-8000-000000000001'::uuid, 'owner'::text),
  ('ce100000-0000-4000-8000-000000000002'::uuid, 'manager'::text),
  ('ce100000-0000-4000-8000-000000000003'::uuid, 'branch_manager'::text)
) as fixture(staff_id, role_code)
join identity.roles r on r.code = fixture.role_code
left join core.branches b on b.code = 'CW_ADMIN_READ_BRANCH';

insert into engagement.customer_websites (id, user_id, title) values
  ('ce200000-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000004', 'Customer A site'),
  ('ce200000-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000005', 'Customer B site');

-- Manager has the default read permission but cannot write via the bridge or
-- mutate customer rows through the base table's owner-only write policies.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"ce000000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
do $manager$
declare
  v_count integer;
  v_rows integer;
begin
  if not identity.has_permission('customer_websites.read') then
    raise exception 'FAIL: manager permission is not effective';
  end if;
  select count(*) into v_count from public.customer_websites;
  if v_count <> 2 then raise exception 'FAIL: manager saw % websites, expected 2', v_count; end if;

  begin
    insert into public.customer_websites (id, user_id, title)
    values ('ce200000-0000-4000-8000-000000000003',
            'ce000000-0000-4000-8000-000000000004', 'Unauthorized bridge insert');
    raise exception 'FAIL: manager inserted through the read-only bridge';
  exception when insufficient_privilege then null;
  end;

  begin
    insert into engagement.customer_websites (id, user_id, title)
    values ('ce200000-0000-4000-8000-000000000003',
            'ce000000-0000-4000-8000-000000000004', 'Unauthorized base insert');
    raise exception 'FAIL: manager inserted a customer website';
  exception when insufficient_privilege then null;
  end;

  update engagement.customer_websites set title = 'Unauthorized update'
   where id = 'ce200000-0000-4000-8000-000000000001';
  get diagnostics v_rows = row_count;
  if v_rows <> 0 then raise exception 'FAIL: manager updated a customer website'; end if;

  delete from engagement.customer_websites
   where id = 'ce200000-0000-4000-8000-000000000001';
  get diagnostics v_rows = row_count;
  if v_rows <> 0 then raise exception 'FAIL: manager deleted a customer website'; end if;
end
$manager$;

-- Owner access is implicit by project convention, not stored as a mutable
-- owner role_permissions row.
select set_config('request.jwt.claims', '{"sub":"ce000000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
do $owner$
declare v_count integer;
begin
  if not identity.has_permission('customer_websites.read') then
    raise exception 'FAIL: owner implicit permission was lost';
  end if;
  if exists (
    select 1 from identity.role_permissions rp
    join identity.roles r on r.id = rp.role_id
    join identity.permissions p on p.id = rp.permission_id
    where r.code = 'owner' and p.code = 'customer_websites.read'
  ) then raise exception 'FAIL: owner permission should remain implicit'; end if;
  select count(*) into v_count from public.customer_websites;
  if v_count <> 2 then raise exception 'FAIL: owner saw % websites, expected 2', v_count; end if;
end
$owner$;

-- A branch manager has no default grant, and these records have no branch key.
select set_config('request.jwt.claims', '{"sub":"ce000000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}', true);
do $branch_manager$
declare v_count integer;
begin
  if identity.has_permission('customer_websites.read') then
    raise exception 'FAIL: branch manager unexpectedly has customer_websites.read';
  end if;
  select count(*) into v_count from public.customer_websites;
  if v_count <> 0 then raise exception 'FAIL: unauthorized branch manager read % rows', v_count; end if;
end
$branch_manager$;

-- Customers retain own insert/read/update/delete and cannot read another user.
select set_config('request.jwt.claims', '{"sub":"ce000000-0000-4000-8000-000000000004","role":"authenticated","aud":"authenticated"}', true);
do $customer$
declare
  v_count integer;
  v_rows integer;
begin
  if identity.has_permission('customer_websites.read') then
    raise exception 'FAIL: customer unexpectedly has the staff permission';
  end if;
  select count(*) into v_count from public.customer_websites;
  if v_count <> 1 then raise exception 'FAIL: customer view exposed % rows, expected own row only', v_count; end if;

  update engagement.customer_websites set title = 'Customer A updated'
   where id = 'ce200000-0000-4000-8000-000000000001';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'FAIL: customer could not update own website'; end if;

  delete from engagement.customer_websites
   where id = 'ce200000-0000-4000-8000-000000000001';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'FAIL: customer could not delete own website'; end if;

  insert into engagement.customer_websites (id, user_id, title)
  values ('ce200000-0000-4000-8000-000000000004',
          'ce000000-0000-4000-8000-000000000004', 'Customer A recreated');
  select count(*) into v_count from public.customer_websites
   where id = 'ce200000-0000-4000-8000-000000000004';
  if v_count <> 1 then raise exception 'FAIL: customer could not insert own website'; end if;
end
$customer$;

-- Anonymous callers cannot query either the public bridge or the base table.
set local role anon;
select set_config('request.jwt.claims', '{}', true);
do $anonymous$
declare v_denied boolean := false;
begin
  begin perform count(*) from public.customer_websites;
  exception when insufficient_privilege then v_denied := true;
  end;
  if not v_denied then raise exception 'FAIL: anon read the public bridge view'; end if;
  v_denied := false;
  begin perform count(*) from engagement.customer_websites;
  exception when insufficient_privilege then v_denied := true;
  end;
  if not v_denied then raise exception 'FAIL: anon read the base table'; end if;
end
$anonymous$;

reset role;
rollback;
