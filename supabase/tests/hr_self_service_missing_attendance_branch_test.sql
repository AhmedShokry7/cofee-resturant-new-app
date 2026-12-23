-- Missing-attendance requests must use an explicit active branch assigned to
-- the authenticated employee, reject malformed/overlapping requests, allow an
-- overnight interval, and retain exact self-scope. All fixtures roll back.
begin;

insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active, settings
) values
  ('d6100000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'SELF-MISSING-A',
   'فرع حضور أ', 'Attendance Branch A', 'isolated', true, '{}'::jsonb),
  ('d6100000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'SELF-MISSING-B',
   'فرع حضور ب', 'Attendance Branch B', 'isolated', true, '{}'::jsonb),
  ('d6100000-0000-4000-8000-000000000003',
   '00000000-0000-4000-8000-000000000001', 'SELF-MISSING-C',
   'فرع حضور ج', 'Attendance Branch C', 'isolated', true, '{}'::jsonb),
  ('d6100000-0000-4000-8000-000000000004',
   '00000000-0000-4000-8000-000000000001', 'SELF-MISSING-D',
   'فرع حضور د', 'Inactive Attendance Branch D', 'isolated', false, '{}'::jsonb);

insert into auth.users (id, email) values
  ('d6200000-0000-4000-8000-000000000001', 'self-missing-a@test.local'),
  ('d6200000-0000-4000-8000-000000000002', 'self-missing-c@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('d6300000-0000-4000-8000-000000000001',
   'd6200000-0000-4000-8000-000000000001', 'active', 'Self Missing A',
   'self-missing-a@test.local'),
  ('d6300000-0000-4000-8000-000000000002',
   'd6200000-0000-4000-8000-000000000002', 'active', 'Self Missing C',
   'self-missing-c@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select test_staff.staff_id, role.id, test_staff.branch_id
  from (values
    ('d6300000-0000-4000-8000-000000000001'::uuid,
     'd6100000-0000-4000-8000-000000000001'::uuid, 'cashier'::text),
    ('d6300000-0000-4000-8000-000000000001'::uuid,
     'd6100000-0000-4000-8000-000000000002'::uuid, 'manager'::text),
    ('d6300000-0000-4000-8000-000000000002'::uuid,
     'd6100000-0000-4000-8000-000000000003'::uuid, 'cashier'::text),
    ('d6300000-0000-4000-8000-000000000002'::uuid,
     'd6100000-0000-4000-8000-000000000004'::uuid, 'manager'::text)
  ) test_staff(staff_id, branch_id, role_code)
  join identity.roles role on role.code = test_staff.role_code;

do $catalog$
declare
  v_branches oid := to_regprocedure('public.hr_my_attendance_branches()');
  v_request oid := to_regprocedure(
    'public.hr_request_missing_attendance(uuid,timestamp with time zone,timestamp with time zone,text)'
  );
begin
  if v_branches is null or v_request is null then
    raise exception 'FAIL missing attendance: self-service RPC is missing';
  end if;
  if has_function_privilege('anon', v_branches, 'EXECUTE')
     or has_function_privilege('anon', v_request, 'EXECUTE')
     or not has_function_privilege('authenticated', v_branches, 'EXECUTE')
     or not has_function_privilege('authenticated', v_request, 'EXECUTE') then
    raise exception 'FAIL missing attendance: RPC grants differ';
  end if;
  if not coalesce((
       select p.prosecdef and p.proconfig @> array['search_path=""']
         from pg_proc p where p.oid = v_branches
     ), false)
     or not coalesce((
       select p.prosecdef and p.proconfig @> array['search_path=""']
         from pg_proc p where p.oid = v_request
     ), false) then
    raise exception 'FAIL missing attendance: RPC hardening differs';
  end if;
end
$catalog$;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d6200000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);

do $self_scope$
declare
  v_branches jsonb := public.hr_my_attendance_branches();
  v_branch_count integer;
  v_distinct_count integer;
  v_request jsonb;
