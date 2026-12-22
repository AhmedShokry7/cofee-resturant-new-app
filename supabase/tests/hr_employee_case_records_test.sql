-- Restricted-role, branch-scope and maker/checker contract for employee files.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('4e100000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'CASE-A', 'فرع السجل أ', 'Case Branch A', 'addr', true, '{}'::jsonb),
  ('4e200000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'CASE-B', 'فرع السجل ب', 'Case Branch B', 'addr', true, '{}'::jsonb);
insert into auth.users (id, email) values
  ('5e100000-0000-4000-8000-000000000001', 'case-maker@test.local'),
  ('5e100000-0000-4000-8000-000000000002', 'case-checker@test.local'),
  ('5e100000-0000-4000-8000-000000000003', 'case-outsider@test.local'),
  ('5e100000-0000-4000-8000-000000000004', 'case-employee@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('6e100000-0000-4000-8000-000000000001', '5e100000-0000-4000-8000-000000000001', 'active', 'Case Maker', 'case-maker@test.local'),
  ('6e100000-0000-4000-8000-000000000002', '5e100000-0000-4000-8000-000000000002', 'active', 'Case Checker', 'case-checker@test.local'),
  ('6e100000-0000-4000-8000-000000000003', '5e100000-0000-4000-8000-000000000003', 'active', 'Case Outsider', 'case-outsider@test.local'),
  ('6e100000-0000-4000-8000-000000000004', '5e100000-0000-4000-8000-000000000004', 'active', 'Case Employee', 'case-employee@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select staff_id, r.id, branch_id
  from (values
    ('6e100000-0000-4000-8000-000000000001'::uuid, '4e100000-0000-4000-8000-000000000001'::uuid),
    ('6e100000-0000-4000-8000-000000000002'::uuid, '4e100000-0000-4000-8000-000000000001'::uuid),
    ('6e100000-0000-4000-8000-000000000003'::uuid, '4e200000-0000-4000-8000-000000000002'::uuid),
    ('6e100000-0000-4000-8000-000000000004'::uuid, '4e100000-0000-4000-8000-000000000001'::uuid)
  ) x(staff_id, branch_id)
  cross join identity.roles r where r.code = 'branch_manager';

do $$
declare
  v_created jsonb;
  v_result jsonb;
  v_count integer;
begin
  if has_table_privilege('authenticated', 'hr.employee_case_records', 'select')
     or has_table_privilege('authenticated', 'hr.employee_case_records', 'insert')
     or has_function_privilege('anon', 'public.admin_hr_employee_case_records(uuid)', 'execute')
     or has_function_privilege('anon', 'public.admin_hr_create_employee_case(uuid,text,date,text,text,text)', 'execute')
     or has_function_privilege('anon', 'public.admin_hr_resolve_employee_case(uuid,text,text)', 'execute') then
    raise exception 'FAIL employee cases: direct table or anon access is granted';
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5e100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
  v_created := public.admin_hr_create_employee_case(
    '6e100000-0000-4000-8000-000000000004', 'disciplinary', date '2026-12-20',
    'Conduct review', 'Documented fact record for a branch-scoped test.',
    'Company handbook section 2');
  begin
    perform public.admin_hr_resolve_employee_case(
      (v_created ->> 'id')::uuid, 'resolved', 'Maker must not close own record');
    raise exception 'FAIL employee cases: maker closed own record';
  exception when insufficient_privilege then null;
  end;
  v_result := public.admin_hr_employee_case_records('6e100000-0000-4000-8000-000000000004');
  if v_result #>> '{records,0,created_by_name}' is distinct from 'Case Maker'
     or v_result #>> '{records,0,status}' is distinct from 'open' then
    raise exception 'FAIL employee cases: scoped list did not return the open record: %', v_result;
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5e100000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}', true);
  begin
    perform public.admin_hr_employee_case_records('6e100000-0000-4000-8000-000000000004');
    raise exception 'FAIL employee cases: foreign branch read succeeded';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.admin_hr_create_employee_case(
      '6e100000-0000-4000-8000-000000000004', 'performance', date '2026-12-20',
      'Foreign write', 'This write must be rejected.', null);
    raise exception 'FAIL employee cases: foreign branch write succeeded';
  exception when insufficient_privilege then null;
  end;
  select count(*) into v_count from hr.employee_case_records;
  if v_count is distinct from 1 then
    raise exception 'FAIL employee cases: rejected branch operations changed record count to %', v_count;
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5e100000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  v_result := public.admin_hr_resolve_employee_case(
    (v_created ->> 'id')::uuid, 'resolved', 'Independent reviewer completed the review.');
  if v_result ->> 'status' is distinct from 'resolved'
     or (select closed_by from hr.employee_case_records
          where id = (v_created ->> 'id')::uuid)
        is distinct from '6e100000-0000-4000-8000-000000000002'
     or (select count(*) from identity.audit_log
          where action in ('hr.employee.case.create', 'hr.employee.case.close')
            and entity_id = (v_created ->> 'id')::uuid) is distinct from 2 then
    raise exception 'FAIL employee cases: independent review or exact audit record failed: %', v_result;
  end if;
  begin
    delete from hr.employee_case_records where id = (v_created ->> 'id')::uuid;
    raise exception 'FAIL employee cases: immutable record was deleted';
  exception when check_violation then null;
  end;
end $$;

rollback;
