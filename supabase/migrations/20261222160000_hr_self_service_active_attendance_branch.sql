-- A self-service attendance request may target an assigned branch only while
-- that branch is active. Keep this forward-only so the prior migration remains
-- immutable after the isolated replay.

create or replace function public.hr_my_attendance_branches()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid := hr.require_staff();
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', branch.id,
      'name_ar', branch.name_ar,
      'name_en', branch.name_en
    ) order by branch.name_ar, branch.id)
      from (
        select distinct b.id, b.name_ar, b.name_en
          from identity.staff_roles sr
          join core.branches b
            on b.id = sr.branch_id
           and b.is_active
         where sr.staff_id = v_me
           and sr.branch_id is not null
      ) branch
  ), '[]'::jsonb);
end;
$fn$;

comment on function public.hr_my_attendance_branches() is
  'Returns only active branches assigned to the authenticated employee for self-service attendance requests.';

revoke all on function public.hr_my_attendance_branches() from public, anon;
grant execute on function public.hr_my_attendance_branches() to authenticated;

create or replace function public.hr_request_missing_attendance(
  p_branch_id uuid,
  p_clock_in timestamptz,
  p_clock_out timestamptz default null,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid := hr.require_staff();
  v_branch uuid := p_branch_id;
  v_reason text := left(btrim(coalesce(p_reason, '')), 500);
  v_id uuid;
begin
  if v_branch is null then
    raise exception 'an attendance branch is required' using errcode = '22023';
  end if;
  if not exists (
    select 1
      from identity.staff_roles sr
      join core.branches b
        on b.id = sr.branch_id
       and b.is_active
     where sr.staff_id = v_me
       and sr.branch_id = v_branch
  ) then
    raise exception 'attendance branch is not active or outside the employee assignment'
      using errcode = '42501';
  end if;
  if p_clock_in is null then
    raise exception 'a missing attendance request needs a clock-in time'
      using errcode = '22023';
  end if;
  if p_clock_out is not null and p_clock_out <= p_clock_in then
    raise exception 'clock out must follow clock in' using errcode = '22023';
  end if;
  if v_reason = '' then
    raise exception 'an attendance correction needs a reason' using errcode = '22023';
  end if;

  insert into hr.attendance_corrections (
    staff_id, branch_id, session_id, proposed_clock_in, proposed_clock_out,
    reason, requested_by
  ) values (
    v_me, v_branch, null, p_clock_in, p_clock_out, v_reason, v_me
  )
  returning id into v_id;

  perform identity.audit(
    'hr.attendance.correction.request',
    'attendance_correction',
    v_id,
    null,
    jsonb_build_object(
      'staff_id', v_me,
      'session_id', null,
      'branch_id', v_branch,
      'proposed_clock_in', p_clock_in,
      'proposed_clock_out', p_clock_out
    ),
    v_branch
  );

  return jsonb_build_object(
    'id', v_id,
    'status', 'pending',
    'staff_id', v_me,
    'session_id', null,
    'branch_id', v_branch
  );
end;
$fn$;

comment on function public.hr_request_missing_attendance(uuid, timestamptz, timestamptz, text) is
  'Creates a pending self-service missing-attendance request for an explicitly assigned active branch; attendance changes only after independent review.';

revoke all on function public.hr_request_missing_attendance(uuid, timestamptz, timestamptz, text)
  from public, anon;
grant execute on function public.hr_request_missing_attendance(uuid, timestamptz, timestamptz, text)
  to authenticated;
