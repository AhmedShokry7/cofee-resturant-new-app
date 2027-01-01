begin;

alter table hr.settings
  add column if not exists standard_work_hour_basis text,
  add column if not exists standard_work_hour_reference text,
  add column if not exists standard_work_hour_effective_on date;
alter table hr.settings
  drop constraint if exists hr_settings_standard_work_hour_policy_valid;
alter table hr.settings
  add constraint hr_settings_standard_work_hour_policy_valid check (
    (standard_work_hour_basis is null
      and standard_work_hour_reference is null
      and standard_work_hour_effective_on is null)
    or (standard_work_hour_basis in ('daily', 'weekly')
      and length(btrim(standard_work_hour_reference)) between 3 and 200
      and standard_work_hour_effective_on is not null)
  );

create or replace function public.admin_hr_schedule_work_hour_policy()
returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
declare v_policy hr.settings%rowtype;
begin
  perform hr.require_permission('hr.settings.manage');
  select * into v_policy from hr.settings where id = 1;
  return jsonb_build_object(
    'standard_work_hour_basis', v_policy.standard_work_hour_basis,
    'standard_work_hour_reference', v_policy.standard_work_hour_reference,
    'standard_work_hour_effective_on', v_policy.standard_work_hour_effective_on
  );
end;
$fn$;
revoke all on function public.admin_hr_schedule_work_hour_policy()
  from public, anon;
grant execute on function public.admin_hr_schedule_work_hour_policy()
  to authenticated;

