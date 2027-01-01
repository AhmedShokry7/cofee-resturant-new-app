-- Regression for headcount disclosure in admin_hr_dashboard.
-- Run against an isolated Supabase-compatible database after 212 and the
-- forward migration 20261207092731_gate_hr_dashboard_headcount.sql.
-- Real auth.uid(), role permissions, helper functions and HR tables are needed.
\set ON_ERROR_STOP on

begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('a5100000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'HR-DASH-A', 'فرع أ', 'HR Dash A', 'addr-a', true, '{}'::jsonb),
  ('a5100000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'HR-DASH-B', 'فرع ب', 'HR Dash B', 'addr-b', true, '{}'::jsonb);

insert into auth.users (id, email) values
  ('a5200000-0000-4000-8000-000000000001', 'hr-dash-branch@test.local'),
  ('a5200000-0000-4000-8000-000000000002', 'hr-dash-a@test.local'),
  ('a5200000-0000-4000-8000-000000000003', 'hr-dash-b@test.local'),
  ('a5200000-0000-4000-8000-000000000004', 'hr-dash-cashier@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('a5300000-0000-4000-8000-000000000001', 'a5200000-0000-4000-8000-000000000001', 'active', 'HR Dash Branch Manager', 'hr-dash-branch@test.local'),
  ('a5300000-0000-4000-8000-000000000002', 'a5200000-0000-4000-8000-000000000002', 'active', 'HR Dash Employee A', 'hr-dash-a@test.local'),
  ('a5300000-0000-4000-8000-000000000003', 'a5200000-0000-4000-8000-000000000003', 'active', 'HR Dash Employee B', 'hr-dash-b@test.local'),
  ('a5300000-0000-4000-8000-000000000004', 'a5200000-0000-4000-8000-000000000004', 'active', 'HR Dash Cashier', 'hr-dash-cashier@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a5300000-0000-4000-8000-000000000001', r.id, 'a5100000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'branch_manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select sm.id, r.id, b.branch_id
  from (values
    ('a5300000-0000-4000-8000-000000000002'::uuid, 'a5100000-0000-4000-8000-000000000001'::uuid),
    ('a5300000-0000-4000-8000-000000000003'::uuid, 'a5100000-0000-4000-8000-000000000002'::uuid),
    ('a5300000-0000-4000-8000-000000000004'::uuid, 'a5100000-0000-4000-8000-000000000002'::uuid)
  ) b(staff_id, branch_id)
  join identity.staff_members sm on sm.id = b.staff_id
  join identity.roles r on r.code = 'cashier';

-- Migration 212 creates each employment row from the staff insert trigger.
update hr.employment_records e
   set department = case
     when e.staff_id in (
       'a5300000-0000-4000-8000-000000000001',
       'a5300000-0000-4000-8000-000000000002'
     ) then 'HR Dash Branch A'
     else 'HR Dash Branch B'
   end
 where e.staff_id in (
   'a5300000-0000-4000-8000-000000000001',
   'a5300000-0000-4000-8000-000000000002',
   'a5300000-0000-4000-8000-000000000003',
   'a5300000-0000-4000-8000-000000000004'
 );

set local role authenticated;

-- Authorized branch manager sees only employees in their own branch.
select set_config('request.jwt.claims',
  '{"sub":"a5200000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
do $$
declare result jsonb;
begin
  if not identity.has_permission('hr.employee.read') then
    raise exception 'FAIL: branch-manager fixture must hold hr.employee.read';
  end if;
  result := public.admin_hr_dashboard(null);
  if result #>> '{headcount,total}' IS DISTINCT FROM '2' then
    raise exception 'FAIL: branch-scoped headcount expected 2, got %', result #> '{headcount,total}';
  end if;
  result := public.admin_hr_reference();
  if not (result->'departments' @> '["HR Dash Branch A"]'::jsonb)
     or result->'departments' @> '["HR Dash Branch B"]'::jsonb then
    raise exception 'FAIL: HR reference exposed departments outside the caller branch: %', result->'departments';
  end if;
  begin
    perform public.admin_hr_dashboard('a5100000-0000-4000-8000-000000000002'::uuid);
    raise exception 'FAIL: branch manager read dashboard for an out-of-scope branch';
  exception when others then
    if sqlstate IS DISTINCT FROM '42501' or sqlerrm not like '%branch out of scope%' then raise; end if;
  end;
end $$;

-- Authenticated active staff without the dedicated read permission can still
-- use their own dashboard, but must receive no headcount aggregate.
select set_config('request.jwt.claims',
  '{"sub":"a5200000-0000-4000-8000-000000000004","role":"authenticated","aud":"authenticated"}', true);
do $$
declare result jsonb;
begin
  if identity.has_permission('hr.employee.read') then
    raise exception 'FAIL: cashier fixture unexpectedly holds hr.employee.read';
  end if;
  result := public.admin_hr_dashboard(null);
  if result ? 'headcount' and result->'headcount' IS DISTINCT FROM 'null'::jsonb then
    raise exception 'FAIL: employee without hr.employee.read received headcount: %', result->'headcount';
  end if;
end $$;

reset role;
rollback;
