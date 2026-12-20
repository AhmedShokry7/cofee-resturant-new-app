-- Reusable weekly work patterns are authored once and assigned to staff for a
-- bounded effective period. Every generated shift remains editable in the
-- existing HR work schedule workflow.

alter table hr.shift_templates
  add column if not exists weekdays smallint[] not null
  default array[7, 1, 2, 3, 4]::smallint[];

alter table hr.shift_templates
  drop constraint if exists shift_templates_weekdays_valid;
alter table hr.shift_templates
  add constraint shift_templates_weekdays_valid check (
    cardinality(weekdays) between 1 and 7
    and weekdays <@ array[1, 2, 3, 4, 5, 6, 7]::smallint[]
  );

alter table hr.work_schedules
  add column if not exists shift_template_id uuid
  references hr.shift_templates(id) on delete restrict;

create or replace function public.admin_hr_shift_templates(
  p_branch_id uuid default null,
  p_include_archived boolean default false
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if not identity.has_permission('hr.schedule.read')
     and not identity.has_permission('hr.schedule.manage') then
    raise exception 'missing permission hr.schedule.read' using errcode = '42501';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', t.id,
      'name', t.name,
      'start_minute', t.start_minute,
      'end_minute', t.end_minute,
      'break_minutes', t.break_minutes,
      'weekdays', t.weekdays,
      'branch_id', t.branch_id,
      'is_archived', t.is_archived
    ) order by lower(t.name), t.id)
    from hr.shift_templates t
    where (not t.is_archived or coalesce(p_include_archived, false))
      and (
        (t.branch_id is null and identity.manages_all_branches())
        or (t.branch_id is not null and identity.can_manage_branch(t.branch_id))
      )
      and (p_branch_id is null or t.branch_id is null or t.branch_id = p_branch_id)
  ), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_save_schedule_template(
  p_id uuid,
  p_name text,
  p_branch_id uuid,
  p_weekdays smallint[],
  p_start_minute integer,
  p_end_minute integer,
  p_break_minutes integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_id uuid;
  v_name text := btrim(coalesce(p_name, ''));
  v_weekdays smallint[];
  v_duration integer;
  v_old jsonb;
begin
  v_me := hr.require_permission('hr.schedule.manage');
  if length(v_name) not between 1 and 80 then
    raise exception 'template name must be 1 to 80 characters' using errcode = '22023';
  end if;
  if p_start_minute is null or p_end_minute is null
     or p_start_minute not between 0 and 1439
     or p_end_minute not between 0 and 1439
     or p_start_minute = p_end_minute then
    raise exception 'invalid template time' using errcode = '22023';
  end if;
  v_duration := case when p_end_minute <= p_start_minute
    then p_end_minute + 1440 else p_end_minute end - p_start_minute;
  if coalesce(p_break_minutes, 0) < 0
     or coalesce(p_break_minutes, 0) > 240
     or coalesce(p_break_minutes, 0) >= v_duration then
    raise exception 'invalid template duration or break' using errcode = '22023';
  end if;

  select coalesce(array_agg(distinct weekday order by weekday), '{}'::smallint[])
    into v_weekdays
    from unnest(coalesce(p_weekdays, '{}'::smallint[])) as selected(weekday)
   where weekday is not null;
  if cardinality(v_weekdays) = 0
     or exists (select 1 from unnest(v_weekdays) d where d < 1 or d > 7) then
    raise exception 'select valid weekdays' using errcode = '22023';
  end if;
  if p_branch_id is null then
    if not identity.manages_all_branches() then
      raise exception 'global template requires all-branch scope' using errcode = '42501';
    end if;
  elsif not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  elsif not exists (
    select 1 from core.branches b where b.id = p_branch_id and b.is_active
  ) then
    raise exception 'branch is inactive' using errcode = 'P0002';
  end if;

  if p_id is null then
    insert into hr.shift_templates (
      name, start_minute, end_minute, break_minutes, weekdays,
      branch_id, created_by, updated_by
    ) values (
      v_name, p_start_minute, p_end_minute, coalesce(p_break_minutes, 0),
      v_weekdays, p_branch_id, v_me, v_me
    ) returning id into v_id;
  else
    select jsonb_build_object(
      'name', name,
      'start_minute', start_minute,
      'end_minute', end_minute,
      'break_minutes', break_minutes,
      'weekdays', weekdays,
      'branch_id', branch_id,
      'is_archived', is_archived
    ) into v_old
    from hr.shift_templates
    where id = p_id and not is_archived
      and (
        (branch_id is null and identity.manages_all_branches())
        or (branch_id is not null and identity.can_manage_branch(branch_id))
      )
    for update;
    if v_old is null then
      raise exception 'template not found or out of scope' using errcode = 'P0002';
    end if;
    update hr.shift_templates
       set name = v_name,
           start_minute = p_start_minute,
           end_minute = p_end_minute,
           break_minutes = coalesce(p_break_minutes, 0),
           weekdays = v_weekdays,
           branch_id = p_branch_id,
           updated_by = v_me,
           updated_at = now()
     where id = p_id
     returning id into v_id;
  end if;

  perform identity.audit(
    case when p_id is null then 'hr.schedule_template.create'
         else 'hr.schedule_template.update' end,
    'shift_template',
    v_id,
    v_old,
    jsonb_build_object(
      'name', v_name,
      'branch_id', p_branch_id,
      'weekdays', v_weekdays,
      'start_minute', p_start_minute,
      'end_minute', p_end_minute,
      'break_minutes', coalesce(p_break_minutes, 0)
    ),
    p_branch_id
  );

  return (
    select jsonb_build_object(
      'id', id,
      'name', name,
      'start_minute', start_minute,
      'end_minute', end_minute,
      'break_minutes', break_minutes,
      'weekdays', weekdays,
      'branch_id', branch_id,
      'is_archived', is_archived
    )
    from hr.shift_templates where id = v_id
  );
end;
$fn$;

create or replace function public.admin_hr_assign_shift_template(
  p_template_id uuid,
  p_staff_ids uuid[],
  p_branch_id uuid,
  p_from date,
  p_to date,
  p_status text default 'draft',
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_staff_ids uuid[];
  v_staff_id uuid;
  v_weekdays smallint[];
  v_start_minute smallint;
  v_end_minute smallint;
  v_break_minutes integer;
  v_template_branch_id uuid;
  v_time_zone text;
  v_occurrences integer;
  v_created integer := 0;
  v_status text := coalesce(nullif(btrim(coalesce(p_status, '')), ''), 'draft');
begin
  v_me := hr.require_permission('hr.schedule.manage');

  select coalesce(array_agg(distinct staff_id order by staff_id), '{}'::uuid[])
    into v_staff_ids
    from unnest(coalesce(p_staff_ids, '{}'::uuid[])) chosen(staff_id)
   where staff_id is not null;
  if cardinality(v_staff_ids) = 0 or cardinality(v_staff_ids) > 50 then
    raise exception 'select between 1 and 50 employees' using errcode = '22023';
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 62 then
    raise exception 'invalid schedule date range' using errcode = '22023';
  end if;
  if v_status not in ('draft', 'published') then
    raise exception 'invalid schedule status' using errcode = '22023';
  end if;

  select t.weekdays, t.start_minute, t.end_minute, t.break_minutes, t.branch_id
    into v_weekdays, v_start_minute, v_end_minute, v_break_minutes, v_template_branch_id
    from hr.shift_templates t
   where t.id = p_template_id and not t.is_archived
     and (
       (t.branch_id is null and identity.manages_all_branches())
       or (t.branch_id is not null and identity.can_manage_branch(t.branch_id))
     )
   for share;
  if not found then
    raise exception 'template not found or out of scope' using errcode = 'P0002';
  end if;
  if v_template_branch_id is not null and v_template_branch_id <> p_branch_id then
    raise exception 'template belongs to another branch' using errcode = '22023';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  select b.time_zone into v_time_zone
    from core.branches b
   where b.id = p_branch_id and b.is_active;
  if v_time_zone is null then
    raise exception 'branch not found or inactive' using errcode = 'P0002';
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
    from generate_series(p_from::timestamp, p_to::timestamp, interval '1 day') as dates(day)
   where extract(isodow from dates.day)::smallint = any(v_weekdays);
  if v_occurrences = 0 then
    raise exception 'no matching weekdays in the selected range' using errcode = '22023';
  end if;
  if v_occurrences * cardinality(v_staff_ids) > 500 then
    raise exception 'a schedule batch is limited to 500 shifts' using errcode = '22023';
  end if;

  with inserted as (
    insert into hr.work_schedules (
      staff_id, branch_id, scheduled_start, scheduled_end, break_minutes,
      status, note, shift_template_id, created_by, updated_by
    )
    select
      staff.staff_id,
      p_branch_id,
      (dates.shift_day::date + v_start_minute * interval '1 minute') at time zone v_time_zone,
      (
        dates.shift_day::date + v_end_minute * interval '1 minute'
        + case when v_end_minute <= v_start_minute
            then interval '1 day' else interval '0 day' end
      ) at time zone v_time_zone,
      v_break_minutes,
      v_status,
      left(btrim(coalesce(p_note, '')), 500),
      p_template_id,
      v_me,
      v_me
    from unnest(v_staff_ids) as staff(staff_id)
    cross join generate_series(p_from::timestamp, p_to::timestamp, interval '1 day') as dates(shift_day)
    where extract(isodow from dates.shift_day)::smallint = any(v_weekdays)
    returning id
  )
  select count(*)::integer into v_created from inserted;

  perform identity.audit(
    'hr.schedule_template.assign',
    'work_schedule_batch',
    null,
    null,
    jsonb_build_object(
      'template_id', p_template_id,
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

revoke all on function public.admin_hr_save_schedule_template(
  uuid, text, uuid, smallint[], integer, integer, integer
) from public, anon;
grant execute on function public.admin_hr_save_schedule_template(
  uuid, text, uuid, smallint[], integer, integer, integer
) to authenticated;

revoke all on function public.admin_hr_assign_shift_template(
  uuid, uuid[], uuid, date, date, text, text
) from public, anon;
grant execute on function public.admin_hr_assign_shift_template(
  uuid, uuid[], uuid, date, date, text, text
) to authenticated;