create or replace function public.admin_hr_save_schedule_work_hour_policy(
  p_basis text,
  p_source_reference text,
  p_effective_on date
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_old hr.settings%rowtype;
  v_reference text := btrim(coalesce(p_source_reference, ''));
  v_tz text;
begin
  v_actor := hr.require_permission('hr.settings.manage');
  if p_basis is null or p_basis not in ('daily', 'weekly') or p_effective_on is null
     or length(v_reference) not between 3 and 200 then
    raise exception 'choose a daily or weekly legal work-hour basis and provide its policy reference and effective date'
      using errcode = '22023';
  end if;

  select * into v_old from hr.settings where id = 1 for update;
  v_tz := v_old.business_time_zone;
  if p_effective_on > (clock_timestamp() at time zone v_tz)::date then
    raise exception 'a future work-hour policy needs a versioned policy workflow'
      using errcode = '22023';
  end if;
  if p_basis = 'daily' then
    if exists (
      select 1 from hr.work_schedules s
       where s.status = 'published'
         and (s.scheduled_start at time zone v_tz)::date < p_effective_on
         and ((s.scheduled_end - interval '1 microsecond') at time zone v_tz)::date >= p_effective_on
    ) then
      raise exception 'a published shift cannot cross the work-hour policy effective date'
        using errcode = '23514';
    end if;
    if exists (
      select 1 from hr.work_schedules s
       where s.status = 'published'
         and (s.scheduled_start at time zone v_tz)::date >= p_effective_on
         and (s.scheduled_start at time zone v_tz)::date <>
             ((s.scheduled_end - interval '1 microsecond') at time zone v_tz)::date
    ) or exists (
      select 1
        from hr.work_schedules s
       where s.status = 'published'
         and (s.scheduled_start at time zone v_tz)::date >= p_effective_on
      group by s.staff_id, (s.scheduled_start at time zone v_tz)::date
      having sum(extract(epoch from (s.scheduled_end - s.scheduled_start)) / 60
                 - s.break_minutes) > 480
    ) then
      raise exception 'existing published schedules exceed the selected eight-hour daily basis'
        using errcode = '23514';
    end if;
  else
    if exists (
      select 1 from hr.work_schedules s
       where s.status = 'published'
         and (s.scheduled_start at time zone v_tz)::date < p_effective_on
         and ((s.scheduled_end - interval '1 microsecond') at time zone v_tz)::date >= p_effective_on
    ) then
      raise exception 'a published shift cannot cross the work-hour policy effective date'
        using errcode = '23514';
    end if;
    if exists (
      select 1 from hr.work_schedules s
       where s.status = 'published'
         and (s.scheduled_start at time zone v_tz)::date >= p_effective_on
         and date_trunc('week', s.scheduled_start at time zone v_tz)
             <> date_trunc('week', (s.scheduled_end - interval '1 microsecond') at time zone v_tz)
    ) or exists (
      select 1
        from hr.work_schedules s
       where s.status = 'published'
         and (s.scheduled_start at time zone v_tz)::date >= p_effective_on
      group by s.staff_id, date_trunc('week', s.scheduled_start at time zone v_tz)
      having sum(extract(epoch from (s.scheduled_end - s.scheduled_start)) / 60
                 - s.break_minutes) > 2880
    ) then
      raise exception 'existing published schedules exceed the selected forty-eight-hour weekly basis'
        using errcode = '23514';
    end if;
  end if;

  update hr.settings
     set standard_work_hour_basis = p_basis,
         standard_work_hour_reference = v_reference,
         standard_work_hour_effective_on = p_effective_on,
         updated_by = v_actor
   where id = 1;
  perform identity.audit(
    'hr.settings.standard_work_hour_basis', 'hr_settings', null,
    jsonb_build_object(
      'basis', v_old.standard_work_hour_basis,
      'source_reference', v_old.standard_work_hour_reference,
      'effective_on', v_old.standard_work_hour_effective_on
    ),
    jsonb_build_object(
      'basis', p_basis,
      'source_reference', v_reference,
      'effective_on', p_effective_on
    ), null
  );
  return jsonb_build_object(
    'standard_work_hour_basis', p_basis,
    'standard_work_hour_reference', v_reference,
    'standard_work_hour_effective_on', p_effective_on
  );
end;
$fn$;
revoke all on function public.admin_hr_save_schedule_work_hour_policy(text,text,date)
  from public, anon;
grant execute on function public.admin_hr_save_schedule_work_hour_policy(text,text,date)
  to authenticated;

create or replace function hr.enforce_standard_schedule_hours()
returns trigger
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_tz text := coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh');
  v_basis text;
  v_effective_on date;
  v_local_start timestamp;
  v_local_end timestamp;
  v_day date;
  v_week date;
  v_work_minutes numeric;
  v_existing_minutes numeric;
begin
  if new.status = 'cancelled' then return new; end if;
  select s.standard_work_hour_basis, s.standard_work_hour_effective_on
    into v_basis, v_effective_on
    from hr.settings s where s.id = 1 for share;
  if v_basis is null then
    if new.status = 'published' then
      raise exception 'configure the establishment daily or weekly work-hour policy before publishing schedules'
        using errcode = '23514';
    end if;
    return new;
  end if;
  if v_basis not in ('daily', 'weekly') then
    raise exception 'the establishment work-hour policy is invalid' using errcode = '23514';
  end if;
  if not exists (select 1 from pg_catalog.pg_timezone_names z where z.name = v_tz) then
    raise exception 'business time zone is not configured' using errcode = '22023';
  end if;

  v_local_start := new.scheduled_start at time zone v_tz;
  v_local_end := (new.scheduled_end - interval '1 microsecond') at time zone v_tz;
  if v_effective_on is not null and v_local_start::date < v_effective_on
     and v_local_end::date >= v_effective_on then
    raise exception 'a schedule cannot cross the work-hour policy effective date'
      using errcode = '23514';
  end if;
  if v_effective_on is null or v_local_start::date < v_effective_on then
    return new;
  end if;
  v_work_minutes := extract(epoch from (new.scheduled_end - new.scheduled_start)) / 60
    - coalesce(new.break_minutes, 0);
  if v_work_minutes <= 0 then
    raise exception 'actual scheduled work time must be positive' using errcode = '22023';
  end if;

  if v_basis = 'daily' then
    if v_local_start::date <> v_local_end::date then
      raise exception 'a daily work-hour basis cannot publish a shift across local days'
        using errcode = '23514';
    end if;
    v_day := v_local_start::date;
    perform pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended(new.staff_id::text || ':day:' || v_day::text, 0)
    );
    select coalesce(sum(
      extract(epoch from (s.scheduled_end - s.scheduled_start)) / 60 - s.break_minutes
    ), 0) into v_existing_minutes
      from hr.work_schedules s
     where s.staff_id = new.staff_id and s.status <> 'cancelled'
       and (tg_op = 'INSERT' or s.id <> new.id)
       and (s.scheduled_start at time zone v_tz)::date = v_day;
    if v_existing_minutes + v_work_minutes > 480 then
      raise exception 'actual scheduled work cannot exceed eight hours in a local day under the selected policy'
        using errcode = '23514';
    end if;
  else
    if date_trunc('week', v_local_start) <> date_trunc('week', v_local_end) then
      raise exception 'a weekly work-hour basis cannot publish a shift across local weeks'
        using errcode = '23514';
    end if;
    v_week := date_trunc('week', v_local_start)::date;
    perform pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended(new.staff_id::text || ':week:' || v_week::text, 0)
    );
    select coalesce(sum(
      extract(epoch from (s.scheduled_end - s.scheduled_start)) / 60 - s.break_minutes
    ), 0) into v_existing_minutes
      from hr.work_schedules s
     where s.staff_id = new.staff_id and s.status <> 'cancelled'
       and (tg_op = 'INSERT' or s.id <> new.id)
       and date_trunc('week', s.scheduled_start at time zone v_tz)::date = v_week;
    if v_existing_minutes + v_work_minutes > 2880 then
      raise exception 'actual scheduled work cannot exceed forty-eight hours in a local week under the selected policy'
        using errcode = '23514';
    end if;
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_standard_schedule_hours on hr.work_schedules;
create trigger tr_hr_standard_schedule_hours
before insert or update of staff_id, scheduled_start, scheduled_end,
  break_minutes, status on hr.work_schedules
for each row execute function hr.enforce_standard_schedule_hours();
revoke all on function hr.enforce_standard_schedule_hours()
  from public, anon, authenticated;
comment on function hr.enforce_standard_schedule_hours() is
  'Requires an explicitly recorded establishment work-hour policy before publication, then enforces its eight-hour daily or forty-eight-hour weekly actual-work basis. Evidence-only statutory exceptions do not bypass this guard.';

notify pgrst, 'reload schema';
commit;
