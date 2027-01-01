-- hr_payroll_workflow_test.sql
-- Behaviour test for 242_hr_payroll_workflow.sql: the professional payroll
-- workflow (preview → versioned generation → guarded approval → payment →
-- closed period) on top of 212 + Phase 1/2/3 (213..217, 240, 241).
--
-- DISCIPLINE: one transaction, every fixture destroyed by the final rollback.
--
-- EXPECTED REPORT ON A PASS
--   verdict = 'reached the end: no assertion failed',
--   preview_employee = 1, preview_net_100 = 100, version_regen = 'hr-2',
--   empty_approve_refused = true, close_before_paid_refused = true,
--   closed_correction_refused = true, adjustment_claim_guard = true.

begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('4d300000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'PW-B1', 'فرع سير الرواتب', 'Payroll Workflow Branch', 'addr1', true, '{}'::jsonb);

insert into auth.users (id, email)
values
  ('5d300000-0000-4000-8000-000000000001', 'pw-owner@test.local'),
  ('5d300000-0000-4000-8000-000000000002', 'pw-emp@test.local'),
  ('5d300000-0000-4000-8000-000000000003', 'pw-ghost@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('6d300000-0000-4000-8000-000000000001', '5d300000-0000-4000-8000-000000000001', 'active', 'PW Owner', 'pw-owner@test.local'),
  ('6d300000-0000-4000-8000-000000000002', '5d300000-0000-4000-8000-000000000002', 'active', 'PW Emp',   'pw-emp@test.local'),
  ('6d300000-0000-4000-8000-000000000003', '5d300000-0000-4000-8000-000000000003', 'active', 'PW Ghost', 'pw-ghost@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d300000-0000-4000-8000-000000000001', r.id, null from identity.roles r where r.code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d300000-0000-4000-8000-000000000002', r.id, '4d300000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d300000-0000-4000-8000-000000000003', r.id, '4d300000-0000-4000-8000-000000000001' from identity.roles r where r.code = 'cashier';

insert into hr.employment_records (staff_id, hired_on)
values
  ('6d300000-0000-4000-8000-000000000002', '2026-01-01'),
  ('6d300000-0000-4000-8000-000000000003', '2026-01-01')
on conflict (staff_id) do update set hired_on = excluded.hired_on;

select set_config('request.jwt.claims',
  '{"sub":"5d300000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
select public.admin_hr_save_schedule_work_hour_policy(
  'daily', 'HR schedule fixture baseline', '2020-01-01');

select public.admin_hr_set_compensation(
  '6d300000-0000-4000-8000-000000000002', 6000, 500, 0, 0, '2026-01-01', 'راتب');
insert into hr.employee_documents (
  id, staff_id, document_key, version_no, title, file_name, content_type,
  size_bytes, storage_path, uploaded_by
) values (
  '7d300000-0000-4000-8000-000000000001',
  '6d300000-0000-4000-8000-000000000002',
  'deduction_consent', 1, 'Signed deduction consent', 'consent.pdf',
  'application/pdf', 128, 'payroll-workflow/consent.pdf',
  '6d300000-0000-4000-8000-000000000001'
);
-- Ghost has employment but no compensation: the preview must name him.

-- A published past shift with no clock-in: one absence day at 100.
select public.admin_hr_save_schedule(
  '6d300000-0000-4000-8000-000000000002', '4d300000-0000-4000-8000-000000000001',
  '2026-11-03T08:00:00Z', '2026-11-03T16:00:00Z', 30, 'published', 'وردية');
select public.admin_hr_update_settings(p_absence_day_rate := 100);

-- ---------------------------------------------------------------------------
-- 1) The preview reads the period before anything is written.
-- ---------------------------------------------------------------------------
do $$
declare v jsonb; e jsonb;
begin
  v := public.admin_hr_preview_payroll(2026, 11);
  if (v ->> 'run') is not null then
    raise exception 'FAIL 1: the preview invented a run';
  end if;
  -- The live database may already hold a real previous month; only its shape
  -- is contract, not its absence.
  if (v -> 'previous_month') is not null
     and (v -> 'previous_month' ->> 'status') not in ('approved','paid') then
    raise exception 'FAIL 1b: the previous month block is %', v -> 'previous_month';
  end if;
  if jsonb_array_length(v -> 'employees') is distinct from 1 then
    raise exception 'FAIL 1c: the preview lists % employees', jsonb_array_length(v -> 'employees');
  end if;
  e := v -> 'employees' -> 0;
  if (e ->> 'net_preview')::numeric is distinct from 6400::numeric
     or (e ->> 'attendance_deduction')::numeric is distinct from 100::numeric
     or (e ->> 'absence_days')::int is distinct from 1 then
    raise exception 'FAIL 1d: the preview row is %', e;
  end if;
  -- the live brand may hold real staff without compensations: assert by
  -- membership, not by length
  if not exists (
    select 1 from jsonb_array_elements(v -> 'missing_data')
     where value ->> 'staff_id' = '6d300000-0000-4000-8000-000000000003'
  ) then
    raise exception 'FAIL 1e: the ghost employee is missing from missing_data';
  end if;
  perform set_config('test.preview_employee', '1', true);
  perform set_config('test.preview_net_100',
    ((e -> 'lines') is not null)::text, true);
end $$;

-- ---------------------------------------------------------------------------
-- 2) Generation stamps a real version; regeneration bumps it.
-- ---------------------------------------------------------------------------
do $$
declare v jsonb;
begin
  v := public.admin_hr_generate_payroll(2026, 11, 'توليد أول');
  if (v ->> 'statement_count')::int is distinct from 1 then
    raise exception 'FAIL 2: the run holds % statements', v ->> 'statement_count';
  end if;
  perform set_config('test.run', v ->> 'run_id', true);
end $$;

do $$
declare v numeric; sv text;
begin
  select calculation_version into sv from hr.payroll_statements
   where run_id = current_setting('test.run')::uuid;
  if sv is distinct from 'hr-1' then
    raise exception 'FAIL 2b: the first generation is %', sv;
  end if;
  select calc_seq into v from hr.payroll_runs
   where id = current_setting('test.run')::uuid;
  if v is distinct from 1 then
    raise exception 'FAIL 2c: calc_seq = % after the first generation', v;
  end if;
end $$;

select public.admin_hr_generate_payroll(2026, 11, 'توليد ثانٍ');
do $$
declare v numeric; sv text;
begin
  select calculation_version into sv from hr.payroll_statements
   where run_id = current_setting('test.run')::uuid;
  if sv is distinct from 'hr-2' then
    raise exception 'FAIL 2d: the regenerated version is %', sv;
  end if;
  select calc_seq into v from hr.payroll_runs
   where id = current_setting('test.run')::uuid;
  if v is distinct from 2 then
    raise exception 'FAIL 2e: calc_seq = % after regeneration', v;
  end if;
  perform set_config('test.version_regen', sv, true);
end $$;

-- ---------------------------------------------------------------------------
-- 3) The preview mirrors the stored run and compares with the previous month.
-- ---------------------------------------------------------------------------
do $$
declare v jsonb;
begin
  v := public.admin_hr_preview_payroll(2026, 11);
  if (v -> 'run' ->> 'status') is distinct from 'calculated'
     or (v -> 'run' ->> 'calc_seq')::int is distinct from 2 then
    raise exception 'FAIL 3: the preview run block is %', v -> 'run';
  end if;
  -- (the previous-month block stays shape-checked only: real history may exist)
end $$;

-- ---------------------------------------------------------------------------
-- 4) Approve refuses an empty run, then the real run flows to paid.
-- ---------------------------------------------------------------------------
do $$
declare v jsonb; empty_run uuid;
begin
  -- October predates the compensation (effective 2026-01-01 covers it) — use a
  -- period where the only employee has no covering compensation: the ghost
  -- month trick does not apply, so manufacture an empty run by generating a
  -- future... not possible. Instead: generate a run for an employee-free brand
  -- by temporarily terminating the only compensated employee? Heavy. The empty
  -- run is produced by 2026-08: the compensation covers it too. So build the
  -- empty case via a fresh staff whose comp starts after the period end.
  perform public.admin_hr_set_compensation(
    '6d300000-0000-4000-8000-000000000003'::uuid, 4000, 0, 0, 0, '2026-12-01'::date, 'متأخر');
  v := public.admin_hr_generate_payroll(2026, 11, 'إعادة مع الغياب المفقود');
  -- the ghost still lacks a covering compensation for November (2026-12-01)
  if (v ->> 'statement_count')::int is distinct from 1 then
    raise exception 'FAIL 4 setup: unexpected statement count %', v ->> 'statement_count';
  end if;
