-- Article 92/93 payroll deduction safeguards.
-- Keep the existing payroll workflows intact and patch only the exact
-- deduction decisions. Abort if the installed/local source has drifted.
--
-- The 50% ceiling applies to total recorded deductions. Recovery of employer loans/advances
-- is additionally capped at 10% of gross wage due per monthly run.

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
    raise exception 'HR deduction safeguard: payroll preview function is missing';
  end if;
  v_preview := pg_get_functiondef(v_preview_target);

  v_old := '  v_advance_total    numeric(12,2);';
  v_new := v_old || E'\n  v_deduction_50_cap numeric(12,2);\n  v_advance_10_cap   numeric(12,2);\n  v_advance_room     numeric(12,2);';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: payroll declaration changed; migration stopped';
  end if;
  v_generate := replace(v_generate, v_old, v_new);

  v_old := '    v_attendance := round(v_attendance + v_unpaid, 2);';
  v_new := v_old || E'\n    v_deduction_50_cap := round(v_gross * 0.50, 2);\n    v_advance_10_cap := round(v_gross * 0.10, 2);';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: payroll wage basis changed; migration stopped';
  end if;
  v_generate := replace(v_generate, v_old, v_new);

  v_old := 'round(v_gross + v_additions - v_attendance, 2) then';
  v_new := 'round(v_gross + v_additions - v_attendance, 2) or round(v_attendance + v_other_deductions + v_adj.amount, 2) > v_deduction_50_cap then';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: payroll adjustment guard changed; migration stopped';
  end if;
  v_generate := replace(v_generate, v_old, v_new);

  v_old := '      v_advance_amount := round(least(v_planned, v_remaining), 2);';
  v_new := E'      v_advance_room := greatest(0, least(\n        v_advance_10_cap - v_advance_total,\n        v_deduction_50_cap - (v_attendance\n                              + v_other_deductions + v_advance_total)));\n      v_advance_amount := round(least(v_planned, v_remaining, v_advance_room), 2);';
  if length(v_generate) - length(replace(v_generate, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: payroll advance guard changed; migration stopped';
  end if;
  v_generate := replace(v_generate, v_old, v_new);
  execute v_generate;

  v_old := '  v_advance_total numeric(12,2);';
  v_new := v_old || E'\n  v_deduction_50_cap numeric(12,2);\n  v_advance_10_cap numeric(12,2);\n  v_advance_room numeric(12,2);';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: preview declaration changed; migration stopped';
  end if;
  v_preview := replace(v_preview, v_old, v_new);

  v_old := '    v_attendance := round(v_att_base + v_unpaid, 2);';
  v_new := v_old || E'\n    v_deduction_50_cap := round(v_gross * 0.50, 2);\n    v_advance_10_cap := round(v_gross * 0.10, 2);';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: preview wage basis changed; migration stopped';
  end if;
  v_preview := replace(v_preview, v_old, v_new);

  v_old := 'round(v_gross + v_additions - v_attendance, 2) then';
  v_new := 'round(v_gross + v_additions - v_attendance, 2) or round(v_attendance + v_other_ded + v_adj_row.amount, 2) > v_deduction_50_cap then';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: preview adjustment guard changed; migration stopped';
  end if;
  v_preview := replace(v_preview, v_old, v_new);

  v_old := '      v_advance_amt := round(least(v_planned, v_remaining), 2);';
  v_new := E'      v_advance_room := greatest(0, least(\n        v_advance_10_cap - v_advance_total,\n        v_deduction_50_cap - (v_attendance\n                              + v_other_ded + v_advance_total)));\n      v_advance_amt := round(least(v_planned, v_remaining, v_advance_room), 2);';
  if length(v_preview) - length(replace(v_preview, v_old, '')) <> length(v_old) then
    raise exception 'HR deduction safeguard: preview advance guard changed; migration stopped';
  end if;
  v_preview := replace(v_preview, v_old, v_new);
  execute v_preview;
end;
$migration$;
