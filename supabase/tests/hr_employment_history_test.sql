-- Append-only effective-date employment history and restricted-role access.
-- All fixtures and history rows are rolled back at the end.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('4d600000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'EMP-HIST-A', 'فرع تاريخ أ', 'History Branch A', 'addr', true, '{}'::jsonb),
  ('4d600000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'EMP-HIST-B', 'فرع تاريخ ب', 'History Branch B', 'addr', true, '{}'::jsonb);

insert into auth.users (id, email) values
  ('5d600000-0000-4000-8000-000000000001', 'employment-history-owner@test.local'),
  ('5d600000-0000-4000-8000-000000000002', 'employment-history-manager@test.local'),
  ('5d600000-0000-4000-8000-000000000003', 'employment-history-employee@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('6d600000-0000-4000-8000-000000000001', '5d600000-0000-4000-8000-000000000001', 'active', 'History Owner', 'employment-history-owner@test.local'),
  ('6d600000-0000-4000-8000-000000000002', '5d600000-0000-4000-8000-000000000002', 'active', 'History Branch Manager', 'employment-history-manager@test.local'),
  ('6d600000-0000-4000-8000-000000000003', '5d600000-0000-4000-8000-000000000003', 'active', 'History Employee', 'employment-history-employee@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000001', id, null from identity.roles where code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000002', id, '4d600000-0000-4000-8000-000000000002'
  from identity.roles where code = 'branch_manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d600000-0000-4000-8000-000000000003', id, '4d600000-0000-4000-8000-000000000001'
  from identity.roles where code = 'cashier';

do $$
declare
  v_rows jsonb;
  v_count integer;
  v_before jsonb;
  v_after jsonb;
begin
  if not (select relrowsecurity from pg_class where oid = 'hr.employment_change_history'::regclass)
     or has_table_privilege('authenticated', 'hr.employment_change_history', 'select')
     or has_table_privilege('authenticated', 'hr.employment_change_history', 'insert') then
    raise exception 'FAIL employment history: direct access or missing RLS';
  end if;
  if has_function_privilege('anon',
       'public.admin_hr_employment_history(uuid)', 'execute') then
    raise exception 'FAIL employment history: anon can execute the read RPC';
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5d600000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
  perform public.admin_hr_save_employment_effective(
    '6d600000-0000-4000-8000-000000000003', 'E-H-3', 'Cafe', 'Crew',
    'full_time', 'active', '2025-01-15', null, '0500000003', null, null,
    'private note must not enter this history', '2025-01-15');
  perform public.admin_hr_save_employment_effective(
    '6d600000-0000-4000-8000-000000000003', 'E-H-3', 'Operations', 'Lead',
    'full_time', 'active', '2025-01-15', null, '0500000003', null, null,
    'private note must not enter this history', '2025-07-01');
  -- An idempotent save does not create a misleading no-op history event.
  perform public.admin_hr_save_employment_effective(
    '6d600000-0000-4000-8000-000000000003', 'E-H-3', 'Operations', 'Lead',
    'full_time', 'active', '2025-01-15', null, '0500000003', null, null,
    'private note must not enter this history', '2025-07-01');
  -- Existing callers still save through the original signature and are logged
  -- with the database's current date.
  v_rows := public.admin_hr_save_employment(
    '6d600000-0000-4000-8000-000000000003', 'E-H-3', 'Support', 'Lead',
    'full_time', 'active', '2025-01-15', null, '0500000003', null, null,
    'private note must not enter this history');
  if v_rows ->> 'effective_on' is distinct from current_date::text then
    raise exception 'FAIL employment history: legacy RPC did not use current_date: %', v_rows;
  end if;
  select count(*) into v_count from hr.employment_change_history
   where staff_id = '6d600000-0000-4000-8000-000000000003';
  if v_count is distinct from 3 then
    raise exception 'FAIL employment history: expected 3 changed snapshots, got %', v_count;
  end if;
  select before_values, after_values into v_before, v_after
    from hr.employment_change_history
   where staff_id = '6d600000-0000-4000-8000-000000000003'
     and effective_on = date '2025-07-01';
  if v_before ->> 'department' is distinct from 'Cafe'
     or v_after ->> 'department' is distinct from 'Operations'
     or v_before ->> 'job_title' is distinct from 'Crew'
     or v_after ->> 'job_title' is distinct from 'Lead'
     or v_after ? 'notes'
     or v_after ? 'phone' then
    raise exception 'FAIL employment history: snapshot values or privacy differ: before %, after %', v_before, v_after;
  end if;

  begin
    perform public.admin_hr_save_employment_effective(
      '6d600000-0000-4000-8000-000000000003', 'E-H-3', 'Future', 'Future Lead',
      'full_time', 'active', '2025-01-15', null, '0500000003', null, null,
      null, current_date + 1);
    raise exception 'FAIL employment history: future effective date was applied';
  exception when invalid_parameter_value then null;
  end;

  v_rows := public.admin_hr_employment_history('6d600000-0000-4000-8000-000000000003');
  select count(*) into v_count from jsonb_array_elements(v_rows -> 'history');
  if v_count is distinct from 3
     or v_rows #>> '{history,0,actor_name}' is distinct from 'History Owner'
     or v_rows #>> '{history,0,effective_on}' is distinct from current_date::text then
    raise exception 'FAIL employment history: scoped RPC returned inconsistent events: %', v_rows;
  end if;

  -- Database triggers reject edits even if a future grant is accidentally added.
  begin
    update hr.employment_change_history
       set after_values = jsonb_set(after_values, '{department}', '"tampered"')
     where staff_id = '6d600000-0000-4000-8000-000000000003';
    raise exception 'FAIL employment history: owner update bypassed append-only guard';
  exception when object_not_in_prerequisite_state then null;
  end;
end $$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"5d600000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
do $$
begin
  begin
    perform public.admin_hr_employment_history('6d600000-0000-4000-8000-000000000003');
    raise exception 'FAIL employment history: branch manager read another branch history';
  exception when insufficient_privilege then null;
  end;
end $$;

-- A staff member can read only their own event history through the same RPC.
select set_config('request.jwt.claims',
  '{"sub":"5d600000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v jsonb; n integer;
begin
  v := public.admin_hr_employment_history('6d600000-0000-4000-8000-000000000003');
  select count(*) into n from jsonb_array_elements(v -> 'history');
  if n is distinct from 3 then
    raise exception 'FAIL employment history: self read returned %', v;
  end if;
end $$;

rollback;
