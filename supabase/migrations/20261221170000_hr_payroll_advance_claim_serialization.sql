-- A row lock alone is insufficient for an advance claim: a waiter can resume
-- with the SELECT statement's earlier snapshot after another transaction has
-- committed a payroll line. Recheck the claim in a fresh statement after the
-- row lock is acquired and serialize per-advance claim decisions.
do $migration$
declare
  v_definition text := pg_get_functiondef(
    'public.admin_hr_generate_payroll(integer,integer,text)'::regprocedure
  );
  v_old text := $old$
    loop
      v_planned := least(
$old$;
  v_new text := $new$
    loop
      perform pg_advisory_xact_lock(hashtextextended(
        'hr.payroll.advance.claim:' || v_adv.id::text, 0));
      if exists (
        select 1
          from hr.payroll_line_items li
          join hr.payroll_runs claimed_run on claimed_run.id = li.payroll_run_id
         where li.source_type = 'salary_advance'
           and li.source_id = v_adv.id
           and claimed_run.status in ('calculated', 'approved')
           and claimed_run.id <> v_run.id
      ) then
        continue;
      end if;
      v_planned := least(
$new$;
  v_occurrences integer;
begin
  if position(v_new in v_definition) = 0 then
    v_occurrences := (
      length(v_definition) - length(replace(v_definition, v_old, ''))
    ) / length(v_old);
    if v_occurrences <> 1 then
      raise exception
        'admin_hr_generate_payroll advance loop differs from migration expectation';
    end if;
    execute replace(v_definition, v_old, v_new);
  end if;
end;
$migration$;

comment on function public.admin_hr_generate_payroll(integer, integer, text) is
  'Serializes same-period generation and rechecks each salary advance claim '
  'after the row lock so concurrent open payroll runs cannot claim one '
  'installment twice.';

notify pgrst, 'reload schema';
