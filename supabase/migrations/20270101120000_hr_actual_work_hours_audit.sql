begin;

create or replace function public.admin_hr_actual_work_hours_audit(
  p_from date,
  p_to date,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_policy hr.settings%rowtype;
  v_tz text;
  v_items jsonb := '[]'::jsonb;
  v_first date;
  v_last date;
begin
  perform hr.require_staff();
  if not (
    identity.has_permission('hr.schedule.read')
    or identity.has_permission('hr.schedule.manage')
    or identity.has_permission('hr.attendance.read')
    or identity.has_permission('hr.attendance.manage')
  ) then
    raise exception 'missing permission: hr.schedule.read or hr.attendance.read'
      using errcode = '42501';
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 62 then
    raise exception 'invalid actual work-hours audit range' using errcode = '22023';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  select * into v_policy from hr.settings where id = 1;
  v_tz := coalesce(nullif(v_policy.business_time_zone, ''), 'Asia/Riyadh');
  if not exists (select 1 from pg_catalog.pg_timezone_names z where z.name = v_tz) then
    raise exception 'business time zone is not configured' using errcode = '22023';
  end if;
  if v_policy.standard_work_hour_basis not in ('daily', 'weekly')
     or v_policy.standard_work_hour_effective_on is null then
    return jsonb_build_object(
      'configured', false,
      'basis', null,
      'items', '[]'::jsonb
    );
  end if;

  v_first := case when v_policy.standard_work_hour_basis = 'weekly'
    then date_trunc('week', p_from::timestamp)::date else p_from end;
  v_last := case when v_policy.standard_work_hour_basis = 'weekly'
    then (date_trunc('week', p_to::timestamp) + interval '6 days')::date else p_to end;

  with session_days as (
    select a.id, a.staff_id, a.branch_id, d.local_day,
      greatest(a.clock_in, d.local_day::date::timestamp at time zone v_tz) as segment_start,
      least(a.clock_out, (d.local_day::date + 1)::timestamp at time zone v_tz) as segment_end
    from hr.attendance_sessions a
    cross join lateral generate_series(
      (a.clock_in at time zone v_tz)::date,
      ((a.clock_out - interval '1 microsecond') at time zone v_tz)::date,
      interval '1 day'
    ) d(local_day)
    where a.clock_out is not null
      and a.clock_in < (v_last + 1)::timestamp at time zone v_tz
      and a.clock_out > v_first::timestamp at time zone v_tz
      and (p_branch_id is null or a.branch_id = p_branch_id)
      and hr.can_access_staff(a.staff_id)
  ), worked_days as (
    select sd.staff_id, sd.branch_id, sd.local_day,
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
  ), periods as (
    select wd.staff_id,
      case when v_policy.standard_work_hour_basis = 'daily' then wd.local_day
        else date_trunc('week', wd.local_day::timestamp)::date end as period_start,
      floor(sum(wd.work_minutes))::integer as recorded_minutes
    from worked_days wd
    group by wd.staff_id,
      case when v_policy.standard_work_hour_basis = 'daily' then wd.local_day
        else date_trunc('week', wd.local_day::timestamp)::date end
  ), overages as (
    select p.*, sm.full_name,
      case when v_policy.standard_work_hour_basis = 'daily' then 480 else 2880 end as limit_minutes
    from periods p
    join identity.staff_members sm on sm.id = p.staff_id
    where p.recorded_minutes > case
      when v_policy.standard_work_hour_basis = 'daily' then 480 else 2880 end
      and p.period_start between v_first and v_last
      and p.period_start >= v_policy.standard_work_hour_effective_on
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'staff_id', o.staff_id,
    'staff_name', o.full_name,
    'period_start', to_char(o.period_start, 'YYYY-MM-DD'),
    'basis', v_policy.standard_work_hour_basis,
    'recorded_minutes', o.recorded_minutes,
    'limit_minutes', o.limit_minutes
  ) order by o.period_start, o.full_name), '[]'::jsonb)
    into v_items from overages o;

  return jsonb_build_object(
    'configured', true,
    'basis', v_policy.standard_work_hour_basis,
    'effective_on', v_policy.standard_work_hour_effective_on,
    'items', v_items
  );
end;
$fn$;
revoke all on function public.admin_hr_actual_work_hours_audit(date,date,uuid)
  from public, anon;
grant execute on function public.admin_hr_actual_work_hours_audit(date,date,uuid)
  to authenticated;
comment on function public.admin_hr_actual_work_hours_audit(date,date,uuid) is
  'Read-only review of completed attendance records grouped per employee by local day or week, subtracting recorded break intervals. It only reports recorded totals above the configured Article 98 basis within the caller accessible branch scope; it does not certify compliance, establish overtime eligibility or calculate wages.';

notify pgrst, 'reload schema';
commit;
