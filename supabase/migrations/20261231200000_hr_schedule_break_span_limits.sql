-- HRSD Article 101 schedule guardrails for scheduled workplace presence.
-- The schedule schema stores total break minutes, not their exact timing, so
-- this verifies duration while the employer still has to place breaks on time.

create or replace function hr.enforce_schedule_break_and_span_limits()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_span_minutes numeric;
  v_required_break_minutes integer;
begin
  if new.status = 'cancelled' then
    return new;
  end if;
  v_span_minutes := extract(epoch from (new.scheduled_end - new.scheduled_start)) / 60;
  if v_span_minutes <= 0 or v_span_minutes > 720 then
    raise exception 'scheduled workplace presence cannot exceed twelve hours'
      using errcode = '22023';
  end if;

  -- A break is required after each five-hour block when the shift continues.
  -- Exact break placement is not available in this schema and remains an
  -- operational requirement; total duration here is a necessary floor only.
  v_required_break_minutes := greatest(0, ceil(v_span_minutes / 300)::integer - 1) * 30;
  if new.break_minutes < v_required_break_minutes then
    raise exception 'a shift longer than five hours needs at least thirty minutes of break per five-hour block'
      using errcode = '22023';
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_schedule_break_span_limits on hr.work_schedules;
create trigger tr_hr_schedule_break_span_limits
before insert or update of scheduled_start, scheduled_end, break_minutes, status
on hr.work_schedules
for each row execute function hr.enforce_schedule_break_and_span_limits();
revoke all on function hr.enforce_schedule_break_and_span_limits()
  from public, anon, authenticated;

comment on function hr.enforce_schedule_break_and_span_limits() is
  'Checks Article 101 scheduled presence <= 12 hours and minimum aggregate break duration. Break timing remains an employer duty because work_schedules stores only total break minutes.';
