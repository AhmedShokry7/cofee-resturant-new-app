-- Keep manual attendance requests reviewable by an independent manager,
-- serialize overlapping pending attendance requests, and expose active staff
-- without an employment record in the scoped payroll preview.
begin;

create or replace function hr.prevent_overlapping_attendance_requests()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.status <> 'pending' or new.proposed_clock_in is null then return new; end if;
  perform pg_advisory_xact_lock(
    hashtextextended('hr.attendance_request:' || new.staff_id::text, 0));
  if exists (
    select 1 from hr.attendance_sessions s
     where s.staff_id = new.staff_id
       and s.clock_in < coalesce(new.proposed_clock_out, 'infinity'::timestamptz)
       and coalesce(s.clock_out, 'infinity'::timestamptz) > new.proposed_clock_in
  ) then
    raise exception 'attendance request overlaps an existing session' using errcode = '23505';
  end if;
  if exists (
    select 1 from hr.attendance_corrections c
     where c.id <> new.id and c.staff_id = new.staff_id
       and c.status = 'pending' and c.proposed_clock_in is not null
       and c.proposed_clock_in < coalesce(new.proposed_clock_out, 'infinity'::timestamptz)
       and coalesce(c.proposed_clock_out, 'infinity'::timestamptz) > new.proposed_clock_in
  ) then
    raise exception 'an overlapping attendance request is already pending' using errcode = '23505';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.prevent_overlapping_attendance_requests() from public, anon, authenticated;
drop trigger if exists tr_attendance_request_overlap_guard on hr.attendance_corrections;
create trigger tr_attendance_request_overlap_guard
  before insert or update of staff_id, proposed_clock_in, proposed_clock_out, status
  on hr.attendance_corrections
  for each row execute function hr.prevent_overlapping_attendance_requests();

alter function public.admin_hr_review_attendance_correction(uuid,boolean,text)
  rename to admin_hr_review_attendance_correction_legacy_maker_check;
revoke all on function public.admin_hr_review_attendance_correction_legacy_maker_check(uuid,boolean,text)
  from public, anon, authenticated;
create or replace function public.admin_hr_review_attendance_correction(
  p_correction_id uuid, p_approve boolean, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_staff_id uuid; v_requested_by uuid;
begin
  v_me := hr.require_permission('hr.attendance.manage');
  select c.staff_id, c.requested_by into v_staff_id, v_requested_by
    from hr.attendance_corrections c where c.id = p_correction_id;
  if not found then raise exception 'attendance correction not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_staff_id);
  if v_requested_by = v_me then
    raise exception 'the attendance request preparer cannot review it' using errcode = '42501';
  end if;
  return public.admin_hr_review_attendance_correction_legacy_maker_check(
    p_correction_id, p_approve, p_note);
end;
$fn$;
revoke all on function public.admin_hr_review_attendance_correction(uuid,boolean,text) from public, anon;
grant execute on function public.admin_hr_review_attendance_correction(uuid,boolean,text) to authenticated;

alter function public.admin_hr_preview_payroll(integer,integer)
  rename to admin_hr_preview_payroll_legacy_employment_gap;
revoke all on function public.admin_hr_preview_payroll_legacy_employment_gap(integer,integer)
  from public, anon, authenticated;
create or replace function public.admin_hr_preview_payroll(
  p_period_year integer, p_period_month integer
)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_preview jsonb; v_unregistered jsonb;
begin
  v_preview := public.admin_hr_preview_payroll_legacy_employment_gap(
    p_period_year, p_period_month);
  select coalesce(jsonb_agg(jsonb_build_object(
    'staff_id', sm.id,
    'staff_name', sm.full_name,
    'employee_number', e.employee_number,
    'reason', 'no employment record'
  ) order by sm.full_name, sm.id), '[]'::jsonb)
  into v_unregistered
  from identity.staff_members sm
  left join hr.employment_records e on e.staff_id = sm.id
  where sm.status = 'active'
    and e.staff_id is null
    and hr.can_access_staff(sm.id)
    and not exists (
      select 1 from jsonb_array_elements(coalesce(v_preview->'missing_data','[]'::jsonb)) m
       where m->>'staff_id' = sm.id::text
    );
  return jsonb_set(v_preview, '{missing_data}',
    coalesce(v_preview->'missing_data','[]'::jsonb) || v_unregistered, true);
end;
$fn$;
revoke all on function public.admin_hr_preview_payroll(integer,integer) from public, anon;
grant execute on function public.admin_hr_preview_payroll(integer,integer) to authenticated;

comment on function public.admin_hr_preview_payroll(integer,integer) is
  'Permission-scoped preview; active staff without an employment record are listed as missing data and remain ineligible.';
notify pgrst, 'reload schema';
commit;
