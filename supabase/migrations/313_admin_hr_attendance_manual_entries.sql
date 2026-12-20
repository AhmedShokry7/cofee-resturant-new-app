-- Let attendance managers create audited, reviewable attendance entries.
-- The record itself is still written only by the existing review function.

comment on table hr.attendance_sessions is
  'Attendance sessions created by server-clock employee actions or approved '
  'manager requests. Historical times entered by managers are retained in the '
  'linked attendance_corrections review record and audit trail.';

update identity.permissions
   set description = 'Review and approve attendance corrections and submit new attendance records for staff in scope.'
 where code = 'hr.attendance.manage';

create or replace function public.admin_hr_attendance_staff()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
begin
  v_me := hr.require_permission('hr.attendance.manage');

  return jsonb_build_object(
    'time_zone', hr.business_time_zone(),
    'employees', coalesce((
      select jsonb_agg(jsonb_build_object(
        'staff_id', sm.id,
        'full_name', sm.full_name,
        'employee_number', e.employee_number,
        'branches', (
          select coalesce(jsonb_agg(jsonb_build_object(
            'id', b.id,
            'name_ar', b.name_ar,
            'name_en', b.name_en
          ) order by b.name_ar), '[]'::jsonb)
            from (
              select distinct b.id, b.name_ar, b.name_en
                from identity.staff_roles sr
                join core.branches b on b.id = sr.branch_id
               where sr.staff_id = sm.id
                 and b.is_active
                 and identity.can_manage_branch(b.id)
            ) b
        )
      ) order by sm.full_name, sm.id)
        from identity.staff_members sm
        left join hr.employment_records e on e.staff_id = sm.id
       where hr.can_access_staff(sm.id)
         and (sm.id <> v_me or hr.is_owner())
         and coalesce(e.employment_status, 'active') <> 'terminated'
         and exists (
           select 1
             from identity.staff_roles sr
             join core.branches b on b.id = sr.branch_id
            where sr.staff_id = sm.id
              and b.is_active
              and identity.can_manage_branch(b.id)
         )
    ), '[]'::jsonb)
  );
end;
$fn$;

comment on function public.admin_hr_attendance_staff() is
  'Employees and active branches available to an attendance manager for a '
  'manual attendance request. The function returns only staff in the caller''s '
  'scope and includes the business time zone used by attendance.';

revoke all on function public.admin_hr_attendance_staff() from public, anon;
grant execute on function public.admin_hr_attendance_staff() to authenticated;

create or replace function public.admin_hr_request_attendance_record(
  p_staff_id        uuid,
  p_branch_id       uuid,
  p_attendance_date date,
  p_clock_in        time without time zone,
  p_clock_out       time without time zone default null,
  p_reason          text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_reason text := left(btrim(coalesce(p_reason, '')), 500);
  v_clock_in timestamptz;
  v_clock_out timestamptz;
  v_id uuid;
  v_today date;
begin
  v_me := hr.require_permission('hr.attendance.manage');
  perform hr.assert_staff_access(p_staff_id);
  if p_staff_id = v_me and not hr.is_owner() then
    raise exception 'you cannot request a manual attendance entry for yourself'
      using errcode = '42501';
  end if;

  if p_attendance_date is null or p_clock_in is null then
    raise exception 'attendance date and clock-in time are required'
      using errcode = '22023';
  end if;
  if v_reason = '' then
    raise exception 'an attendance record needs a reason' using errcode = '22023';
  end if;
  if not exists (
    select 1
      from identity.staff_roles sr
      join core.branches b on b.id = sr.branch_id
     where sr.staff_id = p_staff_id
       and sr.branch_id = p_branch_id
       and b.is_active
       and identity.can_manage_branch(b.id)
  ) then
    raise exception 'employee branch is not available in your scope'
      using errcode = '42501';
  end if;

  v_today := (now() at time zone hr.business_time_zone())::date;
  if p_attendance_date > v_today then
    raise exception 'attendance date cannot be in the future'
      using errcode = '22023';
  end if;

  v_clock_in := make_timestamptz(
    extract(year from p_attendance_date)::integer,
    extract(month from p_attendance_date)::integer,
    extract(day from p_attendance_date)::integer,
    extract(hour from p_clock_in)::integer,
    extract(minute from p_clock_in)::integer,
    extract(second from p_clock_in)::double precision,
    hr.business_time_zone()
  );

  if p_clock_out is not null then
    v_clock_out := make_timestamptz(
      extract(year from p_attendance_date)::integer,
      extract(month from p_attendance_date)::integer,
      extract(day from p_attendance_date)::integer,
      extract(hour from p_clock_out)::integer,
      extract(minute from p_clock_out)::integer,
      extract(second from p_clock_out)::double precision,
      hr.business_time_zone()
    );
    if v_clock_out = v_clock_in then
      raise exception 'clock out must differ from clock in'
        using errcode = '22023';
    elsif v_clock_out < v_clock_in then
      v_clock_out := v_clock_out + interval '1 day';
    end if;
    if v_clock_out - v_clock_in > interval '24 hours' then
      raise exception 'attendance session cannot be longer than 24 hours'
        using errcode = '22023';
    end if;
  end if;

  if exists (
    select 1
      from hr.attendance_sessions s
     where s.staff_id = p_staff_id
       and s.clock_in < coalesce(v_clock_out, 'infinity'::timestamptz)
       and coalesce(s.clock_out, 'infinity'::timestamptz) > v_clock_in
  ) then
    raise exception 'attendance request overlaps an existing session'
      using errcode = '23505';
  end if;
  if exists (
    select 1
      from hr.attendance_corrections c
     where c.staff_id = p_staff_id
       and c.session_id is null
       and c.status = 'pending'
       and c.proposed_clock_in < coalesce(
         v_clock_out,
         'infinity'::timestamptz
       )
       and coalesce(c.proposed_clock_out, 'infinity'::timestamptz) > v_clock_in
  ) then
    raise exception 'an overlapping attendance request is already pending'
      using errcode = '23505';
  end if;

  insert into hr.attendance_corrections (
    staff_id, branch_id, session_id, proposed_clock_in, proposed_clock_out,
    reason, requested_by
  ) values (
    p_staff_id, p_branch_id, null, v_clock_in, v_clock_out, v_reason, v_me
  )
  returning id into v_id;

  perform identity.audit(
    'hr.attendance.record.request',
    'attendance_correction',
    v_id,
    null,
    jsonb_build_object(
      'staff_id', p_staff_id,
      'branch_id', p_branch_id,
      'clock_in', v_clock_in,
      'clock_out', v_clock_out,
      'reason', v_reason
    ),
    p_branch_id
  );

  return jsonb_build_object(
    'id', v_id,
    'status', 'pending',
    'staff_id', p_staff_id,
    'branch_id', p_branch_id
  );
end;
$fn$;

comment on function public.admin_hr_request_attendance_record(
  uuid, uuid, date, time without time zone, time without time zone, text
) is
  'Requests a new attendance record in the business time zone. It remains a '
  'pending correction until an authorized manager approves it.';

revoke all on function public.admin_hr_request_attendance_record(
  uuid, uuid, date, time without time zone, time without time zone, text
) from public, anon;
grant execute on function public.admin_hr_request_attendance_record(
  uuid, uuid, date, time without time zone, time without time zone, text
) to authenticated;
