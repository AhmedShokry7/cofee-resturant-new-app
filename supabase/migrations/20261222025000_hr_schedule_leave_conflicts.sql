-- Serialize leave approvals and published schedule edits for an employee so
-- the two workflows cannot accept a conflicting state concurrently.
begin;

create index if not exists ix_hr_approved_leave_staff_dates
  on hr.leave_requests(staff_id, starts_on, ends_on)
  where status = 'approved';

create or replace function hr.prevent_schedule_on_approved_leave()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_tz text;
begin
  if new.status <> 'published' then return new; end if;
  perform pg_advisory_xact_lock(
    hashtextextended('hr.employee_calendar:' || new.staff_id::text, 0));
  v_tz := hr.business_time_zone();
  if exists (
    select 1 from hr.leave_requests r
     where r.staff_id = new.staff_id
       and r.status = 'approved'
       and (new.scheduled_start at time zone v_tz)::date between r.starts_on and r.ends_on
  ) then
    raise exception 'published schedule overlaps an approved leave request'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.prevent_schedule_on_approved_leave() from public, anon, authenticated;
drop trigger if exists tr_schedule_leave_conflict on hr.work_schedules;
create trigger tr_schedule_leave_conflict
  before insert or update of staff_id, scheduled_start, status on hr.work_schedules
  for each row execute function hr.prevent_schedule_on_approved_leave();

create or replace function hr.prevent_approval_over_published_schedule()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_tz text;
begin
  if new.status <> 'approved' or old.status = 'approved' then return new; end if;
  perform pg_advisory_xact_lock(
    hashtextextended('hr.employee_calendar:' || new.staff_id::text, 0));
  v_tz := hr.business_time_zone();
  if exists (
    select 1 from hr.work_schedules s
     where s.staff_id = new.staff_id
       and s.status = 'published'
       and (s.scheduled_start at time zone v_tz)::date between new.starts_on and new.ends_on
  ) then
    raise exception 'approved leave conflicts with a published work schedule'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.prevent_approval_over_published_schedule() from public, anon, authenticated;
drop trigger if exists tr_leave_schedule_conflict on hr.leave_requests;
create trigger tr_leave_schedule_conflict
  before update of status on hr.leave_requests
  for each row execute function hr.prevent_approval_over_published_schedule();

comment on function hr.prevent_schedule_on_approved_leave() is
  'Rejects publishing an employee shift on an approved leave date, serialized with leave approval.';
comment on function hr.prevent_approval_over_published_schedule() is
  'Rejects approving leave over a published employee shift, serialized with schedule publication.';
notify pgrst, 'reload schema';
commit;
