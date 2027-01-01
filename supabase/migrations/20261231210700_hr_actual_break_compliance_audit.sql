begin;

create or replace function public.admin_hr_actual_break_violations(
  p_from date,
  p_to date,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_tz text := coalesce(nullif(hr.business_time_zone(),''),'Asia/Riyadh');
  v_rows jsonb;
begin
  perform hr.require_staff();
  if not (
    identity.has_permission('hr.schedule.read')
    or identity.has_permission('hr.schedule.manage')
    or identity.has_permission('hr.attendance.read')
    or identity.has_permission('hr.attendance.manage')
  ) then
    raise exception 'missing permission: hr.schedule.read or hr.attendance.read'
      using errcode='42501';
  end if;
  if p_to < p_from then
    raise exception 'invalid actual break audit range' using errcode='22023';
  end if;
  if p_to-p_from > 62 then
    raise exception 'actual break audit range is limited to 62 days'
      using errcode='22023';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode='42501';
  end if;
  if not exists(select 1 from pg_catalog.pg_timezone_names z where z.name=v_tz) then
    raise exception 'business time zone is not configured' using errcode='22023';
  end if;

  with sessions as (
    select a.id,a.staff_id,a.branch_id,
           (a.clock_in at time zone v_tz)::date as local_date,
           a.clock_in,a.clock_out,a.break_started_at,a.break_ended_at,
           extract(epoch from (a.clock_out-a.clock_in))/60 as presence_minutes,
           case when a.break_started_at is not null and a.break_ended_at is not null
                then extract(epoch from (a.break_ended_at-a.break_started_at))/60
                else 0 end as recorded_break_minutes,
           extract(epoch from (a.clock_out-a.clock_in))/60 -
           case when a.break_started_at is not null and a.break_ended_at is not null
                then extract(epoch from (a.break_ended_at-a.break_started_at))/60
                else 0 end as actual_work_minutes
      from hr.attendance_sessions a
     where a.clock_out is not null
       and (a.clock_in at time zone v_tz)::date between p_from-7 and p_to
       and (p_branch_id is null or a.branch_id=p_branch_id)
       and hr.can_access_staff(a.staff_id)
  ), flagged as (
    select s.*,
      case
        when s.presence_minutes > 720 then 'presence_over_twelve_hours'
        when s.break_started_at is not null and s.break_ended_at is null
          then 'break_end_missing'
        when s.actual_work_minutes > 300 and s.break_started_at is null
          then 'required_break_missing'
        when s.actual_work_minutes > 300 and s.recorded_break_minutes < 30
          then 'required_break_under_thirty_minutes'
        when s.actual_work_minutes > 300 and s.break_started_at is not null
          and (extract(epoch from (s.break_started_at-s.clock_in))/60 > 300
               or extract(epoch from (s.clock_out-s.break_ended_at))/60 > 300)
          then 'continuous_work_exceeds_five_hours'
        else null
      end as reason_code
      from sessions s
     where (s.clock_out at time zone v_tz)::date between p_from-7 and p_to
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'session_id',f.id,
    'staff_id',f.staff_id,
    'staff_name',sm.full_name,
    'local_date',f.local_date,
    'reason_code',f.reason_code
  ) order by f.local_date,sm.full_name),'[]'::jsonb)
    into v_rows
    from flagged f
    join identity.staff_members sm on sm.id=f.staff_id
   where f.reason_code is not null;

  return coalesce(v_rows,'[]'::jsonb);
end;
$fn$;

revoke all on function public.admin_hr_actual_break_violations(date,date,uuid)
  from public,anon;
grant execute on function public.admin_hr_actual_break_violations(date,date,uuid)
  to authenticated;
comment on function public.admin_hr_actual_break_violations(date,date,uuid) is
  'Read-only Article 101 review of completed attendance sessions; the result does not determine worker freedom during a break and never blocks attendance.';
notify pgrst,'reload schema';
commit;