end $$;

-- The empty-run guard: craft a run with zero statements by generating for a
-- month whose staff all lack covering compensation — 2026-07 for the ghost
-- (comp starts 2026-12-01) while Emp's comp covers it... to make the run empty
-- the owner can suspend Emp? Simpler: a run where nobody has compensation:
-- generate 2026-07 AFTER temporarily marking the only compensation as starting
-- later is invasive. The guard is exercised through the ghost brand trick:
-- generate a period before both compensations: 2025-12.
do $$
declare v jsonb; r uuid;
begin
  v := public.admin_hr_generate_payroll(2025, 12, 'شهر فارغ');
  if (v ->> 'statement_count')::int is distinct from 0 then
    raise exception 'FAIL 4 setup: the empty month produced % statements', v ->> 'statement_count';
  end if;
  perform set_config('test.empty_run', v ->> 'run_id', true);
  begin
    perform public.admin_hr_approve_payroll(current_setting('test.empty_run')::uuid, 'موافقة فارغة');
    raise exception 'FAIL 4: an empty run was approved';
  exception
    when others then
      if sqlstate IS DISTINCT FROM '23514' then raise; end if;
      if sqlerrm not like '%no statements; nothing to approve%' then raise; end if;
  end;
  perform set_config('test.empty_approve_refused', 'true', true);
