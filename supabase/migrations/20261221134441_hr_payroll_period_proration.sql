-- Effective employment and compensation dates are the payroll source of truth.
-- Mid-period salary changes and service periods require an approved, sourced
-- company proration rule. No policy is seeded or activated by this migration.

begin;

create table if not exists hr.payroll_proration_policy_versions (
  id                 uuid primary key default extensions.gen_random_uuid(),
  version            integer not null unique check (version > 0),
  effective_from     date not null,
  effective_to       date,
  proration_method   text not null check (
                       proration_method in ('calendar_days', 'fixed_30')
                     ),
  source_reference   text not null check (btrim(source_reference) <> ''),
  note               text not null default '',
  status             text not null default 'draft'
                       check (status in ('draft', 'approved')),
  prepared_by        uuid not null references identity.staff_members(id)
                       on delete restrict,
  prepared_at        timestamptz not null default now(),
  approved_by        uuid references identity.staff_members(id)
                       on delete restrict,
  approved_at        timestamptz,
  constraint ck_hr_payroll_proration_months check (
    effective_from = date_trunc('month', effective_from)::date
    and (effective_to is null or (
      effective_to >= effective_from
      and effective_to = (date_trunc('month', effective_to)
        + interval '1 month - 1 day')::date
    ))
  ),
  constraint ck_hr_payroll_proration_approval check (
    (status = 'draft' and approved_by is null and approved_at is null)
    or (status = 'approved' and approved_by is not null
      and approved_at is not null and approved_by <> prepared_by)
  )
);

create index if not exists ix_hr_payroll_proration_effective
  on hr.payroll_proration_policy_versions (effective_from desc)
  where status = 'approved';

revoke all on hr.payroll_proration_policy_versions
  from public, anon, authenticated;

create or replace function hr.check_payroll_proration_policy_overlap()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.status = 'approved' then
    perform pg_advisory_xact_lock(hashtext('hr.payroll.proration.policy'));
    if exists (
      select 1
        from hr.payroll_proration_policy_versions p
       where p.status = 'approved'
         and p.id <> new.id
         and daterange(p.effective_from,
               coalesce(p.effective_to, 'infinity'::date), '[]')
             && daterange(new.effective_from,
               coalesce(new.effective_to, 'infinity'::date), '[]')
    ) then
      raise exception 'approved payroll proration policies cannot overlap'
        using errcode = '23P01';
    end if;
  end if;
  return new;
end;
$fn$;

revoke all on function hr.check_payroll_proration_policy_overlap()
  from public, anon, authenticated;
drop trigger if exists tr_hr_payroll_proration_policy_overlap
  on hr.payroll_proration_policy_versions;
create trigger tr_hr_payroll_proration_policy_overlap
  before insert or update of effective_from, effective_to, status
  on hr.payroll_proration_policy_versions
  for each row execute function hr.check_payroll_proration_policy_overlap();

create or replace function public.admin_hr_payroll_proration_policies()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policies jsonb;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll policy history needs all-branch scope'
      using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'version', p.version,
    'effective_from', p.effective_from,
    'effective_to', p.effective_to,
    'proration_method', p.proration_method,
    'source_reference', p.source_reference,
    'note', p.note,
    'status', p.status,
    'prepared_by', p.prepared_by,
    'prepared_at', p.prepared_at,
    'approved_by', p.approved_by,
    'approved_at', p.approved_at
  ) order by p.version desc), '[]'::jsonb)
    into v_policies
    from hr.payroll_proration_policy_versions p;
  return jsonb_build_object('policies', v_policies, 'requested_by', v_me);
end;
$fn$;

create or replace function public.admin_hr_save_payroll_proration_draft(
  p_policy_id uuid,
  p_effective_from date,
  p_effective_to date,
  p_proration_method text,
  p_source_reference text,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policy hr.payroll_proration_policy_versions%rowtype;
  v_version integer;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll policy changes need all-branch scope'
      using errcode = '42501';
  end if;
  if p_effective_from is null
     or p_effective_from <> date_trunc('month', p_effective_from)::date
     or p_effective_from < (date_trunc('month', current_date)
       + interval '1 month')::date then
    raise exception 'a new payroll policy must start at a future month boundary'
      using errcode = '22023';
  end if;
  if p_effective_to is not null
     and (p_effective_to < p_effective_from
       or p_effective_to <> (date_trunc('month', p_effective_to)
         + interval '1 month - 1 day')::date) then
    raise exception 'payroll policy end must be a month end after its start'
      using errcode = '22023';
  end if;
  if p_proration_method not in ('calendar_days', 'fixed_30') then
    raise exception 'unsupported payroll proration method' using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_source_reference, '')), '') is null
     or char_length(p_source_reference) > 500 then
    raise exception 'a payroll policy source reference is required'
      using errcode = '22023';
  end if;
  if char_length(coalesce(p_note, '')) > 1000 then
    raise exception 'payroll policy note is too long' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtext('hr.payroll.proration.version'));
  if p_policy_id is null then
    select coalesce(max(p.version), 0) + 1 into v_version
      from hr.payroll_proration_policy_versions p;
    insert into hr.payroll_proration_policy_versions (
      version, effective_from, effective_to, proration_method,
      source_reference, note, prepared_by
    ) values (
      v_version, p_effective_from, p_effective_to, p_proration_method,
      btrim(p_source_reference), left(btrim(coalesce(p_note, '')), 1000), v_me
    ) returning * into v_policy;
  else
    select * into v_policy
      from hr.payroll_proration_policy_versions p
     where p.id = p_policy_id
     for update;
    if not found or v_policy.status <> 'draft' or v_policy.prepared_by <> v_me then
      raise exception 'only the policy preparer may update their own draft'
        using errcode = '42501';
    end if;
    update hr.payroll_proration_policy_versions p
       set effective_from = p_effective_from,
           effective_to = p_effective_to,
           proration_method = p_proration_method,
           source_reference = btrim(p_source_reference),
           note = left(btrim(coalesce(p_note, '')), 1000)
     where p.id = p_policy_id
     returning * into v_policy;
  end if;

  perform identity.audit(
    'hr.payroll.proration.draft', 'payroll_proration_policy', v_policy.id,
    null, jsonb_build_object('version', v_policy.version,
      'effective_from', v_policy.effective_from,
      'effective_to', v_policy.effective_to,
      'method', v_policy.proration_method,
      'source_reference', v_policy.source_reference), null);
  return jsonb_build_object('policy', jsonb_build_object(
    'id', v_policy.id, 'version', v_policy.version,
    'effective_from', v_policy.effective_from, 'effective_to', v_policy.effective_to,
    'proration_method', v_policy.proration_method,
    'source_reference', v_policy.source_reference, 'note', v_policy.note,
    'status', v_policy.status, 'prepared_by', v_policy.prepared_by,
    'prepared_at', v_policy.prepared_at));
