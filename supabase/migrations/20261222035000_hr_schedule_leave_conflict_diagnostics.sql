-- Keep schedule/leave conflicts visible to HR while preserving the approved
-- workflow. A conflict warning must not silently change payroll treatment.
begin;

drop trigger if exists tr_schedule_leave_conflict on hr.work_schedules;
drop trigger if exists tr_leave_schedule_conflict on hr.leave_requests;
drop function if exists hr.prevent_schedule_on_approved_leave();
drop function if exists hr.prevent_approval_over_published_schedule();
drop index if exists hr.ix_hr_approved_leave_staff_dates;

alter function public.admin_hr_schedules(date,date,uuid,uuid)
  rename to admin_hr_schedules_legacy_leave_conflict;
revoke all on function public.admin_hr_schedules_legacy_leave_conflict(date,date,uuid,uuid)
  from public, anon, authenticated;
create or replace function public.admin_hr_schedules(
  p_from date, p_to date, p_branch_id uuid default null, p_staff_id uuid default null
)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_rows jsonb;
begin
  v_rows := public.admin_hr_schedules_legacy_leave_conflict(p_from,p_to,p_branch_id,p_staff_id);
  return coalesce((
    select jsonb_agg(e.value || jsonb_build_object(
      'approved_leave_conflict',
      e.value->>'status' = 'published' and exists (
        select 1 from hr.leave_requests l
         where l.staff_id = (e.value->>'staff_id')::uuid
           and l.status = 'approved'
           and (e.value->>'date_local')::date between l.starts_on and l.ends_on
      )
    ) order by (e.value->>'scheduled_start')::timestamptz)
      from jsonb_array_elements(coalesce(v_rows,'[]'::jsonb)) e(value)
  ),'[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_schedules(date,date,uuid,uuid) from public, anon;
grant execute on function public.admin_hr_schedules(date,date,uuid,uuid) to authenticated;

alter function public.admin_hr_leave_requests(text,uuid)
  rename to admin_hr_leave_requests_legacy_schedule_conflict;
revoke all on function public.admin_hr_leave_requests_legacy_schedule_conflict(text,uuid)
  from public, anon, authenticated;
create or replace function public.admin_hr_leave_requests(
  p_status text default null, p_staff_id uuid default null
)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_rows jsonb;
begin
  v_rows := public.admin_hr_leave_requests_legacy_schedule_conflict(p_status,p_staff_id);
  return coalesce((
    select jsonb_agg(e.value || jsonb_build_object(
      'published_schedule_conflict', exists (
        select 1 from hr.work_schedules s
         where s.staff_id = (e.value->>'staff_id')::uuid
           and s.status = 'published'
           and (s.scheduled_start at time zone hr.business_time_zone())::date
                 between (e.value->>'starts_on')::date and (e.value->>'ends_on')::date
      )
    ) order by (e.value->>'created_at')::timestamptz desc)
      from jsonb_array_elements(coalesce(v_rows,'[]'::jsonb)) e(value)
  ),'[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_leave_requests(text,uuid) from public, anon;
grant execute on function public.admin_hr_leave_requests(text,uuid) to authenticated;

comment on function public.admin_hr_schedules(date,date,uuid,uuid) is
  'Returns the permission-scoped schedule list with an approved_leave_conflict diagnostic.';
comment on function public.admin_hr_leave_requests(text,uuid) is
  'Returns the permission-scoped leave list with a published_schedule_conflict diagnostic.';
notify pgrst, 'reload schema';
commit;