end $$;

select public.admin_hr_record_payroll_attendance_review(
  2026, 11, 'Reviewed the monthly attendance snapshot for payroll.');
select public.admin_hr_approve_payroll(current_setting('test.run')::uuid, 'اعتماد');
select public.admin_hr_pay_payroll(current_setting('test.run')::uuid, 'صرف');

-- ---------------------------------------------------------------------------
-- 5) Close: refused before paid (shown on an empty run), then seals November.
-- ---------------------------------------------------------------------------
do $$
begin
  begin
    perform public.admin_hr_close_payroll_period(
      current_setting('test.empty_run')::uuid, 'إغلاق غير مدفوعة');
    raise exception 'FAIL 5: an unpaid run was closed';
  exception
    when others then
      if sqlstate IS DISTINCT FROM '23514' then raise; end if;
      if sqlerrm not like '%only a paid run can be closed%' then raise; end if;
  end;
  perform set_config('test.close_before_paid_refused', 'true', true);
end $$;

select public.admin_hr_close_payroll_period(current_setting('test.run')::uuid, 'إقفال نوفمبر');
do $$
declare v jsonb;
begin
  v := public.admin_hr_payroll_run(current_setting('test.run')::uuid);
  if (v ->> 'closed_at') is null then
    raise exception 'FAIL 5b: the closed flag did not land';
  end if;
  perform set_config('test.closed_correction_refused', 'false', true);
end $$;

-- A correction on a closed period is refused (kind/amount valid otherwise).
do $$
begin
  begin
    perform public.admin_hr_payroll_correction(
      (select id::uuid from hr.payroll_statements
        where run_id = current_setting('test.run')::uuid limit 1),
      'allowance', 10::numeric, 'تصحيح بعد الإقفال', null);
    raise exception 'FAIL 5c: a correction slipped into a closed period';
  exception
    when others then
      if sqlstate IS DISTINCT FROM '23514' then raise; end if;
      if sqlerrm not like '%payroll period is already closed%' then raise; end if;
  end;
  perform set_config('test.closed_correction_refused', 'true', true);
end $$;

-- ---------------------------------------------------------------------------
-- 6) The preview flags a deferred adjustment and names it.
-- ---------------------------------------------------------------------------
select public.admin_hr_create_adjustment(
  '6d300000-0000-4000-8000-000000000002', 'bonus', 200, 'مكافأة متأخرة', '2026-10-01', null);
do $$
declare v jsonb;
begin
  perform public.admin_hr_review_adjustment(
    (select id::uuid from hr.adjustments where reason = 'مكافأة متأخرة')::uuid, true, 'اعتماد متأخر');
exception
  when others then
    if sqlstate IS DISTINCT FROM '42501' then raise; end if;
    raise exception 'FAIL 6 setup: the owner must be able to review; got %', sqlerrm;
