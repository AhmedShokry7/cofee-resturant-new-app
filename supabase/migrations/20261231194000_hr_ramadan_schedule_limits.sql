-- Explicitly tag selected Ramadan schedules and enforce the Article 98 daily
-- and weekly working-time limits on every tagged shift.
alter table hr.work_schedules
  add column if not exists ramadan_limit_applies boolean not null default false,
  add column if not exists ramadan_work_hour_standard text;
alter table hr.work_schedules
  drop constraint if exists work_schedules_ramadan_standard_valid;
alter table hr.work_schedules
  add constraint work_schedules_ramadan_standard_valid check (
    (not ramadan_limit_applies and ramadan_work_hour_standard is null)
    or (ramadan_limit_applies
        and ramadan_work_hour_standard is not null
        and ramadan_work_hour_standard in ('daily', 'weekly'))
  );

create index if not exists ix_hr_work_schedules_ramadan_staff_time
  on hr.work_schedules (staff_id, scheduled_start)
  where ramadan_limit_applies and status <> 'cancelled';

create or replace function hr.enforce_ramadan_schedule_limits()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_timezone text := hr.business_time_zone();
  v_standard text;
  v_start_local timestamp;
  v_end_local timestamp;
  v_week_start date;
  v_day_minutes numeric;
  v_week_minutes numeric;
  v_existing_day_minutes numeric;
  v_existing_week_minutes numeric;
  v_week_standard text;
begin
  v_standard := current_setting('hr.ramadan_schedule_limit', true);
  if new.status = 'cancelled' then
    return new;
  end if;

  if v_timezone is null or not exists (
    select 1 from pg_catalog.pg_timezone_names z where z.name = v_timezone
  ) then
    raise exception 'business time zone is not configured' using errcode = '22023';
  end if;
  v_start_local := new.scheduled_start at time zone v_timezone;
  v_end_local := new.scheduled_end at time zone v_timezone;
  v_week_start := date_trunc('week', v_start_local)::date;
  if coalesce(v_standard, '') not in ('daily', 'weekly')
     and new.ramadan_limit_applies then
    v_standard := new.ramadan_work_hour_standard;
  end if;
  if coalesce(v_standard, '') not in ('daily', 'weekly') then
    select s.ramadan_work_hour_standard
      into v_standard
      from hr.work_schedules s
     where s.staff_id = new.staff_id
       and s.ramadan_limit_applies
       and s.status <> 'cancelled'
       and (tg_op = 'INSERT' or s.id <> new.id)
       and date_trunc('week', s.scheduled_start at time zone v_timezone)::date = v_week_start
     limit 1;
  end if;
  if v_standard in ('daily', 'weekly') then
    new.ramadan_limit_applies := true;
    new.ramadan_work_hour_standard := v_standard;
  elseif not coalesce(new.ramadan_limit_applies, false) then
    return new;
  end if;
  if v_standard not in ('daily', 'weekly') then
    raise exception 'choose a daily or weekly Ramadan work-hour standard'
      using errcode = '22023';
  end if;
  if v_standard = 'daily'
     and v_start_local::date <> (v_end_local - interval '1 microsecond')::date then
    raise exception 'Ramadan-limited shifts must start and end on the same local day'
      using errcode = '22023';
  end if;

  v_day_minutes := extract(epoch from (new.scheduled_end - new.scheduled_start)) / 60
    - coalesce(new.break_minutes, 0);
  if v_day_minutes <= 0 or (v_standard = 'daily' and v_day_minutes > 360) then
    raise exception 'Ramadan work time cannot exceed six hours per day'
      using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.staff_id::text || ':' || v_week_start::text, 0)
  );

  select s.ramadan_work_hour_standard
    into v_week_standard
    from hr.work_schedules s
   where s.staff_id = new.staff_id
     and s.ramadan_limit_applies
     and s.status <> 'cancelled'
     and (tg_op = 'INSERT' or s.id <> new.id)
     and date_trunc('week', s.scheduled_start at time zone v_timezone)::date = v_week_start
   limit 1;
  if v_week_standard is not null and v_week_standard <> v_standard then
    raise exception 'one employee schedule week cannot mix daily and weekly Ramadan standards'
      using errcode = '22023';
  end if;

  if v_standard = 'daily' then
    select coalesce(sum(
      extract(epoch from (s.scheduled_end - s.scheduled_start)) / 60
        - s.break_minutes
    ), 0)
      into v_existing_day_minutes
      from hr.work_schedules s
     where s.staff_id = new.staff_id
       and s.status <> 'cancelled'
       and (tg_op = 'INSERT' or s.id <> new.id)
       and (s.scheduled_start at time zone v_timezone)::date = v_start_local::date;
    if v_existing_day_minutes + v_day_minutes > 360 then
      raise exception 'Ramadan work time cannot exceed six hours per day'
        using errcode = '22023';
    end if;
  end if;

  if v_standard = 'weekly' then
    select coalesce(sum(
      extract(epoch from (s.scheduled_end - s.scheduled_start)) / 60
        - s.break_minutes
    ), 0)
      into v_existing_week_minutes
      from hr.work_schedules s
     where s.staff_id = new.staff_id
       and s.status <> 'cancelled'
       and (tg_op = 'INSERT' or s.id <> new.id)
       and date_trunc('week', s.scheduled_start at time zone v_timezone)::date = v_week_start;
    v_week_minutes := v_existing_week_minutes + v_day_minutes;
    if v_week_minutes > 2160 then
      raise exception 'Ramadan work time cannot exceed thirty-six hours per week'
        using errcode = '22023';
    end if;
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_ramadan_schedule_limits on hr.work_schedules;
create trigger tr_hr_ramadan_schedule_limits
before insert or update of staff_id, branch_id, scheduled_start, scheduled_end,
  break_minutes, status, ramadan_limit_applies