end;
$fn$;

create or replace function public.admin_hr_approve_payroll_proration_policy(
  p_policy_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policy hr.payroll_proration_policy_versions%rowtype;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll policy approval needs all-branch scope'
      using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtext('hr.payroll.proration.policy'));
  select * into v_policy
    from hr.payroll_proration_policy_versions p
   where p.id = p_policy_id
   for update;
  if not found or v_policy.status <> 'draft' then
    raise exception 'only a draft payroll policy can be approved'
      using errcode = '23514';
  end if;
  if v_policy.prepared_by = v_me then
    raise exception 'the policy preparer cannot approve it'
      using errcode = '42501';
  end if;

  -- Closing the prior open version preserves history. A future or overlapping
  -- version remains an explicit conflict and must be resolved by its owner.
  update hr.payroll_proration_policy_versions p
     set effective_to = v_policy.effective_from - 1
   where p.status = 'approved'
     and p.effective_from < v_policy.effective_from
     and p.effective_to is null;
  if exists (
    select 1 from hr.payroll_proration_policy_versions p
     where p.status = 'approved'
       and daterange(p.effective_from, coalesce(p.effective_to, 'infinity'::date), '[]')
         && daterange(v_policy.effective_from,
              coalesce(v_policy.effective_to, 'infinity'::date), '[]')
  ) then
    raise exception 'payroll policy overlaps an approved version'
      using errcode = '23P01';
  end if;
  update hr.payroll_proration_policy_versions p
     set status = 'approved', approved_by = v_me, approved_at = now()
   where p.id = v_policy.id
   returning * into v_policy;
  perform identity.audit(
    'hr.payroll.proration.approve', 'payroll_proration_policy', v_policy.id,
    jsonb_build_object('status', 'draft'),
    jsonb_build_object('status', v_policy.status, 'version', v_policy.version,
      'effective_from', v_policy.effective_from,
      'effective_to', v_policy.effective_to,
      'method', v_policy.proration_method), null);
  return jsonb_build_object('policy', jsonb_build_object(
    'id', v_policy.id, 'version', v_policy.version,
    'effective_from', v_policy.effective_from, 'effective_to', v_policy.effective_to,
    'proration_method', v_policy.proration_method,
    'source_reference', v_policy.source_reference, 'note', v_policy.note,
    'status', v_policy.status, 'prepared_by', v_policy.prepared_by,
    'prepared_at', v_policy.prepared_at,
    'approved_by', v_policy.approved_by, 'approved_at', v_policy.approved_at));
end;
$fn$;

revoke all on function public.admin_hr_payroll_proration_policies()
  from public, anon;
grant execute on function public.admin_hr_payroll_proration_policies()
  to authenticated;
revoke all on function public.admin_hr_save_payroll_proration_draft(
  uuid, date, date, text, text, text) from public, anon;
grant execute on function public.admin_hr_save_payroll_proration_draft(
  uuid, date, date, text, text, text) to authenticated;
revoke all on function public.admin_hr_approve_payroll_proration_policy(uuid)
  from public, anon;
grant execute on function public.admin_hr_approve_payroll_proration_policy(uuid)
  to authenticated;

