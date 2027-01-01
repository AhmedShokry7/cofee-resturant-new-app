begin;

-- HRSD's current consolidated Arabic Labor Law keeps Article 101's workplace
-- presence ceiling at twelve hours per day. Correct the preceding local
-- migration without rewriting its history.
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
    'v_span[[:space:]]*>[[:space:]]*660',
    'v_span > 720',
    'g'
  );
  if v_patched = v_definition then
    if position('v_span > 720' in v_definition) = 0
       and position('v_span>720' in v_definition) = 0 then
      raise exception 'expected Article 101 schedule-span guard was not found';
    end if;
  else
    v_patched := replace(
      v_patched,
      'scheduled workplace presence cannot exceed eleven hours',
      'scheduled workplace presence cannot exceed twelve hours'
    );
    execute v_patched;
  end if;
end;
$patch_schedule$;

comment on function hr.enforce_schedule_break_and_span_limits() is
  'Limits scheduled workplace presence to 12 hours per day under Article 101, requires at least 30 minutes per needed break, and derives explicit break intervals so no planned continuous work block exceeds five hours.';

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
    'presence_minutes[[:space:]]*>[[:space:]]*660',
    'presence_minutes > 720',
    'g'
  );
  if v_patched = v_definition then
    if position('presence_minutes > 720' in v_definition) = 0
       and position('presence_minutes>720' in v_definition) = 0 then
      raise exception 'expected Article 101 actual-presence audit threshold was not found';
    end if;
  else
    v_patched := replace(
      v_patched,
      'presence_over_eleven_hours',
      'presence_over_twelve_hours'
    );
    execute v_patched;
  end if;
end;
$patch_actual_audit$;

comment on function public.admin_hr_actual_break_violations(date,date,uuid) is
  'Read-only branch-scoped review of recorded Article 101 breaks, continuous work over five hours, and workplace presence over the 12-hour daily limit. Results are review flags, not legal findings.';

notify pgrst, 'reload schema';
commit;