on hr.work_schedules
for each row execute function hr.enforce_ramadan_schedule_limits();
revoke all on function hr.enforce_ramadan_schedule_limits()
  from public, anon, authenticated;

create or replace function public.admin_hr_save_schedule_with_ramadan_limit(
  p_staff_id uuid,
  p_branch_id uuid,
  p_start timestamptz,
  p_end timestamptz,
  p_break_minutes integer default 0,
  p_status text default 'draft',
  p_note text default null,
  p_id uuid default null,
  p_ramadan_standard text default 'daily'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if p_ramadan_standard not in ('daily', 'weekly') then
    raise exception 'invalid Ramadan work-hour standard' using errcode = '22023';
  end if;
  perform pg_catalog.set_config('hr.ramadan_schedule_limit', p_ramadan_standard, true);
  return public.admin_hr_save_schedule(
    p_staff_id, p_branch_id, p_start, p_end, p_break_minutes,
    p_status, p_note, p_id
  );
end;
$fn$;

create or replace function public.admin_hr_assign_shift_template_with_ramadan_limit(
  p_template_id uuid,
  p_staff_ids uuid[],
  p_branch_id uuid,
  p_from date,
  p_to date,
  p_status text default 'draft',
  p_note text default null,
  p_ramadan_standard text default 'daily'
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if p_ramadan_standard not in ('daily', 'weekly') then
    raise exception 'invalid Ramadan work-hour standard' using errcode = '22023';
  end if;
  perform pg_catalog.set_config('hr.ramadan_schedule_limit', p_ramadan_standard, true);
  return public.admin_hr_assign_shift_template(
    p_template_id, p_staff_ids, p_branch_id, p_from, p_to, p_status, p_note
  );
end;
$fn$;

revoke all on function public.admin_hr_save_schedule_with_ramadan_limit(
  uuid, uuid, timestamptz, timestamptz, integer, text, text, uuid, text
) from public, anon;
grant execute on function public.admin_hr_save_schedule_with_ramadan_limit(
  uuid, uuid, timestamptz, timestamptz, integer, text, text, uuid, text
) to authenticated;
revoke all on function public.admin_hr_assign_shift_template_with_ramadan_limit(
  uuid, uuid[], uuid, date, date, text, text, text
) from public, anon;
grant execute on function public.admin_hr_assign_shift_template_with_ramadan_limit(
  uuid, uuid[], uuid, date, date, text, text, text
) to authenticated;

create or replace function public.admin_hr_schedules(
  p_from date, p_to date, p_branch_id uuid default null, p_staff_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_rows jsonb;
begin
  v_rows := public.admin_hr_schedules_legacy_leave_conflict(
    p_from, p_to, p_branch_id, p_staff_id
  );
  return coalesce((
    select jsonb_agg(e.value || jsonb_build_object(
      'approved_leave_conflict',
      e.value->>'status' = 'published' and exists (
        select 1 from hr.leave_requests l
         where l.staff_id = (e.value->>'staff_id')::uuid
           and l.status = 'approved'
           and (e.value->>'date_local')::date between l.starts_on and l.ends_on
      ),
      'ramadan_limit_applies', coalesce((
        select s.ramadan_limit_applies
          from hr.work_schedules s
         where s.id = (e.value->>'id')::uuid
      ), false),
      'ramadan_work_hour_standard', (
        select s.ramadan_work_hour_standard
          from hr.work_schedules s
         where s.id = (e.value->>'id')::uuid
      )
    ) order by (e.value->>'scheduled_start')::timestamptz)
      from jsonb_array_elements(coalesce(v_rows, '[]'::jsonb)) e(value)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_schedules(date, date, uuid, uuid)
  from public, anon;
grant execute on function public.admin_hr_schedules(date, date, uuid, uuid)
  to authenticated;

comment on column hr.work_schedules.ramadan_limit_applies is
  'Explicit schedule-level Article 98 Ramadan limit marker; it records no religion attribute.';
comment on column hr.work_schedules.ramadan_work_hour_standard is
  'The explicitly selected Article 98 Ramadan work-hours basis: daily or weekly.';
comment on function public.admin_hr_save_schedule_with_ramadan_limit(
  uuid, uuid, timestamptz, timestamptz, integer, text, text, uuid, text
) is
  'Saves one explicitly Ramadan-limited shift, enforcing at most 6 work hours daily and 36 weekly.';
comment on function public.admin_hr_assign_shift_template_with_ramadan_limit(
  uuid, uuid[], uuid, date, date, text, text, text
) is
  'Applies a work pattern with the explicit Article 98 Ramadan daily and weekly limits.';
notify pgrst, 'reload schema';
