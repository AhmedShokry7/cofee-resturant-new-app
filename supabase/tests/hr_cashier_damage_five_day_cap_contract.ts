import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
try {
  await db.exec(`
    create schema hr;
    create table hr.settings(cashier_deduction_allowed boolean, max_salary_deduction_percent numeric);
    insert into hr.settings values(true,100);
    create table hr.adjustments(id int,amount numeric,source_type text,reason text);
    insert into hr.adjustments values
      (1,200,'cashier_discrepancy','first case'),
      (2,400,'cashier_discrepancy','second case');
    create function public.admin_hr_generate_payroll(integer,integer,text)
    returns jsonb language plpgsql as $fn$
    declare
      v_cap              numeric(12,2);
      v_gross numeric := 3000;
      v_settings hr.settings%rowtype;
      v_adj record;
      v_accepted numeric := 0;
    begin
      select * into v_settings from hr.settings;
      v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);
      for v_adj in select * from hr.adjustments order by id loop
        if v_adj.source_type = 'cashier_discrepancy'
           and (not v_settings.cashier_deduction_allowed
                or v_adj.amount > v_cap) then
            continue;
        end if;
        if v_adj.source_type = 'cashier_discrepancy' then
          v_cap := round(v_cap - v_adj.amount, 2);
          v_accepted := v_accepted + v_adj.amount;
        end if;
      end loop;
      return jsonb_build_object('accepted',v_accepted);
    end;$fn$;
    create function public.admin_hr_preview_payroll_legacy_employment_gap(integer,integer)
    returns jsonb language plpgsql as $fn$
    declare
      v_cap           numeric(12,2);
      v_gross numeric := 3000;
      v_settings hr.settings%rowtype;
      v_adj_row record;
      v_lines jsonb := '[]'::jsonb;
    begin
      select * into v_settings from hr.settings;
      v_cap := round(v_gross * v_settings.max_salary_deduction_percent / 100.0, 2);
      for v_adj_row in select * from hr.adjustments order by id loop
        if v_adj_row.source_type = 'cashier_discrepancy'
           and (not v_settings.cashier_deduction_allowed
                or v_adj_row.amount > v_cap) then
            v_lines := v_lines || jsonb_build_object(
              'kind', 'deduction', 'state', 'cap_blocked',
              'label', left(v_adj_row.reason, 120), 'amount', v_adj_row.amount);
            continue;
        end if;
        if v_adj_row.source_type = 'cashier_discrepancy' then
          v_cap := round(v_cap - v_adj_row.amount, 2);
          v_lines := v_lines || jsonb_build_object('state','included','amount',v_adj_row.amount);
        end if;
      end loop;
      return v_lines;
    end;$fn$;
    create function public.admin_hr_preview_payroll(integer,integer)
    returns jsonb language sql as $fn$
      select public.admin_hr_preview_payroll_legacy_employment_gap($1,$2);
    $fn$;
  `);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231202000_hr_cashier_damage_five_day_cap.sql",
        import.meta.url,
      ),
    ),
  );

  const payroll = await db.query<{ accepted: string }>(
    "select (public.admin_hr_generate_payroll(2026,11,null)->>'accepted')::numeric as accepted",
  );
  if (Number(payroll.rows[0].accepted) !== 200) {
    throw Error(
      `Article 91 five-day ceiling did not cap the $500 monthly room: ${
        JSON.stringify(payroll.rows[0])
      }`,
    );
  }
  const preview = await db.query<{ value: unknown }>(
    "select public.admin_hr_preview_payroll(2026,11) as value",
  );
  const states = JSON.stringify(preview.rows[0].value);
  if (!states.includes("cap_blocked") || !states.includes("included")) {
    throw Error(
      "Payroll preview did not distinguish included and Article 91 capped damage deductions",
    );
  }
  console.log(
    "Article 91 contract passed: cashier-loss deductions stay within five daily wages and preview exposes capped items",
  );
} finally {
  await db.close();
}
