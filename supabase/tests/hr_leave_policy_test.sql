-- Sourced leave policy versions, independent approval, explicit accrual,
-- idempotent balances, and scheduled-workday charging. Fixtures roll back.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values ('4d700000-0000-4000-8000-000000000001',
        '00000000-0000-4000-8000-000000000001', 'LEAVE-POLICY',
        'فرع سياسة الإجازة', 'Leave Policy Branch', 'addr', true, '{}'::jsonb);
insert into auth.users (id, email) values
  ('5d700000-0000-4000-8000-000000000001', 'leave-policy-owner@test.local'),
  ('5d700000-0000-4000-8000-000000000002', 'leave-policy-manager@test.local'),
  ('5d700000-0000-4000-8000-000000000003', 'leave-policy-employee@test.local'),
  ('5d700000-0000-4000-8000-000000000004', 'leave-cross-year-employee@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('6d700000-0000-4000-8000-000000000001', '5d700000-0000-4000-8000-000000000001', 'active', 'Leave Policy Owner', 'leave-policy-owner@test.local'),
  ('6d700000-0000-4000-8000-000000000002', '5d700000-0000-4000-8000-000000000002', 'active', 'Leave Policy Checker', 'leave-policy-manager@test.local'),
  ('6d700000-0000-4000-8000-000000000003', '5d700000-0000-4000-8000-000000000003', 'active', 'Leave Policy Employee', 'leave-policy-employee@test.local'),
  ('6d700000-0000-4000-8000-000000000004', '5d700000-0000-4000-8000-000000000004', 'active', 'Cross Year Employee', 'leave-cross-year-employee@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d700000-0000-4000-8000-000000000001', id, null
  from identity.roles where code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d700000-0000-4000-8000-000000000002', id, null
  from identity.roles where code = 'manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d700000-0000-4000-8000-000000000003', id,
       '4d700000-0000-4000-8000-000000000001'
  from identity.roles where code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d700000-0000-4000-8000-000000000004', id,
       '4d700000-0000-4000-8000-000000000001'
  from identity.roles where code = 'cashier';

update hr.employment_records
   set hired_on = date '2026-07-01', terminated_on = date '2026-11-30',
       employment_status = 'terminated'
 where staff_id = '6d700000-0000-4000-8000-000000000003';

do $$
declare
  v_type uuid;
  v_policy jsonb;
  v_result jsonb;
  v_request jsonb;
  v_count integer;
  v_expected numeric(6,2);
begin
  select id into v_type from hr.leave_types where code = 'annual' and tracks_balance;
  if v_type is null then raise exception 'FAIL leave policy: annual balance type missing'; end if;
  if has_table_privilege('authenticated', 'hr.leave_policy_versions', 'select')
     or has_table_privilege('authenticated', 'hr.leave_accrual_runs', 'select')
     or has_function_privilege('anon', 'public.admin_hr_leave_policy_history()', 'execute')
     or has_function_privilege('anon', 'public.admin_hr_apply_leave_accrual(uuid, integer)', 'execute') then
    raise exception 'FAIL leave policy: direct table access or anon RPC access exists';
  end if;

  insert into hr.leave_balances (staff_id, leave_type_id, year, entitled_days, used_days)
  values ('6d700000-0000-4000-8000-000000000003', v_type, 2025, 8, 2);
  insert into hr.leave_balances (staff_id, leave_type_id, year, entitled_days)
  values ('6d700000-0000-4000-8000-000000000004', v_type, 2026, 10),
         ('6d700000-0000-4000-8000-000000000004', v_type, 2027, 10);

  perform set_config('request.jwt.claims',
    '{"sub":"5d700000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
  perform public.admin_hr_save_schedule_work_hour_policy(
    'daily', 'HR schedule fixture baseline', date '2020-01-01');
  v_policy := public.admin_hr_save_leave_policy_draft(
    null, v_type, date '2026-01-01', date '2026-12-31', 24,
    'service_day_prorated', 3, 'published_workdays',
    'Company Leave Policy 2026 section 4', 'fixture-backed source');
  if (v_policy ->> 'version')::integer is distinct from 1
     or v_policy ->> 'status' is distinct from 'draft' then
    raise exception 'FAIL leave policy: draft version was not recorded: %', v_policy;
  end if;
  begin
    perform public.admin_hr_save_leave_policy_draft(
      null, v_type, date '2026-01-01', null, 24,
      null, 3, 'published_workdays', 'Company source', null);
    raise exception 'FAIL leave policy: a NULL accrual method was accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.admin_hr_save_leave_policy_draft(
      null, v_type, date '2026-01-01', null, 24,
      'service_day_prorated', 3, null, 'Company source', null);
    raise exception 'FAIL leave policy: a NULL day-count basis was accepted';
  exception when sqlstate '22023' then null;
  end;
  begin
    perform public.admin_hr_approve_leave_policy((v_policy ->> 'id')::uuid);
    raise exception 'FAIL leave policy: preparer approved own version';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claims',
    '{"sub":"5d700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  v_result := public.admin_hr_approve_leave_policy((v_policy ->> 'id')::uuid);
  if v_result ->> 'status' is distinct from 'approved'
     or v_result ->> 'approved_by' is distinct from '6d700000-0000-4000-8000-000000000002' then
    raise exception 'FAIL leave policy: independent checker did not approve: %', v_result;
  end if;
  v_result := public.admin_hr_apply_leave_accrual(v_type, 2026);
  v_expected := round(24 * (date '2026-11-30' - date '2026-07-01' + 1)::numeric / 365, 2) + 3;
  if (v_result ->> 'applied_count')::integer is distinct from 1
     or (v_result ->> 'skipped_existing_balance_count')::integer is distinct from 0 then
    raise exception 'FAIL leave policy: one eligible employee should accrue once: %', v_result;
  end if;
  if (select entitled_days from hr.leave_balances
       where staff_id = '6d700000-0000-4000-8000-000000000003'
         and leave_type_id = v_type and year = 2026) is distinct from v_expected then
    raise exception 'FAIL leave policy: service-day accrual and capped carryover differ; expected %, got %',
      v_expected, (select entitled_days from hr.leave_balances
        where staff_id = '6d700000-0000-4000-8000-000000000003'
          and leave_type_id = v_type and year = 2026);
  end if;
  v_result := public.admin_hr_apply_leave_accrual(v_type, 2026);
  if (v_result ->> 'applied_count')::integer is distinct from 0
     or (v_result ->> 'skipped_existing_balance_count')::integer is distinct from 1
     or (select count(*) from hr.leave_accrual_runs
          where staff_id = '6d700000-0000-4000-8000-000000000003'
            and leave_type_id = v_type and year = 2026) is distinct from 1 then
    raise exception 'FAIL leave policy: repeating accrual changed an existing balance: %', v_result;
  end if;

  insert into hr.work_schedules (
    staff_id, branch_id, scheduled_start, scheduled_end, break_minutes, status, created_by
  ) values
    ('6d700000-0000-4000-8000-000000000003', '4d700000-0000-4000-8000-000000000001',
     timestamptz '2026-11-02 09:00:00+03', timestamptz '2026-11-02 17:00:00+03', 30, 'published',
     '6d700000-0000-4000-8000-000000000002'),
    ('6d700000-0000-4000-8000-000000000003', '4d700000-0000-4000-8000-000000000001',
     timestamptz '2026-11-04 09:00:00+03', timestamptz '2026-11-04 17:00:00+03', 30, 'published',
     '6d700000-0000-4000-8000-000000000002'),
    ('6d700000-0000-4000-8000-000000000004', '4d700000-0000-4000-8000-000000000001',
     timestamptz '2026-12-31 09:00:00+03', timestamptz '2026-12-31 17:00:00+03', 30, 'published',
     '6d700000-0000-4000-8000-000000000002');

  perform set_config('request.jwt.claims',
    '{"sub":"5d700000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}', true);
  v_request := public.hr_request_leave(
    v_type, date '2026-11-02', date '2026-11-04', 'Scheduled shifts only', null);
  if (v_request ->> 'days')::integer is distinct from 2 then
    raise exception 'FAIL leave policy: published-workday counting expected 2 days, got %', v_request;
  end if;
  v_result := public.admin_hr_leave_requests(null, '6d700000-0000-4000-8000-000000000003');
  if jsonb_array_length(v_result) is distinct from 1
     or (v_result #>> '{0,days}')::integer is distinct from 2 then
    raise exception 'FAIL leave policy: request list did not match the charge snapshot: %', v_result;
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"5d700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  perform public.admin_hr_review_leave((v_request ->> 'id')::uuid, true, 'Approved in policy fixture');
  if (select used_days from hr.leave_balances
       where staff_id = '6d700000-0000-4000-8000-000000000003'
         and leave_type_id = v_type and year = 2026) is distinct from 2 then
    raise exception 'FAIL leave policy: approval did not debit exactly two scheduled days';
  end if;
  perform set_config('request.jwt.claims',
    '{"sub":"5d700000-0000-4000-8000-000000000004","role":"authenticated","aud":"authenticated"}', true);
  v_request := public.hr_request_leave(
    v_type, date '2026-12-31', date '2027-01-02', 'Cross-year balance check', null);
  if (v_request -> 'days_by_year') is distinct from '{"2026": 1, "2027": 2}'::jsonb
     or (v_request ->> 'days')::integer is distinct from 3 then
    raise exception 'FAIL leave policy: cross-year charge snapshot is wrong: %', v_request;
  end if;
  v_result := public.admin_hr_leave_requests(null, '6d700000-0000-4000-8000-000000000004');
  if jsonb_array_length(v_result) is distinct from 1
     or v_result #> '{0,days_by_year}' is distinct from '{"2026": 1, "2027": 2}'::jsonb
     or (select count(*) from jsonb_each(v_result #> '{0,balances_by_year}'))
          is distinct from 2 then
    raise exception 'FAIL leave policy: cross-year request list omitted exact balance years: %', v_result;
  end if;
  perform set_config('request.jwt.claims',
    '{"sub":"5d700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  v_result := public.admin_hr_review_leave(
    (v_request ->> 'id')::uuid, true, 'Approve cross-year fixture');
  if (v_result -> 'days_by_year') is distinct from '{"2026": 1, "2027": 2}'::jsonb
     or (select used_days from hr.leave_balances
          where staff_id = '6d700000-0000-4000-8000-000000000004'
            and leave_type_id = v_type and year = 2026) is distinct from 1
     or (select used_days from hr.leave_balances
          where staff_id = '6d700000-0000-4000-8000-000000000004'
            and leave_type_id = v_type and year = 2027) is distinct from 2 then
    raise exception 'FAIL leave policy: cross-year approval did not debit each year: %', v_result;
  end if;
  perform public.hr_cancel_leave_request((v_request ->> 'id')::uuid,
    'Refund cross-year fixture');
  if (select used_days from hr.leave_balances
       where staff_id = '6d700000-0000-4000-8000-000000000004'
         and leave_type_id = v_type and year = 2026) is distinct from 0
     or (select used_days from hr.leave_balances
       where staff_id = '6d700000-0000-4000-8000-000000000004'
         and leave_type_id = v_type and year = 2027) is distinct from 0 then
    raise exception 'FAIL leave policy: cross-year cancellation did not refund both years';
  end if;
  v_result := public.admin_hr_leave_policy_history();
  if v_result #>> '{policies,0,prepared_by_name}' is distinct from 'Leave Policy Owner'
     or v_result #>> '{policies,0,approved_by_name}' is distinct from 'Leave Policy Checker' then
    raise exception 'FAIL leave policy: history did not preserve readable makers/checkers: %', v_result;
  end if;
end $$;

rollback;
