-- Keep the read-only payroll preview's net estimate aligned with generated
-- statements: approved additions increase gross and net before deductions.
-- Apply an exact one-line forward replacement so migration 314's missing-
-- employment preview fix stays intact.
do $migration$
declare
  v_definition text := pg_get_functiondef(
    'public.admin_hr_preview_payroll(integer,integer)'::regprocedure
  );
  v_old text := $old$
    v_remaining := round(v_gross - v_attendance - v_other_ded, 2);
$old$;
  v_new text := $new$
    v_remaining := round(v_gross + v_additions - v_attendance - v_other_ded, 2);
$new$;
begin
  if position(v_new in v_definition) > 0 then
    -- The period-proration migration already carries the corrected expression.
    null;
  elsif position(v_old in v_definition) > 0 then
    v_definition := replace(v_definition, v_old, v_new);
    execute v_definition;
  else
    raise exception
      'admin_hr_preview_payroll net expression differs from migration expectation';
  end if;
end;
$migration$;

comment on function public.admin_hr_preview_payroll(integer, integer) is
  'Read-only payroll preview. Approved additions are included in projected '
  'gross and net before deductions and advance recovery.';

notify pgrst, 'reload schema';