end $$;

do $$
declare v jsonb; d jsonb;
begin
  -- (November is the started month; the October-dated bonus shows up as
  --  deferred there, exactly as the D2 window promises.)
  v := public.admin_hr_preview_payroll(2026, 11);
  if jsonb_array_length(v -> 'adjustments_due') is distinct from 1 then
    raise exception 'FAIL 6: November preview lost the deferred adjustment';
  end if;
  d := v -> 'adjustments_due' -> 0;
  if (d ->> 'deferred') is distinct from 'true' then
    raise exception 'FAIL 6b: the due adjustment is not flagged deferred';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 7) An accepted deduction is claimed once and appears in its statement.
-- ---------------------------------------------------------------------------
insert into auth.users (id, email)
values
  ('5d300000-0000-4000-8000-000000000004', 'pw-mid-hire@test.local'),
  ('5d300000-0000-4000-8000-000000000005', 'pw-terminated@test.local'),
  ('5d300000-0000-4000-8000-000000000006', 'pw-salary-change@test.local'),
  ('5d300000-0000-4000-8000-000000000007', 'pw-before-period@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('6d300000-0000-4000-8000-000000000004', '5d300000-0000-4000-8000-000000000004', 'active', 'PW Mid Hire', 'pw-mid-hire@test.local'),
  ('6d300000-0000-4000-8000-000000000005', '5d300000-0000-4000-8000-000000000005', 'suspended', 'PW Terminated', 'pw-terminated@test.local'),
  ('6d300000-0000-4000-8000-000000000006', '5d300000-0000-4000-8000-000000000006', 'active', 'PW Salary Change', 'pw-salary-change@test.local'),
  ('6d300000-0000-4000-8000-000000000007', '5d300000-0000-4000-8000-000000000007', 'suspended', 'PW Before Period', 'pw-before-period@test.local');

insert into hr.employment_records (
  staff_id, hired_on, terminated_on, employment_status
) values
  ('6d300000-0000-4000-8000-000000000004', '2026-12-16', null, 'active'),
  ('6d300000-0000-4000-8000-000000000005', '2026-01-01', '2026-12-15', 'terminated'),
  ('6d300000-0000-4000-8000-000000000006', '2026-01-01', null, 'active'),
  ('6d300000-0000-4000-8000-000000000007', null, '2026-11-30', 'terminated')
on conflict (staff_id) do update set
  hired_on = excluded.hired_on,
  terminated_on = excluded.terminated_on,
  employment_status = excluded.employment_status;

do $$
declare
  v_preview jsonb;
  v_count integer;
begin
  v_preview := public.admin_hr_preview_payroll(2026, 12);
  select count(*) into v_count
    from jsonb_array_elements(v_preview -> 'missing_data') row_data
   where row_data ->> 'staff_id' in (
     '6d300000-0000-4000-8000-000000000004',
     '6d300000-0000-4000-8000-000000000005',
     '6d300000-0000-4000-8000-000000000006');
  if v_count is distinct from 3 then
    raise exception 'FAIL 7 employment: current staff status hid an employee with service days: %',
      v_preview -> 'missing_data';
  end if;
  if exists (
    select 1 from jsonb_array_elements(v_preview -> 'missing_data') row_data
     where row_data ->> 'staff_id' = '6d300000-0000-4000-8000-000000000007'
  ) then
    raise exception 'FAIL 7 employment: a terminated record with no service days was reported';
  end if;
end $$;

insert into hr.compensations (
  staff_id, basic_salary, effective_from, effective_to
) values
  ('6d300000-0000-4000-8000-000000000004', 3000, '2026-12-16', null),
  ('6d300000-0000-4000-8000-000000000005', 3100, '2026-01-01', null),
  ('6d300000-0000-4000-8000-000000000006', 6500, '2026-01-01', '2026-12-15'),
  ('6d300000-0000-4000-8000-000000000006', 7000, '2026-12-16', null);

do $$
declare
  v_hire jsonb;
  v_termination jsonb;
  v_salary_change jsonb;
  v_previous_period jsonb;
  v_no_service jsonb;
begin
  v_hire := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000004', '2026-12-01', '2026-12-31',
    '2026-12-16', null, null);
  if v_hire ->> 'status' is distinct from 'proration_policy_required' then
    raise exception 'FAIL 7a: a mid-month hire did not require an approved policy: %', v_hire;
  end if;
  v_hire := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000004', '2026-12-01', '2026-12-31',
    '2026-12-16', null, 'calendar_days');
  if (v_hire ->> 'gross')::numeric is distinct from 1548.39::numeric then
    raise exception 'FAIL 7a: calendar-day hire proration was %', v_hire;
  end if;
  v_hire := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000004', '2026-12-01', '2026-12-31',
    '2026-12-16', null, 'fixed_30');
  if (v_hire ->> 'gross')::numeric is distinct from 1600::numeric then
    raise exception 'FAIL 7a: fixed-30 hire proration was %', v_hire;
  end if;

  v_termination := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000005', '2026-12-01', '2026-12-31',
    '2026-01-01', '2026-12-15', null);
  if v_termination ->> 'status' is distinct from 'proration_policy_required' then
    raise exception 'FAIL 7b: the terminated employee was not period-eligible: %', v_termination;
  end if;
  v_termination := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000005', '2026-12-01', '2026-12-31',
    '2026-01-01', '2026-12-15', 'calendar_days');
  if (v_termination ->> 'gross')::numeric is distinct from 1500::numeric then
    raise exception 'FAIL 7b: termination-day proration was %', v_termination;
  end if;

  v_salary_change := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000006', '2026-12-01', '2026-12-31',
    '2026-01-01', null, null);
  if v_salary_change ->> 'status' is distinct from 'proration_policy_required' then
    raise exception 'FAIL 7c: a mid-period compensation change did not require policy: %', v_salary_change;
  end if;
  v_salary_change := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000006', '2026-12-01', '2026-12-31',
    '2026-01-01', null, 'calendar_days');
  if (v_salary_change ->> 'gross')::numeric is distinct from 6758.06::numeric then
    raise exception 'FAIL 7c: effective-dated compensation segments were %', v_salary_change;
  end if;
  v_previous_period := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000006', '2026-11-01', '2026-11-30',
    '2026-01-01', null, null);
  if (v_previous_period ->> 'gross')::numeric is distinct from 6500::numeric then
    raise exception 'FAIL 7c: the previous period selected a future salary: %', v_previous_period;
  end if;
  v_no_service := hr.payroll_period_compensation(
    '6d300000-0000-4000-8000-000000000004', '2026-11-01', '2026-11-30',
    '2026-12-16', null, null);
  if v_no_service ->> 'status' is distinct from 'not_employed' then
    raise exception 'FAIL 7a: a future hire was eligible in the previous period: %', v_no_service;
  end if;