begin
  select count(*), count(distinct value ->> 'id')
    into v_branch_count, v_distinct_count
    from jsonb_array_elements(v_branches);
  if jsonb_typeof(v_branches) is distinct from 'array'
     or v_branch_count is distinct from 2
     or v_distinct_count is distinct from 2
     or v_branches::text like '%Attendance Branch C%' then
    raise exception 'FAIL missing attendance: branch choices are not self-scoped: %', v_branches;
  end if;

  v_request := public.hr_request_missing_attendance(
    'd6100000-0000-4000-8000-000000000002',
    timestamptz '2026-12-20 08:00:00+00',
    timestamptz '2026-12-20 16:00:00+00',
    'Missed attendance at branch B'
  );
  if v_request ->> 'status' is distinct from 'pending'
     or v_request ->> 'staff_id' is distinct from 'd6300000-0000-4000-8000-000000000001'
     or v_request ->> 'branch_id' is distinct from 'd6100000-0000-4000-8000-000000000002'
     or v_request -> 'session_id' is distinct from 'null'::jsonb then
    raise exception 'FAIL missing attendance: selected-branch request differs: %', v_request;
  end if;
  perform set_config('test.missing_attendance_request_id', v_request ->> 'id', true);

  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000002',
      timestamptz '2026-12-20 08:00:00+00',
      timestamptz '2026-12-20 16:00:00+00',
      'Duplicate attendance request'
    );
    raise exception 'FAIL missing attendance: duplicate pending interval was accepted';
  exception when unique_violation then null;
  end;

  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000002',
      timestamptz '2026-12-20 15:00:00+00',
      timestamptz '2026-12-20 23:00:00+00',
      'Overlapping attendance request'
    );
    raise exception 'FAIL missing attendance: overlapping pending interval was accepted';
  exception when unique_violation then null;
  end;

  begin
    perform public.hr_request_missing_attendance(
      null, timestamptz '2026-12-21 08:00:00+00', null, 'Missing branch'
    );
    raise exception 'FAIL missing attendance: null branch was accepted';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000002', null, null, 'Missing clock-in'
    );
    raise exception 'FAIL missing attendance: null clock-in was accepted';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000002',
      timestamptz '2026-12-21 08:00:00+00',
      timestamptz '2026-12-21 08:00:00+00',
      'Invalid interval'
    );
    raise exception 'FAIL missing attendance: nonpositive interval was accepted';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000002',
      timestamptz '2026-12-21 08:00:00+00', null, '   '
    );
    raise exception 'FAIL missing attendance: empty reason was accepted';
  exception when invalid_parameter_value then null;
  end;

  v_request := public.hr_request_missing_attendance(
    'd6100000-0000-4000-8000-000000000002',
    timestamptz '2026-12-21 22:00:00+00',
    timestamptz '2026-12-22 06:00:00+00',
    'Overnight attendance request'
  );
  if v_request ->> 'status' is distinct from 'pending'
     or v_request ->> 'branch_id' is distinct from 'd6100000-0000-4000-8000-000000000002' then
    raise exception 'FAIL missing attendance: overnight request differs: %', v_request;
  end if;
  perform set_config('test.missing_attendance_overnight_id', v_request ->> 'id', true);

  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000003',
      timestamptz '2026-12-21 08:00:00+00', null,
      'Attempted another employee branch'
    );
    raise exception 'FAIL missing attendance: cross-employee branch was accepted';
  exception when insufficient_privilege then null;
  end;

end
$self_scope$;

reset role;
do $stored_row$
begin
  if (select count(*) from hr.attendance_corrections
       where id = current_setting('test.missing_attendance_request_id')::uuid
         and staff_id = 'd6300000-0000-4000-8000-000000000001'
         and branch_id = 'd6100000-0000-4000-8000-000000000002'
         and session_id is null and status = 'pending'
         and reason = 'Missed attendance at branch B') is distinct from 1 then
    raise exception 'FAIL missing attendance: pending self-request was not stored exactly once';
  end if;
  if (select count(*) from hr.attendance_corrections
       where staff_id = 'd6300000-0000-4000-8000-000000000001'
         and branch_id = 'd6100000-0000-4000-8000-000000000002'
         and proposed_clock_in = timestamptz '2026-12-20 08:00:00+00'
         and proposed_clock_out = timestamptz '2026-12-20 16:00:00+00'
         and status = 'pending') is distinct from 1 then
    raise exception 'FAIL missing attendance: duplicate request count differs from one';
  end if;
  if (select count(*) from hr.attendance_corrections
       where id = current_setting('test.missing_attendance_overnight_id')::uuid
         and proposed_clock_in = timestamptz '2026-12-21 22:00:00+00'
         and proposed_clock_out = timestamptz '2026-12-22 06:00:00+00'
         and status = 'pending') is distinct from 1 then
    raise exception 'FAIL missing attendance: overnight request was not stored exactly once';
  end if;
end
$stored_row$;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d6200000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',
  true
);
do $cross_employee$
declare
  v_branches jsonb := public.hr_my_attendance_branches();
begin
  if jsonb_array_length(v_branches) is distinct from 1
     or v_branches::text like '%Attendance Branch A%'
     or v_branches::text like '%Attendance Branch B%'
     or v_branches::text like '%Inactive Attendance Branch D%' then
    raise exception 'FAIL missing attendance: branch choices leaked or inactive branch was listed: %', v_branches;
  end if;
  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000004',
      timestamptz '2026-12-23 08:00:00+00', null,
      'Inactive branch request'
    );
    raise exception 'FAIL missing attendance: inactive branch was accepted';
  exception when insufficient_privilege then null;
  end;
end
$cross_employee$;

reset role;
set local role anon;
do $anonymous$
begin
  begin
    perform public.hr_my_attendance_branches();
    raise exception 'FAIL missing attendance: anon read branch choices';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.hr_request_missing_attendance(
      'd6100000-0000-4000-8000-000000000001',
      timestamptz '2026-12-20 08:00:00+00', null, 'Anonymous request'
    );
    raise exception 'FAIL missing attendance: anon submitted a request';
  exception when insufficient_privilege then null;
  end;
end
$anonymous$;

rollback;
