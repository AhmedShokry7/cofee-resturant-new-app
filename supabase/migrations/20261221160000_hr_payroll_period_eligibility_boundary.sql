-- Exclude employees who had no employment day inside a period even when their
-- employment record has no hire date. Keep unknown hire dates in missing_data
-- when the termination date overlaps the requested payroll period.
-- This is forward-only because the prior period-proration migration is already
-- part of the isolated upgrade path.
do $migration$
declare
  v_definition text;
  v_old text := $old$
     where e.hired_on is null
        or (e.hired_on <= v_period_end
          and (e.terminated_on is null or e.terminated_on >= v_start))
$old$;
  v_new text := $new$
     where (e.hired_on is null
            and (e.terminated_on is null or e.terminated_on >= v_start))
        or (e.hired_on <= v_period_end
            and (e.terminated_on is null or e.terminated_on >= v_start))
$new$;
  v_occurrences integer;
begin
  v_definition := pg_get_functiondef(
    'public.admin_hr_generate_payroll(integer,integer,text)'::regprocedure
  );
  if position(v_new in v_definition) = 0 then
    v_occurrences := (
      length(v_definition) - length(replace(v_definition, v_old, ''))
    ) / length(v_old);
    if v_occurrences <> 1 then
      raise exception
        'admin_hr_generate_payroll eligibility predicate changed unexpectedly';
    end if;
    execute replace(v_definition, v_old, v_new);
  end if;

  v_definition := pg_get_functiondef(
    'public.admin_hr_preview_payroll(integer,integer)'::regprocedure
  );
  if position(v_new in v_definition) = 0 then
    v_occurrences := (
      length(v_definition) - length(replace(v_definition, v_old, ''))
    ) / length(v_old);
    if v_occurrences <> 1 then
      raise exception
        'admin_hr_preview_payroll eligibility predicate changed unexpectedly';
    end if;
    execute replace(v_definition, v_old, v_new);
  end if;
end;
$migration$;

comment on function public.admin_hr_generate_payroll(integer, integer, text) is
  'Generates payroll for staff with employment dates overlapping the period. '
  'An unknown hire date is reported only when termination does not prove that '
  'the employee had no service days in the period.';
comment on function public.admin_hr_preview_payroll(integer, integer) is
  'Previews payroll for staff whose known or partially known employment '
  'dates overlap the selected period.';

notify pgrst, 'reload schema';