create or replace function hr.payroll_period_compensation(
  p_staff_id uuid,
  p_period_start date,
  p_period_end date,
  p_hired_on date,
  p_terminated_on date,
  p_proration_method text
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_service_start date;
  v_service_end date;
  v_period_days integer;
  v_service_days integer;
  v_covered_days integer;
  v_compensation_count integer;
  v_currency_count integer;
  v_currency_code text;
  v_proration_required boolean;
  v_denominator integer;
  v_segment record;
  v_segment_days integer;
  v_basic numeric(12,2) := 0;
  v_housing numeric(12,2) := 0;
  v_transport numeric(12,2) := 0;
  v_other numeric(12,2) := 0;
  v_segments jsonb := '[]'::jsonb;
  v_segment_basic numeric(12,2);
  v_segment_housing numeric(12,2);
  v_segment_transport numeric(12,2);
  v_segment_other numeric(12,2);
begin
  if p_period_start is null or p_period_end is null
     or p_period_end < p_period_start then
    raise exception 'invalid payroll service interval' using errcode = '22023';
  end if;
  if p_hired_on is null then
    return jsonb_build_object('status', 'missing_hire_date');
  end if;
  v_service_start := greatest(p_period_start, p_hired_on);
  v_service_end := least(p_period_end, coalesce(p_terminated_on, p_period_end));
  if v_service_start > v_service_end then
    return jsonb_build_object('status', 'not_employed');
  end if;

  v_period_days := p_period_end - p_period_start + 1;
  v_service_days := v_service_end - v_service_start + 1;
  select count(*)::integer,
         coalesce(sum(least(p.effective_to, v_service_end)
           - greatest(p.effective_from, v_service_start) + 1), 0)::integer,
         count(distinct p.currency_code)::integer,
         min(p.currency_code)
    into v_compensation_count, v_covered_days, v_currency_count, v_currency_code
    from hr.compensations p
   where p.staff_id = p_staff_id
     and p.effective_from <= v_service_end
     and (p.effective_to is null or p.effective_to >= v_service_start);

  if v_compensation_count = 0 then
    return jsonb_build_object('status', 'missing_compensation',
      'service_start', v_service_start, 'service_end', v_service_end,
      'service_days', v_service_days);
  end if;
  if v_covered_days <> v_service_days then
    return jsonb_build_object('status', 'incomplete_compensation',
      'service_start', v_service_start, 'service_end', v_service_end,
      'service_days', v_service_days, 'covered_days', v_covered_days);
  end if;
  if v_currency_count <> 1 then
    return jsonb_build_object('status', 'currency_change',
      'service_start', v_service_start, 'service_end', v_service_end);
  end if;

  v_proration_required := v_service_days <> v_period_days
    or v_compensation_count > 1;
  if v_proration_required and p_proration_method is null then
    return jsonb_build_object('status', 'proration_policy_required',
      'service_start', v_service_start, 'service_end', v_service_end,
      'service_days', v_service_days, 'compensation_count', v_compensation_count);
  end if;
  if p_proration_method is not null
     and p_proration_method not in ('calendar_days', 'fixed_30') then
    return jsonb_build_object('status', 'unsupported_proration_policy');
  end if;

  -- A stable full-period salary remains one monthly salary. Partial service or
  -- multiple effective salaries use only a separately approved policy.
  v_denominator := case
    when v_proration_required and p_proration_method = 'fixed_30' then 30
    else v_period_days
  end;
  for v_segment in
    select p.id, p.effective_from, p.effective_to, p.currency_code,
           greatest(p.effective_from, v_service_start) as segment_start,
           least(coalesce(p.effective_to, v_service_end), v_service_end) as segment_end,
           p.basic_salary, p.housing_allowance,
           p.transport_allowance, p.other_allowance
      from hr.compensations p
     where p.staff_id = p_staff_id
       and p.effective_from <= v_service_end
       and (p.effective_to is null or p.effective_to >= v_service_start)
     order by p.effective_from, p.id
  loop
    v_segment_days := v_segment.segment_end - v_segment.segment_start + 1;
    v_segment_basic := round(v_segment.basic_salary * v_segment_days / v_denominator, 2);
    v_segment_housing := round(v_segment.housing_allowance * v_segment_days / v_denominator, 2);
    v_segment_transport := round(v_segment.transport_allowance * v_segment_days / v_denominator, 2);
    v_segment_other := round(v_segment.other_allowance * v_segment_days / v_denominator, 2);
    v_basic := v_basic + v_segment_basic;
    v_housing := v_housing + v_segment_housing;
    v_transport := v_transport + v_segment_transport;
    v_other := v_other + v_segment_other;
    v_segments := v_segments || jsonb_build_object(
      'compensation_id', v_segment.id,
      'effective_from', v_segment.effective_from,
      'effective_to', v_segment.effective_to,
      'segment_start', v_segment.segment_start,
      'segment_end', v_segment.segment_end,
      'service_days', v_segment_days,
      'basic_amount', v_segment_basic,
      'housing_amount', v_segment_housing,
      'transport_amount', v_segment_transport,
      'other_allowance_amount', v_segment_other);
  end loop;
  v_basic := round(v_basic, 2);
  v_housing := round(v_housing, 2);
  v_transport := round(v_transport, 2);
  v_other := round(v_other, 2);
  return jsonb_build_object(
    'status', 'ok',
    'service_start', v_service_start,
    'service_end', v_service_end,
    'service_days', v_service_days,
    'period_days', v_period_days,
    'proration_required', v_proration_required,
    'proration_method', case when v_proration_required then p_proration_method else null end,
    'basic_salary', v_basic,
    'housing_allowance', v_housing,
    'transport_allowance', v_transport,
    'other_allowance', v_other,
    'allowances_total', round(v_housing + v_transport + v_other, 2),
    'gross', round(v_basic + v_housing + v_transport + v_other, 2),
    'currency_code', v_currency_code,
    'segments', v_segments);
end;
$fn$;

revoke all on function hr.payroll_period_compensation(
  uuid, date, date, date, date, text)
  from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_hr_generate_payroll(p_period_year integer, p_period_month integer, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
as $fn$declare
  v_me               uuid;
  v_run              hr.payroll_runs%rowtype;
  v_settings         hr.settings%rowtype;
  v_start            date;
  v_period_end       date;
  v_staff            record;
  v_salary_basis     jsonb;
  v_salary_segment   jsonb;
  v_proration_method text;
  v_basic_salary     numeric(12,2);
  v_metrics          record;
  v_adj              hr.adjustments%rowtype;
  v_adv              hr.salary_advances%rowtype;
  v_unpaid           numeric(12,2);
  v_calc_seq         integer;
  v_claimed          uuid[] := '{}';
  v_advance_ids      uuid[] := '{}';
  v_advance_amounts  numeric[] := '{}';
  v_allowances       numeric(12,2);
  v_gross            numeric(12,2);
  v_attendance       numeric(12,2);
  v_additions        numeric(12,2);
  v_other_deductions numeric(12,2);
  v_advance_total    numeric(12,2);
  v_cap              numeric(12,2);
  v_planned          numeric(12,2);
  v_advance_amount   numeric(12,2);
  v_remaining        numeric(12,2);
  v_statement_id     uuid;
  v_count            integer := 0;
  v_total_gross      numeric(14,2) := 0;
  v_total_deductions numeric(14,2) := 0;
  v_total_net        numeric(14,2) := 0;
  v_previous_status  text;
  i                  integer;
begin
  v_me := hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll runs answer for the whole brand and need all-branch scope'
      using errcode = '42501';
  end if;
  if p_period_year is null or p_period_year < 2000 or p_period_year > 2100 then
    raise exception 'invalid payroll year' using errcode = '22023';
  end if;
  if p_period_month is null or p_period_month not between 1 and 12 then
    raise exception 'invalid payroll month' using errcode = '22023';
  end if;

  v_start := make_date(p_period_year, p_period_month, 1);
  v_period_end := (v_start + interval '1 month')::date - 1;
  if v_start > current_date then
    raise exception 'this payroll period has not started yet' using errcode = '22023';
  end if;

  -- Serialize first-time and repeat calculations for the same period before
  -- reading/inserting the unique payroll run row.
  perform pg_advisory_xact_lock(hashtext(
    'hr.payroll.run:' || p_period_year::text || ':' || p_period_month::text));

  select * into v_settings from hr.settings where id = 1;
  select p.proration_method into v_proration_method
    from hr.payroll_proration_policy_versions p
   where p.status = 'approved'
     and p.effective_from <= v_start
     and (p.effective_to is null or p.effective_to >= v_period_end)
   order by p.effective_from desc
   limit 1;

  select * into v_run
    from hr.payroll_runs r
   where r.period_year = p_period_year
     and r.period_month = p_period_month
   for update;

  if found then
    if v_run.status in ('approved','paid') then
      raise exception 'this payroll period is already approved; use a correction'
        using errcode = '23514';
    end if;
    v_previous_status := v_run.status;
    if v_run.status = 'cancelled' then
      update hr.payroll_runs set status = 'draft' where id = v_run.id;
    end if;
    -- Recalculation starts from a clean slate; claims are released first so a
    -- regenerated run can pick the same adjustments again.
    delete from hr.payroll_statements where run_id = v_run.id;
    update hr.adjustments set payroll_run_id = null where payroll_run_id = v_run.id;
  else
    insert into hr.payroll_runs (period_year, period_month, note)
    values (p_period_year, p_period_month, left(btrim(coalesce(p_note, '')), 500))
    returning * into v_run;
    v_previous_status := 'draft';
  end if;

  -- Workflow step 6: every generation stamps a real calculation version so a
  -- regenerated run is distinguishable from its predecessor.
  update hr.payroll_runs
     set calc_seq = calc_seq + 1
   where id = v_run.id
   returning calc_seq into v_calc_seq;

  for v_staff in
    select sm.id as staff_id, sm.full_name, e.hired_on, e.terminated_on
      from identity.staff_members sm
      join hr.employment_records e on e.staff_id = sm.id
     where e.hired_on is null
        or (e.hired_on <= v_period_end
          and (e.terminated_on is null or e.terminated_on >= v_start))
     order by sm.full_name, sm.id
  loop
    v_salary_basis := hr.payroll_period_compensation(
      v_staff.staff_id, v_start, v_period_end,
      v_staff.hired_on, v_staff.terminated_on, v_proration_method);
    if v_salary_basis ->> 'status' = 'not_employed' then
      continue;
    end if;
    if v_salary_basis ->> 'status' <> 'ok' then
      continue;
    end if;
    select * into v_metrics
      from hr.attendance_metrics_v2(
        v_staff.staff_id,
        (v_salary_basis ->> 'service_start')::date,
        (v_salary_basis ->> 'service_end')::date);

    v_basic_salary := (v_salary_basis ->> 'basic_salary')::numeric;
    v_allowances := (v_salary_basis ->> 'allowances_total')::numeric;
    v_gross := (v_salary_basis ->> 'gross')::numeric;
    -- D1: unpaid leave days leave the absence column of the metrics and take
    -- their money from their own rate; the two never overlap.
    v_unpaid := round(
      v_metrics.unpaid_leave_days * v_settings.unpaid_leave_day_rate, 2);
    if v_unpaid > v_gross then
      v_unpaid := v_gross;
    end if;
    v_attendance := least(
      round(
        v_metrics.absence_days * v_settings.absence_day_rate
        + v_metrics.late_minutes * v_settings.late_minute_rate
        + v_metrics.early_minutes * v_settings.early_minute_rate, 2
      ),
      v_gross - v_unpaid
    );
    v_attendance := round(v_attendance + v_unpaid, 2);

    v_additions := 0;
    v_other_deductions := 0;
    v_claimed := '{}';
    v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);

    -- Lock each source claim before calculating additions. A different period
    -- cannot snapshot the same adjustment while this run is in progress.
    perform a.id
      from hr.adjustments a
     where a.staff_id = v_staff.staff_id
       and a.status = 'approved'
       and a.payroll_run_id is null
       and a.effective_date <= v_period_end
     order by a.effective_date, a.created_at, a.id
     for update;

    -- Load all eligible additions first so deduction eligibility and net pay
    -- do not depend on the effective-date ordering of mixed adjustments.
    select round(coalesce(sum(a.amount), 0), 2)
      into v_additions
      from hr.adjustments a
     where a.staff_id = v_staff.staff_id
       and a.status = 'approved'
       and a.payroll_run_id is null
       and a.effective_date <= v_period_end
       and a.kind <> 'deduction';

    for v_adj in
      select a.*
        from hr.adjustments a
       where a.staff_id = v_staff.staff_id
         and a.status = 'approved'
         and a.payroll_run_id is null
         and a.effective_date <= v_period_end
       order by a.effective_date, a.created_at, a.id
       for update of a
    loop
      if v_adj.kind = 'deduction' then
        if v_adj.source_type = 'cashier_discrepancy'
           and (not v_settings.cashier_deduction_allowed
                or v_adj.amount > v_cap) then
          continue;
        end if;

        -- Check the candidate before adding it. A rejected adjustment must
        -- remain unclaimed and must not change the statement's deductions.
        if round(v_other_deductions + v_adj.amount, 2)
             > round(v_gross + v_additions - v_attendance, 2) then
          perform identity.audit(
            'hr.payroll.claim_suspended',
            'adjustment', v_adj.id,
            null,
            jsonb_build_object(
              'reason', 'deduction exceeds remaining net room',
              'period', p_period_year || '-' || lpad(p_period_month::text, 2, '0'),
              'amount', v_adj.amount
            ),
            null
          );
          continue;
        end if;

        v_other_deductions := round(v_other_deductions + v_adj.amount, 2);
        if v_adj.source_type = 'cashier_discrepancy' then
          v_cap := round(v_cap - v_adj.amount, 2);
        end if;
      else
        -- Already included in the total above; this pass claims it so the
        -- corresponding payroll line item is written exactly once.
        null;
      end if;
      v_claimed := v_claimed || v_adj.id;
    end loop;

    v_remaining := round(
      v_gross + v_additions - v_attendance - v_other_deductions, 2);
    -- D3: a negative room is impossible now that every deduction claims only
    -- what fits; the excess stays approved and unclaimed for the owner to
    -- resolve (see the finance exceptions report). Advance recovery below
    -- claims only the remaining room, exactly as before.

    v_advance_total := 0;
    v_advance_ids := '{}';
    v_advance_amounts := '{}';

    for v_adv in
      select a.*
        from hr.salary_advances a
       where a.staff_id = v_staff.staff_id
         and a.status = 'disbursed'
         and a.settled_amount < a.amount
         and not exists (
           select 1
             from hr.payroll_line_items li
             join hr.payroll_runs claimed_run on claimed_run.id = li.payroll_run_id
            where li.source_type = 'salary_advance'
              and li.source_id = a.id
              and claimed_run.status in ('calculated', 'approved')
              and (v_run.id is null or claimed_run.id <> v_run.id)
         )
       order by a.created_at, a.id
       for update of a
    loop
      v_planned := least(
        coalesce(v_adv.installment_amount, v_adv.amount - v_adv.settled_amount),
        v_adv.amount - v_adv.settled_amount
      );
      v_advance_amount := round(least(v_planned, v_remaining), 2);
      if v_advance_amount <= 0 then
        continue;
      end if;
      v_advance_ids := v_advance_ids || v_adv.id;
      v_advance_amounts := v_advance_amounts || v_advance_amount;
      v_advance_total := v_advance_total + v_advance_amount;
      v_remaining := round(v_remaining - v_advance_amount, 2);
    end loop;

    v_advance_total := round(v_advance_total, 2);

    insert into hr.payroll_statements (
      run_id, staff_id, basic_salary, allowances_total, additions_total,
      attendance_deduction, advance_deduction, other_deductions,
      deductions_total, absence_days, late_minutes, early_minutes,
      gross, net, currency_code, calculation_version
    ) values (
      v_run.id, v_staff.staff_id, v_basic_salary, v_allowances,
      round(v_additions, 2), v_attendance, v_advance_total,
      round(v_other_deductions, 2),
      round(v_attendance + v_advance_total + v_other_deductions, 2),
      v_metrics.absence_days, v_metrics.late_minutes, v_metrics.early_minutes,
      round(v_gross + v_additions, 2), round(v_remaining, 2),
      (v_salary_basis ->> 'currency_code'),
      'hr-' || v_calc_seq
    )
    returning id into v_statement_id;

    for v_salary_segment in
      select value from jsonb_array_elements(v_salary_basis -> 'segments')
    loop
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'addition', 'basic', 'compensation',
        (v_salary_segment ->> 'compensation_id')::uuid, '@basic',
        (v_salary_segment ->> 'basic_amount')::numeric
      );
      if (v_salary_segment ->> 'housing_amount')::numeric > 0 then
        insert into hr.payroll_line_items (
          statement_id, payroll_run_id, kind, category, source_type,
          source_id, label, amount
        ) values (
          v_statement_id, v_run.id, 'addition', 'allowance', 'compensation',
          (v_salary_segment ->> 'compensation_id')::uuid, '@housing_allowance',
          (v_salary_segment ->> 'housing_amount')::numeric
        );
      end if;
      if (v_salary_segment ->> 'transport_amount')::numeric > 0 then
        insert into hr.payroll_line_items (
          statement_id, payroll_run_id, kind, category, source_type,
          source_id, label, amount
        ) values (
          v_statement_id, v_run.id, 'addition', 'allowance', 'compensation',
          (v_salary_segment ->> 'compensation_id')::uuid, '@transport_allowance',
          (v_salary_segment ->> 'transport_amount')::numeric
        );
      end if;
      if (v_salary_segment ->> 'other_allowance_amount')::numeric > 0 then
        insert into hr.payroll_line_items (
          statement_id, payroll_run_id, kind, category, source_type,
          source_id, label, amount
        ) values (
          v_statement_id, v_run.id, 'addition', 'allowance', 'compensation',
          (v_salary_segment ->> 'compensation_id')::uuid, '@other_allowance',
          (v_salary_segment ->> 'other_allowance_amount')::numeric
        );
      end if;
    end loop;
    if v_unpaid > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'deduction', 'attendance', 'attendance_policy',
        null, '@unpaid_leave', v_unpaid
      );
    end if;
    if round(v_attendance - v_unpaid, 2) > 0 then
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'deduction', 'attendance', 'attendance_policy',
        null, '@attendance', round(v_attendance - v_unpaid, 2)
      );
    end if;

    for i in 1 .. coalesce(array_length(v_claimed, 1), 0) loop
      select * into v_adj from hr.adjustments where id = v_claimed[i];
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id,
        case when v_adj.kind = 'deduction' then 'deduction' else 'addition' end,
        case
          when v_adj.kind <> 'deduction' then v_adj.kind
          when v_adj.source_type = 'cashier_discrepancy' then 'cashier_shortage'
          when v_adj.source_type = 'payroll_correction' then 'correction'
          else 'manual'
        end,
        'adjustment', v_adj.id,
        case when v_adj.effective_date < v_start then
          left(v_adj.reason, 100) || ' — ترحيل من '
            || to_char(v_adj.effective_date, 'YYYY-MM')
        else left(v_adj.reason, 120) end, v_adj.amount
      );
      update hr.adjustments
         set payroll_run_id = v_run.id
       where id = v_adj.id;
    end loop;

    for i in 1 .. coalesce(array_length(v_advance_ids, 1), 0) loop
      insert into hr.payroll_line_items (
        statement_id, payroll_run_id, kind, category, source_type,
        source_id, label, amount
      ) values (
        v_statement_id, v_run.id, 'deduction', 'advance', 'salary_advance',
        v_advance_ids[i], '@advance', v_advance_amounts[i]
      );
    end loop;

    v_count := v_count + 1;
    v_total_gross := v_total_gross + round(v_basic_salary + v_allowances + v_additions, 2);
    v_total_deductions := v_total_deductions
      + round(v_attendance + v_advance_total + v_other_deductions, 2);
    v_total_net := v_total_net + round(v_remaining, 2);
  end loop;

  update hr.payroll_runs
     set status = 'calculated',
         calculated_by = v_me,
         calculated_at = now(),
         total_gross = v_total_gross,
         total_deductions = v_total_deductions,
         total_net = v_total_net,
         statement_count = v_count,
         note = case
                  when nullif(btrim(coalesce(p_note, '')), '') is null then note
                  else left(btrim(p_note), 500)
                end
   where id = v_run.id
   returning * into v_run;

  perform identity.audit(
    'hr.payroll.calculate',
    'payroll_run', v_run.id,
    jsonb_build_object('status', v_previous_status),
    jsonb_build_object(
      'period_year', p_period_year,
      'period_month', p_period_month,
      'status', 'calculated',
      'statement_count', v_count,
      'total_net', v_total_net
    ),
    null
  );

  return jsonb_build_object(
    'run_id', v_run.id,
    'period_year', p_period_year,
    'period_month', p_period_month,
    'status', 'calculated',
    'statement_count', v_count,
    'total_gross', v_total_gross,
    'total_deductions', v_total_deductions,
    'total_net', v_total_net
  );
