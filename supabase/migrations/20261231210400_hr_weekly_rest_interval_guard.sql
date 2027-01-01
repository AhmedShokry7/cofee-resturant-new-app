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
  v_week_start timestamptz;
  v_week_end timestamptz;
  v_has_rest boolean;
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
    v_week_start := v_week::timestamp at time zone v_tz;
    v_week_end := (v_week + 7)::timestamp at time zone v_tz;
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
    ), clipped as (
      select greatest(starts_at,v_week_start) as starts_at,
             least(ends_at,v_week_end) as ends_at
        from shifts
       where starts_at < v_week_end and ends_at > v_week_start
    ), ordered as (
      select starts_at,ends_at,
             max(ends_at) over (
               order by starts_at,ends_at
               rows between unbounded preceding and 1 preceding
             ) as prior_covered_until
        from clipped
    )
    select
      (not exists(select 1 from clipped))
      or exists(
        select 1 from ordered
         where case when prior_covered_until is null
                    then starts_at - v_week_start
                    else starts_at - prior_covered_until
               end
               >= interval '24 hours'
      )
      or coalesce((select max(ends_at) from clipped),v_week_start) <= v_week_end - interval '24 hours'
      into v_has_rest;
    if not v_has_rest then
      raise exception 'published schedules must leave at least 24 consecutive hours of weekly rest'
        using errcode='23514';
    end if;
  end loop;
  return new;
end;
$fn$;

comment on function hr.enforce_weekly_rest_day() is
  'For every affected local calendar week, combines published schedules and recorded attendance and requires an actual 24-hour uncovered interval.';
notify pgrst,'reload schema';
commit;
