begin;

create or replace function public.admin_hr_weekly_rest_violations(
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
  v_me uuid;
  v_tz text := coalesce(nullif(hr.business_time_zone(),''),'Asia/Riyadh');
  v_rows jsonb;
begin
  v_me := hr.require_staff();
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
    raise exception 'invalid weekly rest audit range' using errcode='22023';
  end if;
  if p_to - p_from > 62 then
    raise exception 'weekly rest audit range is limited to 62 days'
      using errcode='22023';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode='42501';
  end if;
  if not exists(select 1 from pg_catalog.pg_timezone_names z where z.name=v_tz) then
    raise exception 'business time zone is not configured' using errcode='22023';
  end if;

  with weeks as (
    select d::date as week_start
      from generate_series(
        date_trunc('week',p_from::timestamp)-interval '7 days',
        date_trunc('week',p_to::timestamp),
        interval '7 days'
      ) d
     where (d::date + 7) <= (now() at time zone v_tz)::date
  ), staff_weeks as (
    select distinct a.staff_id,w.week_start
      from weeks w
      join hr.attendance_sessions a
        on a.clock_in < ((w.week_start + 7)::timestamp at time zone v_tz)
       and coalesce(a.clock_out,now()) > (w.week_start::timestamp at time zone v_tz)
       and (p_branch_id is null or a.branch_id=p_branch_id)
       and hr.can_access_staff(a.staff_id)
  ), intervals as (
    select sw.staff_id,sw.week_start,
           greatest(a.clock_in,sw.week_start::timestamp at time zone v_tz) as starts_at,
           least(coalesce(a.clock_out,now()),(sw.week_start+7)::timestamp at time zone v_tz) as ends_at
      from staff_weeks sw
      join hr.attendance_sessions a on a.staff_id=sw.staff_id
     where a.clock_in < ((sw.week_start+7)::timestamp at time zone v_tz)
       and coalesce(a.clock_out,now()) > (sw.week_start::timestamp at time zone v_tz)
       and (p_branch_id is null or a.branch_id=p_branch_id)
  ), ordered as (
    select staff_id,week_start,starts_at,ends_at,
           max(ends_at) over (
             partition by staff_id,week_start order by starts_at,ends_at
             rows between unbounded preceding and 1 preceding
           ) as prior_covered_until
      from intervals
  ), violations as (
    select sw.staff_id,sw.week_start
      from staff_weeks sw
     where not exists (
       select 1 from ordered o
        where o.staff_id=sw.staff_id and o.week_start=sw.week_start
          and case when o.prior_covered_until is null
                   then o.starts_at-(sw.week_start::timestamp at time zone v_tz)
                   else o.starts_at-o.prior_covered_until
              end >= interval '24 hours'
     )
       and coalesce((
         select max(i.ends_at) from intervals i
          where i.staff_id=sw.staff_id and i.week_start=sw.week_start
       ),sw.week_start::timestamp at time zone v_tz)
           > ((sw.week_start+7)::timestamp at time zone v_tz)-interval '24 hours'
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'staff_id',v.staff_id,
    'staff_name',sm.full_name,
    'week_start',v.week_start
  ) order by v.week_start,sm.full_name),'[]'::jsonb)
    into v_rows
    from violations v
    join identity.staff_members sm on sm.id=v.staff_id;

  return coalesce(v_rows,'[]'::jsonb);
end;
$fn$;

revoke all on function public.admin_hr_weekly_rest_violations(date,date,uuid)
  from public,anon;
grant execute on function public.admin_hr_weekly_rest_violations(date,date,uuid)
  to authenticated;
comment on function public.admin_hr_weekly_rest_violations(date,date,uuid) is
  'Read-only audit of completed local weeks where recorded attendance contained no 24-hour rest interval; never blocks attendance recording.';
notify pgrst,'reload schema';
commit;
