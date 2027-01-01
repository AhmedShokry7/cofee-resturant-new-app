begin;

create or replace function hr.enforce_weekly_rest_day()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_tz text := coalesce(nullif(hr.business_time_zone(),''),'Asia/Riyadh');
  v_first_week date;
  v_last_week date;
  v_week date;
  v_work_days integer;
begin
  if new.status <> 'published' then return new; end if;
  if not exists(select 1 from pg_catalog.pg_timezone_names z where z.name=v_tz) then
    raise exception 'business time zone is not configured' using errcode='22023';
  end if;
  v_first_week := date_trunc('week',new.scheduled_start at time zone v_tz)::date;
  v_last_week := date_trunc('week',(new.scheduled_end - interval '1 microsecond') at time zone v_tz)::date;

  for v_week in
    select d::date from generate_series(v_first_week::timestamp,v_last_week::timestamp,interval '7 days') d
  loop
    with shifts as (
      select s.scheduled_start as starts_at,s.scheduled_end as ends_at
        from hr.work_schedules s
       where s.staff_id=new.staff_id and s.status='published'
         and (tg_op='INSERT' or s.id<>new.id)
      union all
      select new.scheduled_start,new.scheduled_end
       where new.status='published'
      union all
      select a.clock_in,coalesce(a.clock_out,now())
        from hr.attendance_sessions a
       where a.staff_id=new.staff_id
    ), work_dates as (
      select d::date as work_date
        from shifts s
        cross join lateral generate_series(
          greatest((s.starts_at at time zone v_tz)::date,v_week),
          least(((s.ends_at - interval '1 microsecond') at time zone v_tz)::date,v_week+6),
          interval '1 day'
        ) d
       where s.starts_at < ((v_week+7)::timestamp at time zone v_tz)
         and s.ends_at > (v_week::timestamp at time zone v_tz)
    )
    select count(distinct work_date)::integer into v_work_days from work_dates;
    if v_work_days > 6 then
      raise exception 'published schedules must leave a full weekly rest day (24 consecutive hours)'
        using errcode='23514';
    end if;
  end loop;
  return new;
end;
$fn$;

drop trigger if exists tr_work_schedule_weekly_rest on hr.work_schedules;
create trigger tr_work_schedule_weekly_rest
before insert or update of staff_id,scheduled_start,scheduled_end,status
on hr.work_schedules for each row execute function hr.enforce_weekly_rest_day();
revoke all on function hr.enforce_weekly_rest_day()
  from public, anon, authenticated;

comment on function hr.enforce_weekly_rest_day() is
  'For every affected local calendar week, prevents published schedules and actual attendance from covering all seven days. A full unscheduled calendar day provides at least 24 consecutive hours of weekly rest.';
notify pgrst,'reload schema';
commit;
