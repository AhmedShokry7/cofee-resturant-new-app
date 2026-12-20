-- Generate concrete, editable employee shifts from a recurring weekday pattern.
-- The generated rows stay in hr.work_schedules and inherit its overlap guard.
create or replace function public.admin_hr_bulk_create_schedules(
  p_staff_ids      uuid[],
  p_branch_id      uuid,
  p_from           date,
  p_to             date,
  p_weekdays       smallint[],
  p_start_time     time without time zone,
  p_end_time       time without time zone,
  p_break_minutes  integer default 0,
  p_status         text default 'draft',
  p_note           text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_staff_ids uuid[];
  v_weekdays smallint[];
  v_staff_id uuid;
  v_occurrences integer;
  v_created integer := 0;
  v_status text := coalesce(nullif(btrim(coalesce(p_status, '')), ''), 'draft');
  v_duration interval;
begin
  v_me := hr.require_permission('hr.schedule.manage');

  select coalesce(array_agg(distinct staff_id order by staff_id), '{}'::uuid[])
    into v_staff_ids
    from unnest(coalesce(p_staff_ids, '{}'::uuid[])) as chosen(staff_id)
   where staff_id is not null;
  select coalesce(array_agg(distinct weekday order by weekday), '{}'::smallint[])
    into v_weekdays
    from unnest(coalesce(p_weekdays, '{}'::smallint[])) as chosen(weekday)
   where weekday is not null;

  if cardinality(v_staff_ids) = 0 or cardinality(v_staff_ids) > 50 then
    raise exception 'select between 1 and 50 employees' using errcode = '22023';
  end if;
  if cardinality(v_weekdays) = 0
     or exists (select 1 from unnest(v_weekdays) d where d < 1 or d > 7) then
    raise exception 'select valid weekdays' using errcode = '22023';
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 62 then
    raise exception 'invalid schedule date range' using errcode = '22023';
  end if;
  if p_start_time is null or p_end_time is null or p_start_time = p_end_time then
    raise exception 'invalid schedule times' using errcode = '22023';
  end if;
  v_duration := p_end_time - p_start_time;
  if v_duration <= interval '0' then
    v_duration := v_duration + interval '1 day';
  end if;
  if v_duration > interval '24 hours'
     or coalesce(p_break_minutes, 0) < 0
     or coalesce(p_break_minutes, 0) > 240
     or make_interval(mins => coalesce(p_break_minutes, 0)) >= v_duration then
    raise exception 'invalid shift or break length' using errcode = '22023';
  end if;
  if v_status not in ('draft', 'published') then
    raise exception 'invalid schedule status' using errcode = '22023';
  end if;
  if not identity.can_manage_branch(p_branch_id)
     or not exists (
       select 1 from core.branches b
        where b.id = p_branch_id and b.is_active
     ) then
    raise exception 'branch out of scope or inactive' using errcode = '42501';
  end if;

  foreach v_staff_id in array v_staff_ids loop
    perform hr.assert_staff_access(v_staff_id);
    if not exists (
      select 1
        from identity.staff_members sm
        left join hr.employment_records er on er.staff_id = sm.id
       where sm.id = v_staff_id
         and sm.status = 'active'
         and coalesce(er.employment_status, 'active') <> 'terminated'
    ) then
      raise exception 'employee not found or inactive' using errcode = 'P0002';
    end if;
  end loop;

  select count(*)::integer into v_occurrences
    from generate_series(p_from::timestamp, p_to::timestamp, interval '1 day') as d(day)
   where extract(isodow from d.day)::smallint = any(v_weekdays);
  if v_occurrences = 0 then
    raise exception 'no matching weekdays in the selected range' using errcode = '22023';
  end if;
  if v_occurrences * cardinality(v_staff_ids) > 500 then
    raise exception 'a schedule batch is limited to 500 shifts' using errcode = '22023';
  end if;

  with inserted as (
    insert into hr.work_schedules (
      staff_id, branch_id, scheduled_start, scheduled_end, break_minutes,
      status, note, created_by, updated_by
    )
    select
      staff.staff_id,
      p_branch_id,
      (dates.shift_day::date + p_start_time) at time zone hr.business_time_zone(),
      (dates.shift_day::date + p_end_time
        + case when p_end_time <= p_start_time
            then interval '1 day' else interval '0 day' end)
        at time zone hr.business_time_zone(),
      coalesce(p_break_minutes, 0),
      v_status,
      left(btrim(coalesce(p_note, '')), 500),
      v_me,
      v_me
    from unnest(v_staff_ids) as staff(staff_id)
    cross join generate_series(
      p_from::timestamp,
      p_to::timestamp,
      interval '1 day'
    ) as dates(shift_day)
    where extract(isodow from dates.shift_day)::smallint = any(v_weekdays)
    returning id
  )
  select count(*)::integer into v_created from inserted;

  perform identity.audit(
    'hr.schedule.bulk_create',
    'work_schedule_batch',
    null,
    null,
    jsonb_build_object(
      'staff_ids', v_staff_ids,
      'branch_id', p_branch_id,
      'from', p_from,
      'to', p_to,
      'weekdays', v_weekdays,
      'shifts_created', v_created,
      'status', v_status
    ),
    p_branch_id
  );

  return jsonb_build_object(
    'created_count', v_created,
    'staff_count', cardinality(v_staff_ids),
    'weekday_count', cardinality(v_weekdays),
    'status', v_status
  );
end;
$fn$;

revoke all on function public.admin_hr_bulk_create_schedules(
  uuid[], uuid, date, date, smallint[], time without time zone,
  time without time zone, integer, text, text
) from public, anon;
grant execute on function public.admin_hr_bulk_create_schedules(
  uuid[], uuid, date, date, smallint[], time without time zone,
  time without time zone, integer, text, text
) to authenticated;
