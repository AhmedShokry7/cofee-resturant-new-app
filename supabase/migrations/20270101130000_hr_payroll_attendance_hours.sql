begin;

create or replace function public.admin_hr_payroll_attendance_hours(
  p_period_year integer,
  p_period_month integer
)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_start date;
  v_end date;
  v_tz text;
  v_rows jsonb;
begin
  perform hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll attendance review requires all-branch scope'
      using errcode = '42501';
  end if;
  if p_period_year is null or p_period_year not between 2000 and 2100
     or p_period_month is null or p_period_month not between 1 and 12 then
    raise exception 'invalid payroll attendance period' using errcode = '22023';
  end if;
  v_start := make_date(p_period_year, p_period_month, 1);
  v_end := (v_start + interval '1 month')::date - 1;
  if v_start > current_date then
    raise exception 'this payroll attendance period has not started yet'
      using errcode = '22023';
  end if;
  select coalesce(nullif(business_time_zone, ''), 'Asia/Riyadh')
    into v_tz from hr.settings where id = 1;
  if not exists(select 1 from pg_catalog.pg_timezone_names z where z.name = v_tz) then
    raise exception 'business time zone is not configured' using errcode = '22023';
  end if;

  with session_days as (
    select a.id, a.staff_id,
      d.local_day::date as local_day,
      greatest(a.clock_in, d.local_day::date::timestamp at time zone v_tz) as segment_start,
      least(a.clock_out, (d.local_day::date + 1)::timestamp at time zone v_tz) as segment_end
    from hr.attendance_sessions a
    cross join lateral generate_series(
      (a.clock_in at time zone v_tz)::date,
      ((a.clock_out - interval '1 microsecond') at time zone v_tz)::date,
      interval '1 day'
    ) d(local_day)
    where a.clock_out is not null
      and (a.clock_in at time zone v_tz)::date <= v_end
      and (a.clock_out at time zone v_tz)::date >= v_start
  ), actual_days as (
    select sd.staff_id, sd.local_day,
      extract(epoch from (sd.segment_end - sd.segment_start)) / 60
      - coalesce((
        select sum(extract(epoch from (
          least(b.ended_at, sd.segment_end) - greatest(b.started_at, sd.segment_start)
        )) / 60)
        from hr.attendance_break_intervals b
        where b.session_id = sd.id and b.ended_at is not null
          and b.started_at < sd.segment_end and b.ended_at > sd.segment_start
      ), 0) as work_minutes
    from session_days sd
    where sd.local_day between v_start and v_end
  ), actual_totals as (
    select staff_id, ceil(sum(work_minutes))::integer as actual_work_minutes
      from actual_days group by staff_id
  ), open_totals as (
    select a.staff_id, count(*)::integer as open_sessions
      from hr.attendance_sessions a
     where a.clock_out is null
       and (a.clock_in at time zone v_tz)::date <= v_end
     group by a.staff_id
  ), employee_hours as (
    select sm.id as staff_id, sm.full_name,
      coalesce(metrics.scheduled_minutes, 0)::integer as scheduled_minutes,
      coalesce(a.actual_work_minutes, 0)::integer as actual_work_minutes,
      coalesce(o.open_sessions, 0)::integer as open_sessions
    from identity.staff_members sm
    join hr.employment_records e on e.staff_id = sm.id
    left join lateral hr.attendance_metrics_v2(sm.id, v_start, v_end) metrics on true
    left join actual_totals a on a.staff_id = sm.id
    left join open_totals o on o.staff_id = sm.id
    where sm.status = 'active'
      and coalesce(e.employment_status, 'active') <> 'terminated'
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'staff_id', h.staff_id,
    'staff_name', h.full_name,
    'scheduled_minutes', h.scheduled_minutes,
    'actual_work_minutes', h.actual_work_minutes,
    'open_sessions', h.open_sessions
  ) order by h.full_name, h.staff_id), '[]'::jsonb)
    into v_rows from employee_hours h;

  return jsonb_build_object(
    'period_start', v_start,
    'period_end', v_end,
    'timezone', v_tz,
    'records_are_closed_only', true,
    'employees', v_rows
  );
end;
$fn$;
revoke all on function public.admin_hr_payroll_attendance_hours(integer,integer)
  from public, anon;
grant execute on function public.admin_hr_payroll_attendance_hours(integer,integer)
  to authenticated;
comment on function public.admin_hr_payroll_attendance_hours(integer,integer) is
  'Read-only monthly payroll cross-check of actual closed attendance work minutes, published scheduled minutes and open-session count for active non-terminated staff. Requires all-branch payroll management. It supplies no wage calculation or overtime eligibility decision.';
notify pgrst, 'reload schema';
commit;
