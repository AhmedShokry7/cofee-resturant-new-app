-- Article 91 limits an employer's monthly deduction for worker-caused loss or
-- damage to five days' wage. Apply this per employee and monthly payroll run.
do $migration$
declare
  v_generate text;
  v_preview text;
  v_preview_target regprocedure;
  v_old text;
  v_new text;
begin
  v_generate := pg_get_functiondef(
    'public.admin_hr_generate_payroll(integer,integer,text)'::regprocedure);
  v_preview_target := coalesce(
    to_regprocedure(
      'public.admin_hr_preview_payroll_legacy_employment_gap(integer,integer)'),
    to_regprocedure('public.admin_hr_preview_payroll(integer,integer)')
  );
  if v_preview_target is null then
    raise exception 'Article 91 guard: payroll preview function is missing';
  end if;
  v_preview := pg_get_functiondef(v_preview_target);

  v_old := '  v_cap              numeric(12,2);';
  v_new := v_old || E'\n  v_cashier_damage_5_day_cap numeric(12,2);';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: payroll declaration changed';
  end if;
  v_generate := replace(v_generate, v_old, v_new);
  v_old := '    v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);';
  v_new := v_old || E'\n    v_cashier_damage_5_day_cap := round(v_gross / 30.0 * 5.0, 2);';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: payroll wage basis changed';
  end if;
  v_generate := replace(v_generate, v_old, v_new);

  v_old := 'v_adj.amount > v_cap';
  v_new := 'v_adj.amount > least(v_cap, v_cashier_damage_5_day_cap)';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: payroll cashier cap changed';
  end if;
  v_generate := replace(v_generate, v_old, v_new);
  v_old := 'v_cap := round(v_cap - v_adj.amount, 2);';
  v_new := v_old || E'\n          v_cashier_damage_5_day_cap := round(v_cashier_damage_5_day_cap - v_adj.amount, 2);';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: payroll cashier cap consumption changed';
  end if;
  v_generate := replace(v_generate, v_old, v_new);
  execute v_generate;

  v_old := '  v_cap           numeric(12,2);';
  v_new := v_old || E'\n  v_cashier_damage_5_day_cap numeric(12,2);';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: preview declaration changed';
  end if;
  v_preview := replace(v_preview, v_old, v_new);
  v_old := '    v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);';
  v_new := v_old || E'\n    v_cashier_damage_5_day_cap := round(v_gross / 30.0 * 5.0, 2);';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: preview wage basis changed';
  end if;
  v_preview := replace(v_preview, v_old, v_new);

  v_old := 'v_adj_row.amount > v_cap';
  v_new := 'v_adj_row.amount > least(v_cap, v_cashier_damage_5_day_cap)';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: preview cashier cap changed';
  end if;
  v_preview := replace(v_preview, v_old, v_new);
  v_old := 'v_cap := round(v_cap - v_adj_row.amount, 2);';
  v_new := v_old || E'\n          v_cashier_damage_5_day_cap := round(v_cashier_damage_5_day_cap - v_adj_row.amount, 2);';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'Article 91 guard: preview cashier cap consumption changed';
  end if;
  v_preview := replace(v_preview, v_old, v_new);
  execute v_preview;
end;
$migration$;