end;
$fn$;

create or replace function public.admin_hr_preview_payroll(
  p_period_year  integer,
  p_period_month integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_settings      hr.settings%rowtype;
  v_start         date;
  v_period_end    date;
  v_run           hr.payroll_runs%rowtype;
  v_prev_run      hr.payroll_runs%rowtype;
  v_staff         record;
  v_salary_basis   jsonb;
  v_proration_method text;
  v_basic_salary   numeric(12,2);
  v_metrics       record;
  v_adj_row       hr.adjustments%rowtype;
  v_adv           hr.salary_advances%rowtype;
  v_allowances    numeric(12,2);
  v_gross         numeric(12,2);
  v_unpaid        numeric(12,2);
  v_att_base      numeric(12,2);
  v_attendance    numeric(12,2);
  v_additions     numeric(12,2);
  v_other_ded     numeric(12,2);
  v_cap           numeric(12,2);
  v_remaining     numeric(12,2);
  v_planned       numeric(12,2);
  v_advance_amt   numeric(12,2);
  v_advance_total numeric(12,2);
  v_lines         jsonb := '[]'::jsonb;
  v_prev_net      numeric(12,2);
  v_employees     jsonb := '[]'::jsonb;
  v_missing       jsonb := '[]'::jsonb;
  v_adj_due       jsonb;
begin
  perform hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'the payroll preview needs all-branch scope'
      using errcode = '42501';
  end if;
  if p_period_year is null or p_period_year < 2000 or p_period_year > 2100 then
    raise exception 'invalid payroll year' using errcode = '22023';
  end if;
  if p_period_month is null or p_period_month not between 1 and 12 then
    raise exception 'invalid payroll month' using errcode = '22023';
  end if;
  v_start := make_date(p_period_year, p_period_month, 1);
  v_period_end := (v_start + interval '1 month')::date - 1;
  if v_start > current_date then
    raise exception 'this payroll period has not started yet' using errcode = '22023';
  end if;

  select * into v_settings from hr.settings where id = 1;
  select p.proration_method into v_proration_method
    from hr.payroll_proration_policy_versions p
   where p.status = 'approved'
     and p.effective_from <= v_start
     and (p.effective_to is null or p.effective_to >= v_period_end)
   order by p.effective_from desc
   limit 1;
  select * into v_run from hr.payroll_runs r
   where r.period_year = p_period_year and r.period_month = p_period_month;
  select * into v_prev_run from hr.payroll_runs r
   where r.period_year = p_period_year - case when p_period_month = 1 then 1 else 0 end
     and r.period_month = case when p_period_month = 1 then 12 else p_period_month - 1 end;

  select coalesce(
           jsonb_agg(
             jsonb_build_object(
               'id', a.id,
               'staff_id', a.staff_id,
               'staff_name', sm.full_name,
               'kind', a.kind,
               'amount', a.amount,
               'due_date', a.effective_date,
               'reason', a.reason,
               'source_type', a.source_type,
               'deferred', a.effective_date < v_start
             ) order by a.effective_date, a.created_at, a.id
           ),
           '[]'::jsonb
         )
    into v_adj_due
    from hr.adjustments a
    join identity.staff_members sm on sm.id = a.staff_id
   where a.status = 'approved'
     and (a.payroll_run_id is null or a.payroll_run_id = v_run.id)
     and a.effective_date <= v_period_end;

  v_missing := '[]'::jsonb;
  for v_staff in
    select sm.id as staff_id, sm.full_name, e.hired_on, e.terminated_on
      from identity.staff_members sm
      join hr.employment_records e on e.staff_id = sm.id
     where e.hired_on is null
        or (e.hired_on <= v_period_end
          and (e.terminated_on is null or e.terminated_on >= v_start))
     order by sm.full_name, sm.id
  loop
    v_salary_basis := hr.payroll_period_compensation(
      v_staff.staff_id, v_start, v_period_end,
      v_staff.hired_on, v_staff.terminated_on, v_proration_method);
    if v_salary_basis ->> 'status' = 'not_employed' then
      continue;
    end if;
    if v_salary_basis ->> 'status' <> 'ok' then
      v_missing := v_missing || jsonb_build_object(
        'staff_id', v_staff.staff_id,
        'staff_name', v_staff.full_name,
        'reason', v_salary_basis ->> 'status',
        'service_start', v_salary_basis -> 'service_start',
        'service_end', v_salary_basis -> 'service_end');
      continue;
    end if;
    select * into v_metrics
      from hr.attendance_metrics_v2(
        v_staff.staff_id,
        (v_salary_basis ->> 'service_start')::date,
        (v_salary_basis ->> 'service_end')::date);
    v_lines := '[]'::jsonb;
    v_basic_salary := (v_salary_basis ->> 'basic_salary')::numeric;
    v_allowances := (v_salary_basis ->> 'allowances_total')::numeric;
    v_gross := (v_salary_basis ->> 'gross')::numeric;

    v_unpaid := round(
      v_metrics.unpaid_leave_days * v_settings.unpaid_leave_day_rate, 2);
    if v_unpaid > v_gross then
      v_unpaid := v_gross;
    end if;
    v_att_base := least(
      round(
        v_metrics.absence_days * v_settings.absence_day_rate
        + v_metrics.late_minutes * v_settings.late_minute_rate
        + v_metrics.early_minutes * v_settings.early_minute_rate, 2
      ),
      v_gross - v_unpaid
    );
    v_attendance := round(v_att_base + v_unpaid, 2);
    v_additions := 0;
    v_other_ded := 0;
    v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);

    select round(coalesce(sum(a.amount), 0), 2)
      into v_additions
      from hr.adjustments a
     where a.staff_id = v_staff.staff_id
       and a.status = 'approved'
       and (a.payroll_run_id is null or a.payroll_run_id = v_run.id)
       and a.effective_date <= v_period_end
       and a.kind <> 'deduction';

    for v_adj_row in
      select a.*
        from hr.adjustments a
       where a.staff_id = v_staff.staff_id
         and a.status = 'approved'
         and (a.payroll_run_id is null or a.payroll_run_id = v_run.id)
         and a.effective_date <= v_period_end
       order by a.effective_date, a.created_at, a.id
    loop
      if v_adj_row.kind = 'deduction' then
        if v_adj_row.source_type = 'cashier_discrepancy' then
          if not v_settings.cashier_deduction_allowed
             or v_adj_row.amount > v_cap then
            v_lines := v_lines || jsonb_build_object(
              'kind', 'deduction', 'state', 'cap_blocked',
              'label', left(v_adj_row.reason, 120), 'amount', v_adj_row.amount);
            continue;
          end if;
        end if;
        if round(v_other_ded + v_adj_row.amount, 2)
           > round(v_gross + v_additions - v_attendance, 2) then
          v_lines := v_lines || jsonb_build_object(
            'kind', 'deduction', 'state', 'suspended',
            'label', left(v_adj_row.reason, 120), 'amount', v_adj_row.amount);
          continue;
        end if;
        v_other_ded := v_other_ded + v_adj_row.amount;
        if v_adj_row.source_type = 'cashier_discrepancy' then
          v_cap := round(v_cap - v_adj_row.amount, 2);
        end if;
      else
        -- Already included above; this pass contributes the due line only.
        null;
      end if;
      v_lines := v_lines || jsonb_build_object(
        'kind', case when v_adj_row.kind = 'deduction' then 'deduction' else 'addition' end,
        'state', case when v_adj_row.effective_date < v_start then 'deferred' else 'due' end,
        'label', left(v_adj_row.reason, 120),
        'amount', v_adj_row.amount);
    end loop;

    v_remaining := round(v_gross + v_additions - v_attendance - v_other_ded, 2);
    v_advance_total := 0;
    for v_adv in
      select a.*
        from hr.salary_advances a
       where a.staff_id = v_staff.staff_id
         and a.status = 'disbursed'
         and a.settled_amount < a.amount
         and not exists (
           select 1
             from hr.payroll_line_items li
             join hr.payroll_runs claimed_run on claimed_run.id = li.payroll_run_id
            where li.source_type = 'salary_advance'
              and li.source_id = a.id
              and claimed_run.status in ('calculated', 'approved')
              and (v_run.id is null or claimed_run.id <> v_run.id)
         )
       order by a.created_at, a.id
    loop
      v_planned := least(
        coalesce(v_adv.installment_amount, v_adv.amount - v_adv.settled_amount),
        v_adv.amount - v_adv.settled_amount);
      v_advance_amt := round(least(v_planned, v_remaining), 2);
      if v_advance_amt <= 0 then
        continue;
      end if;
      v_lines := v_lines || jsonb_build_object(
        'kind', 'deduction', 'state', 'advance',
        'label', '@advance', 'amount', v_advance_amt);
      v_advance_total := v_advance_total + v_advance_amt;
      v_remaining := round(v_remaining - v_advance_amt, 2);
    end loop;

    v_prev_net := null;
    if v_prev_run.id is not null and v_prev_run.status in ('approved', 'paid') then
      select st.net into v_prev_net
        from hr.payroll_statements st
       where st.run_id = v_prev_run.id
         and st.staff_id = v_staff.staff_id;
    end if;

    v_employees := v_employees || jsonb_build_object(
      'staff_id', v_staff.staff_id,
      'staff_name', v_staff.full_name,
      'compensation_id', (v_salary_basis -> 'segments' -> 0 ->> 'compensation_id')::uuid,
      'compensation_from', (v_salary_basis -> 'segments' -> 0 ->> 'effective_from')::date,
      'basic_salary', v_basic_salary,
      'allowances_total', v_allowances,
      'gross', v_gross,
      'absence_days', v_metrics.absence_days,
      'late_minutes', v_metrics.late_minutes,
      'early_minutes', v_metrics.early_minutes,
      'paid_leave_days', v_metrics.paid_leave_days,
      'unpaid_leave_days', v_metrics.unpaid_leave_days,
      'attendance_deduction', v_attendance,
      'attendance_deduction_base', v_att_base,
      'unpaid_leave_deduction', v_unpaid,
      'additions_total', round(v_additions, 2),
      'other_deductions', round(v_other_ded, 2),
      'advance_planned', v_advance_total,
      'net_preview', v_remaining,
      'previous_net', v_prev_net,
      'lines', v_lines);
  end loop;

  return jsonb_build_object(
    'period_year', p_period_year,
    'period_month', p_period_month,
    'run', case
      when v_run.id is null then null
      else jsonb_build_object(
        'run_id', v_run.id,
        'status', v_run.status,
        'calc_seq', v_run.calc_seq,
        'statement_count', v_run.statement_count,
        'total_gross', v_run.total_gross,
        'total_deductions', v_run.total_deductions,
        'total_net', v_run.total_net,
        'closed_at', v_run.closed_at)
    end,
    'policy', jsonb_build_object(
      'absence_day_rate', v_settings.absence_day_rate,
      'late_minute_rate', v_settings.late_minute_rate,
      'early_minute_rate', v_settings.early_minute_rate,
      'unpaid_leave_day_rate', v_settings.unpaid_leave_day_rate,
      'max_salary_deduction_percent', v_settings.max_salary_deduction_percent,
      'cashier_deduction_allowed', v_settings.cashier_deduction_allowed),
    'previous_month', case
      when v_prev_run.id is null
        or v_prev_run.status not in ('approved', 'paid') then null
      else jsonb_build_object(
        'period_year', v_prev_run.period_year,
        'period_month', v_prev_run.period_month,
        'status', v_prev_run.status,
        'statement_count', v_prev_run.statement_count,
        'total_gross', v_prev_run.total_gross,
        'total_deductions', v_prev_run.total_deductions,
        'total_net', v_prev_run.total_net)
    end,
    'employees', v_employees,
    'adjustments_due', v_adj_due,
    'missing_data', v_missing
  );
end;
$fn$;
revoke all on function public.admin_hr_generate_payroll(integer, integer, text)
  from public, anon;
grant execute on function public.admin_hr_generate_payroll(integer, integer, text)
  to authenticated;
revoke all on function public.admin_hr_preview_payroll(integer, integer)
  from public, anon;
grant execute on function public.admin_hr_preview_payroll(integer, integer)
  to authenticated;

notify pgrst, 'reload schema';

commit;
