-- Read-only, self-scoped history for the existing HR self-service destination.
-- It combines leave and attendance-correction requests without exposing direct
-- access to either HR table.

create index if not exists ix_hr_leave_requests_staff_created
  on hr.leave_requests (staff_id, created_at desc, id desc);

create index if not exists ix_hr_attendance_corrections_staff_created
  on hr.attendance_corrections (staff_id, created_at desc, id desc);

create or replace function public.hr_my_requests()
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
    select jsonb_agg(request_row.payload
                     order by request_row.created_at desc, request_row.id desc)
      from (
        select l.id,
               l.created_at,
               jsonb_build_object(
                 'id', l.id,
                 'request_type', 'leave',
                 'status', l.status,
                 'created_at', l.created_at,
                 'created_at_local', hr.fmt_ts(l.created_at),
                 'type_name_ar', t.name_ar,
                 'type_name_en', t.name_en,
                 'starts_on', l.starts_on,
                 'ends_on', l.ends_on,
                 'days', (l.ends_on - l.starts_on + 1),
                 'reason', l.reason,
                 'reviewed_at', l.reviewed_at,
                 'reviewed_at_local',
                   case when l.reviewed_at is null then null
                        else hr.fmt_ts(l.reviewed_at) end,
                 'review_note', l.review_note
               ) as payload
          from hr.leave_requests l
          join hr.leave_types t on t.id = l.leave_type_id
         where l.staff_id = v_me

        union all

        select c.id,
               c.created_at,
               jsonb_build_object(
                 'id', c.id,
                 'request_type', 'attendance_correction',
                 'status', c.status,
                 'created_at', c.created_at,
                 'created_at_local', hr.fmt_ts(c.created_at),
                 'reason', c.reason,
                 'session_id', c.session_id,
                 'proposed_clock_in', c.proposed_clock_in,
                 'proposed_clock_out', c.proposed_clock_out,
                 'proposed_clock_in_local',
                   case when c.proposed_clock_in is null then null
                        else hr.fmt_ts(c.proposed_clock_in) end,
                 'proposed_clock_out_local',
                   case when c.proposed_clock_out is null then null
                        else hr.fmt_ts(c.proposed_clock_out) end,
                 'reviewed_at', c.reviewed_at,
                 'reviewed_at_local',
                   case when c.reviewed_at is null then null
                        else hr.fmt_ts(c.reviewed_at) end,
                 'review_note', c.review_note
               ) as payload
          from hr.attendance_corrections c
         where c.staff_id = v_me
      ) request_row
  ), '[]'::jsonb);
end;
$fn$;

comment on function public.hr_my_requests() is
  'Returns the authenticated staff member’s own leave and attendance-correction request history.';

revoke all on function public.hr_my_requests() from public, anon;
grant execute on function public.hr_my_requests() to authenticated;
