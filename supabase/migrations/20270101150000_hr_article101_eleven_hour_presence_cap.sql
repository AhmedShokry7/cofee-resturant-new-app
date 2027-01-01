begin;

-- Do not leave a future published shift silently outside the new legal cap.
do $schedule_rollout_gate$
begin
  if exists (
    select 1
      from hr.work_schedules s
     where s.status = 'published'
       and s.scheduled_end > clock_timestamp()
       and s.scheduled_end - s.scheduled_start > interval '11 hours'
  ) then
    raise exception 'a future published schedule exceeds the amended Article 101 11-hour presence limit; review and replace it before migration'
      using errcode = '23514';
  end if;
end;
$schedule_rollout_gate$;

-- The November 2025 HRSD consolidated Labor Law updates Article 101's
-- workplace-presence maximum from twelve hours to eleven hours per day.
do $patch_schedule$
declare
  v_definition text;
  v_patched text;
begin
  v_definition := pg_catalog.pg_get_functiondef(
    'hr.enforce_schedule_break_and_span_limits()'::regprocedure
  );
  v_patched := pg_catalog.regexp_replace(
    v_definition,
    'v_span[[:space:]]*>[[:space:]]*720',
    'v_span > 660',
    'g'
  );
  if v_patched = v_definition then
    if position('v_span > 660' in v_definition) = 0
       and position('v_span>660' in v_definition) = 0 then
      raise exception 'expected Article 101 schedule-span guard was not found';
    end if;
  else
    v_patched := replace(
      v_patched,
      'scheduled workplace presence cannot exceed twelve hours',
      'scheduled workplace presence cannot exceed eleven hours'
    );
    execute v_patched;
  end if;
end;
$patch_schedule$;

comment on function hr.enforce_schedule_break_and_span_limits() is
  'Limits scheduled workplace presence to 11 hours per day under amended Article 101, requires at least 30 minutes per needed break, and derives explicit break intervals so no planned continuous work block exceeds five hours.';

-- Keep the on-demand attendance audit aligned with the schedule guard. Its
-- reason code is versioned so Arabic/English clients can name the new limit.
do $patch_actual_audit$
declare
  v_definition text;
  v_patched text;
begin
  v_definition := pg_catalog.pg_get_functiondef(
    'public.admin_hr_actual_break_violations(date,date,uuid)'::regprocedure
  );
  v_patched := pg_catalog.regexp_replace(
    v_definition,
    'presence_minutes[[:space:]]*>[[:space:]]*720',
    'presence_minutes > 660',
    'g'
  );
  if v_patched = v_definition then
    if position('presence_minutes > 660' in v_definition) = 0
       and position('presence_minutes>660' in v_definition) = 0 then
      raise exception 'expected Article 101 actual-presence audit threshold was not found';
    end if;
  else
    v_patched := replace(
      v_patched,
      'presence_over_twelve_hours',
      'presence_over_eleven_hours'
    );
    execute v_patched;
  end if;
end;
$patch_actual_audit$;

comment on function public.admin_hr_actual_break_violations(date,date,uuid) is
  'Read-only branch-scoped review of recorded Article 101 breaks, continuous work over five hours, and workplace presence over the current 11-hour daily limit. Results are review flags, not legal findings.';

notify pgrst, 'reload schema';
commit;