end $$;

-- An approved, rollback-only policy exercises the real preview and generator
-- paths for hire, termination, and mid-period compensation segments.
insert into hr.payroll_proration_policy_versions (
  version, effective_from, effective_to, proration_method, source_reference,
  note, status, prepared_by, approved_by, approved_at
) values (
  1, '2026-12-01', '2026-12-31', 'calendar_days',
  'TEST-ONLY: rollback-contained HR policy fixture',
  'Integration fixture; transaction rolls back', 'approved',
  '6d300000-0000-4000-8000-000000000001',
  '6d300000-0000-4000-8000-000000000002', now()
);

-- Draft policies are not applied. Approval must come from a different actor.
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d300000-0000-4000-8000-000000000002', r.id, null
  from identity.roles r where r.code = 'manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '6d300000-0000-4000-8000-000000000003', r.id,
       '4d300000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'manager';

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"5d300000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_policy jsonb;
  v_policy_id uuid;
  v_history jsonb;
  v_approved_history jsonb;
  v_next_month date := (date_trunc('month', current_date) + interval '1 month')::date;
begin
  if not exists (
    select 1
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'hr'
       and c.relname = 'payroll_proration_policy_versions'
       and c.relrowsecurity
  ) then
    raise exception 'FAIL 7d: payroll policy version table has row security disabled';
  end if;
  if has_table_privilege(
       'authenticated',
       (select c.oid from pg_class c join pg_namespace n on n.oid = c.relnamespace
         where n.nspname = 'hr'
           and c.relname = 'payroll_proration_policy_versions'),
       'select') then
    raise exception 'FAIL 7d: authenticated can read policy versions directly';
  end if;
  begin
    perform 1 from hr.payroll_proration_policy_versions limit 1;
    raise exception 'FAIL 7d: authenticated directly selected policy versions';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claims',
    '{"sub":"5d300000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}', true);
  if not identity.has_permission('hr.settings.manage')
     or identity.manages_all_branches() then
    raise exception 'FAIL 7d: restricted manager fixture has wrong permission scope';
  end if;
  begin
    perform public.admin_hr_save_payroll_proration_draft(
      null, v_next_month, null, 'calendar_days',
      'TEST-ONLY: restricted scope fixture', null);
    raise exception 'FAIL 7d: branch-scoped manager prepared a global payroll policy';
  exception when others then
    if sqlstate IS DISTINCT FROM '42501' or sqlerrm not like '%all-branch scope%' then raise; end if;
  end;
  begin
    perform public.admin_hr_payroll_proration_policies();
    raise exception 'FAIL 7d: branch-scoped manager read global payroll policy history';
  exception when others then
    if sqlstate IS DISTINCT FROM '42501' or sqlerrm not like '%all-branch scope%' then raise; end if;
  end;

  perform set_config('request.jwt.claims',
    '{"sub":"5d300000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
  v_policy := public.admin_hr_save_payroll_proration_draft(
    null, v_next_month, null, 'calendar_days',
    'TEST-ONLY: internal proration policy fixture', 'Rollback-only acceptance fixture');
  v_policy_id := (v_policy -> 'policy' ->> 'id')::uuid;
  if v_policy -> 'policy' ->> 'status' is distinct from 'draft' then
    raise exception 'FAIL 7d: the policy was activated during draft save';
  end if;
  begin
    perform public.admin_hr_approve_payroll_proration_policy(v_policy_id);
    raise exception 'FAIL 7d: the policy preparer approved their own policy';
  exception
    when others then
      if sqlstate IS DISTINCT FROM '42501' or sqlerrm not like '%preparer cannot approve%' then raise; end if;
  end;

  perform set_config('request.jwt.claims',
    '{"sub":"5d300000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  v_policy := public.admin_hr_approve_payroll_proration_policy(v_policy_id);
  if v_policy -> 'policy' ->> 'status' is distinct from 'approved' then
    raise exception 'FAIL 7d: the second authorized actor could not approve the policy';
  end if;
  v_history := public.admin_hr_payroll_proration_policies();
  if jsonb_array_length(v_history -> 'policies') is distinct from 2 then
    raise exception 'FAIL 7d: the versioned policy history is %', v_history;
  end if;
  select value into v_approved_history
    from jsonb_array_elements(v_history -> 'policies') as history_item(value)
   where value ->> 'status' = 'approved'
   limit 1;
  if v_approved_history ->> 'prepared_by_name' is distinct from 'PW Owner'
     or v_approved_history ->> 'approved_by_name' is distinct from 'PW Emp' then
    raise exception 'FAIL 7d: policy history omitted readable maker/checker names: %',
      v_approved_history;
  end if;
end $$;
reset role;
select set_config('request.jwt.claims',
  '{"sub":"5d300000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v_preview jsonb;
  v_gross numeric;
  v_count integer;
begin
  v_preview := public.admin_hr_preview_payroll(2026, 12);
  select count(*) into v_count
    from jsonb_array_elements(v_preview -> 'employees') employee
   where employee ->> 'staff_id' in (
     '6d300000-0000-4000-8000-000000000004',
     '6d300000-0000-4000-8000-000000000005',
     '6d300000-0000-4000-8000-000000000006');
  if v_count is distinct from 3 then
    raise exception 'FAIL 7e: the approved period policy did not make all service-period employees calculable: %',
      v_preview -> 'missing_data';
  end if;
  select (employee ->> 'gross')::numeric into v_gross
    from jsonb_array_elements(v_preview -> 'employees') employee
   where employee ->> 'staff_id' = '6d300000-0000-4000-8000-000000000004';
  if v_gross is distinct from 1548.39::numeric then
    raise exception 'FAIL 7e: preview hire gross is %', v_gross;
  end if;
  select (employee ->> 'gross')::numeric into v_gross
    from jsonb_array_elements(v_preview -> 'employees') employee
   where employee ->> 'staff_id' = '6d300000-0000-4000-8000-000000000005';
  if v_gross is distinct from 1500::numeric then
    raise exception 'FAIL 7e: preview terminated-employee gross is %', v_gross;
  end if;
  select (employee ->> 'gross')::numeric into v_gross
    from jsonb_array_elements(v_preview -> 'employees') employee
   where employee ->> 'staff_id' = '6d300000-0000-4000-8000-000000000006';
  if v_gross is distinct from 6758.06::numeric then
    raise exception 'FAIL 7e: preview effective-dated salary gross is %', v_gross;
  end if;
end $$;

select public.admin_hr_create_adjustment_with_consent(
  '6d300000-0000-4000-8000-000000000002',
  'deduction', 3000, 'خصم ضمن صافي الراتب المتاح', '2026-12-01', null,
  '7d300000-0000-4000-8000-000000000001');
select public.admin_hr_create_adjustment_with_consent(
  '6d300000-0000-4000-8000-000000000002',
  'deduction', 7000, 'خصم يتجاوز صافي الراتب المتاح', '2026-12-02', null,
  '7d300000-0000-4000-8000-000000000001');
do $$
declare
  v_adjustment_id uuid;
  v_oversized_adjustment_id uuid;
  v_bonus_id uuid;
  v_preview jsonb;
  v_preview_employee jsonb;
  v_run jsonb;
  v_run_id uuid;
  v_statement_id uuid;
  v_gross numeric(12,2);
  v_additions numeric(12,2);
  v_deductions numeric(12,2);
  v_net numeric(12,2);
begin
  select id into v_adjustment_id from hr.adjustments
   where reason = 'خصم ضمن صافي الراتب المتاح';
  perform public.admin_hr_review_adjustment(v_adjustment_id, true, 'اعتماد الخصم');
  select id into v_oversized_adjustment_id from hr.adjustments
   where reason = 'خصم يتجاوز صافي الراتب المتاح';
  perform public.admin_hr_review_adjustment(
    v_oversized_adjustment_id, true, 'اعتماد للمراجعة');
  select id into v_bonus_id from hr.adjustments
   where reason = 'مكافأة متأخرة';

  v_preview := public.admin_hr_preview_payroll(2026, 12);
  select value into v_preview_employee
    from jsonb_array_elements(v_preview -> 'employees')
   where value ->> 'staff_id' = '6d300000-0000-4000-8000-000000000002';
  if (v_preview_employee ->> 'gross')::numeric is distinct from 6500::numeric
     or (v_preview_employee ->> 'additions_total')::numeric is distinct from 200::numeric
     or (v_preview_employee ->> 'other_deductions')::numeric is distinct from 3000::numeric
     or (v_preview_employee ->> 'net_preview')::numeric is distinct from 3700::numeric then
    raise exception 'FAIL 7 preview: expected gross/additions/deductions/net 6500/200/3000/3700; got %/%/%/%',
      v_preview_employee ->> 'gross',
      v_preview_employee ->> 'additions_total',
      v_preview_employee ->> 'other_deductions',
      v_preview_employee ->> 'net_preview';
  end if;

  v_run := public.admin_hr_generate_payroll(2026, 12, 'اختبار حجز الخصم');
  v_run_id := (v_run ->> 'run_id')::uuid;
  select id, gross, additions_total, deductions_total, net
    into v_statement_id, v_gross, v_additions, v_deductions, v_net
    from hr.payroll_statements
   where run_id = v_run_id
     and staff_id = '6d300000-0000-4000-8000-000000000002';

  if v_gross is distinct from 6700::numeric
     or v_additions is distinct from 200::numeric
     or v_deductions is distinct from 3000::numeric
     or v_net is distinct from 3700::numeric then
    raise exception 'FAIL 7: expected gross/additions/deductions/net 6700/200/3000/3700; got %/%/%/%',
      v_gross, v_additions, v_deductions, v_net;
  end if;
  if (select count(*) from hr.payroll_statements
       where run_id = v_run_id
         and staff_id in (
           '6d300000-0000-4000-8000-000000000004',
           '6d300000-0000-4000-8000-000000000005',
           '6d300000-0000-4000-8000-000000000006')) is distinct from 3 then
    raise exception 'FAIL 7a: generated statements omitted an employee with service days';
  end if;
  if exists (
    select 1 from hr.payroll_statements
     where run_id = v_run_id
       and staff_id = '6d300000-0000-4000-8000-000000000007'
  ) then
    raise exception 'FAIL 7a: null-hire employee terminated before the period received a statement';
  end if;
  select gross into v_gross from hr.payroll_statements
   where run_id = v_run_id and staff_id = '6d300000-0000-4000-8000-000000000004';
  if v_gross is distinct from 1548.39::numeric then
    raise exception 'FAIL 7a: generated hire statement gross is %', v_gross;
  end if;
  select gross into v_gross from hr.payroll_statements
   where run_id = v_run_id and staff_id = '6d300000-0000-4000-8000-000000000005';
  if v_gross is distinct from 1500::numeric then
    raise exception 'FAIL 7b: generated terminated-employee statement gross is %', v_gross;
  end if;
  select gross into v_gross from hr.payroll_statements
   where run_id = v_run_id and staff_id = '6d300000-0000-4000-8000-000000000006';
  if v_gross is distinct from 6758.06::numeric then
    raise exception 'FAIL 7c: generated salary-change statement gross is %', v_gross;
  end if;
  if (select count(*) from hr.adjustments a
       where a.id = v_adjustment_id and a.payroll_run_id = v_run_id) is distinct from 1 then
    raise exception 'FAIL 7b: accepted deduction was not claimed exactly once';
  end if;
  if (select count(*) from hr.payroll_line_items l
       where l.statement_id = v_statement_id
         and l.source_type = 'adjustment'
         and l.source_id = v_adjustment_id
         and l.kind = 'deduction'
         and l.amount = 3000) is distinct from 1 then
    raise exception 'FAIL 7c: accepted deduction needs exactly one statement ledger line';
  end if;
  if (select count(*) from hr.adjustments a
       where a.id = v_bonus_id and a.payroll_run_id = v_run_id) is distinct from 1 then
    raise exception 'FAIL 7f: approved addition was not claimed exactly once';
  end if;
  if (select count(*) from hr.payroll_line_items l
       where l.statement_id = v_statement_id
         and l.source_type = 'adjustment'
         and l.source_id = v_bonus_id
         and l.kind = 'addition'
         and l.amount = 200) is distinct from 1 then
    raise exception 'FAIL 7f: approved addition needs exactly one statement ledger line';
  end if;
  if (select count(*) from hr.adjustments a
       where a.id = v_oversized_adjustment_id and a.payroll_run_id = v_run_id) is distinct from 0 then
    raise exception 'FAIL 7d: oversized deduction was claimed';
  end if;
  if (select count(*) from hr.payroll_line_items l
       where l.statement_id = v_statement_id
         and l.source_id = v_oversized_adjustment_id) is distinct from 0 then
    raise exception 'FAIL 7e: oversized deduction changed the payroll statement';
  end if;

  v_preview := public.admin_hr_preview_payroll(2026, 12);
  select employee into v_preview_employee
    from jsonb_array_elements(v_preview -> 'employees') as employee
   where employee ->> 'staff_id' = '6d300000-0000-4000-8000-000000000002';
  if v_preview_employee is null then
    raise exception 'FAIL 7g: a calculated employee is missing from its payroll preview';
  end if;
  if (v_preview_employee ->> 'gross')::numeric is distinct from 6500::numeric
     or (v_preview_employee ->> 'additions_total')::numeric is distinct from v_additions
     or (v_preview_employee ->> 'other_deductions')::numeric is distinct from v_deductions
     or (v_preview_employee ->> 'net_preview')::numeric is distinct from v_net then
    raise exception 'FAIL 7g: preview does not reconcile to its generated statement: %',
      v_preview_employee;
  end if;
  perform set_config('test.adjustment_claim_guard', 'true', true);
end $$;

-- The report a runner prints.
select
  'reached the end: no assertion failed' as verdict,
  current_setting('test.preview_employee', true) as preview_employee,
  current_setting('test.version_regen', true) as version_regen,
  current_setting('test.empty_approve_refused', true) as empty_approve_refused,
  current_setting('test.close_before_paid_refused', true) as close_before_paid_refused,
  current_setting('test.closed_correction_refused', true) as closed_correction_refused,
  current_setting('test.adjustment_claim_guard', true) as adjustment_claim_guard;

rollback;
