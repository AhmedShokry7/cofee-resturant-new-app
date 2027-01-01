import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const migration = await Deno.readTextFile(
  new URL(
    "../migrations/20261231195000_hr_sar_deduction_limits.sql",
    import.meta.url,
  ),
);

async function verifyPreviewTarget(useLegacyWrapper: boolean): Promise<void> {
  const db = new PGlite();
  const previewName = useLegacyWrapper
    ? "admin_hr_preview_payroll_legacy_employment_gap"
    : "admin_hr_preview_payroll";
  try {
    await db.exec(`
      create function public.admin_hr_generate_payroll(integer,integer,text default null)
      returns jsonb language plpgsql as $fn$
      declare
        v_advance_total    numeric(12,2);
        v_attendance numeric(12,2);
        v_unpaid numeric(12,2);
        v_gross numeric(12,2);
        v_additions numeric(12,2);
        v_adj record;
        v_other_deductions numeric(12,2);
        v_advance_amount numeric(12,2);
        v_planned numeric(12,2);
        v_remaining numeric(12,2);
        v_adv record;
      begin
        v_attendance := round(v_attendance + v_unpaid, 2);
        if v_adj.kind = 'deduction' then
          if round(v_other_deductions + v_adj.amount, 2)
               > round(v_gross + v_additions - v_attendance, 2) then
            null;
          end if;
        end if;
        v_other_deductions := round(v_other_deductions + v_adj.amount, 2);
        v_advance_amount := round(least(v_planned, v_remaining), 2);
        return '{}'::jsonb;
      end;
      $fn$;

      create function public.${previewName}(integer,integer)
      returns jsonb language plpgsql as $fn$
      declare
        v_advance_total numeric(12,2);
        v_attendance numeric(12,2);
        v_att_base numeric(12,2);
        v_unpaid numeric(12,2);
        v_gross numeric(12,2);
        v_additions numeric(12,2);
        v_adj_row record;
        v_other_ded numeric(12,2);
        v_advance_amt numeric(12,2);
        v_planned numeric(12,2);
        v_remaining numeric(12,2);
        v_adv record;
      begin
        v_attendance := round(v_att_base + v_unpaid, 2);
        if round(v_other_ded + v_adj_row.amount, 2)
             > round(v_gross + v_additions - v_attendance, 2) then
          null;
        end if;
        v_other_ded := round(v_other_ded + v_adj_row.amount, 2);
        v_advance_amt := round(least(v_planned, v_remaining), 2);
        return '{}'::jsonb;
      end;
      $fn$;
      ${
      useLegacyWrapper
        ? `
        create function public.admin_hr_preview_payroll(integer,integer)
        returns jsonb language sql as $wrapper$
          select public.admin_hr_preview_payroll_legacy_employment_gap($1,$2)
        $wrapper$;
      `
        : ""
    }
    `);
    await db.exec(migration);

    const defs = await db.query<{ name: string; body: string }>(`
      select p.proname as name, pg_get_functiondef(p.oid) as body
        from pg_proc p join pg_namespace n on n.oid=p.pronamespace
       where n.nspname='public' and p.proname in
         ('admin_hr_generate_payroll','${previewName}')`);
    if (defs.rows.length !== 2) {
      throw Error(`Expected generator and ${previewName}`);
    }
    for (const fn of defs.rows) {
      for (
        const required of [
          "v_deduction_50_cap",
          "v_advance_10_cap",
          "v_advance_room",
        ]
      ) {
        if (!fn.body.includes(required)) {
          throw Error(`${fn.name} lacks ${required}`);
        }
      }
      if (!fn.body.includes("least(v_planned, v_remaining, v_advance_room)")) {
        throw Error(`${fn.name} does not cap advance recovery`);
      }
      if (!fn.body.includes("v_gross + v_additions - v_attendance")) {
        throw Error(`${fn.name} lost the available-net deduction guard`);
      }
      if (!fn.body.includes("v_attendance + v_other_ded")) {
        throw Error(`${fn.name} lost the aggregate 50% wage guard`);
      }
      if (
        fn.body.includes(
          "v_other_deductions := round(v_other_deductions - v_adj.amount, 2)",
        )
      ) {
        throw Error(`${fn.name} subtracts an adjustment before it is claimed`);
      }
    }

    const generator = defs.rows.find((fn) =>
      fn.name === "admin_hr_generate_payroll"
    )!.body;
    if (
      generator.indexOf("if round(v_other_deductions + v_adj.amount") >
        generator.indexOf(
          "v_other_deductions := round(v_other_deductions + v_adj.amount",
        )
    ) {
      throw Error("Generator claims an adjustment before checking the caps");
    }
    const preview = defs.rows.find((fn) => fn.name === previewName)!.body;
    if (
      preview.indexOf("if round(v_other_ded + v_adj_row.amount") >
        preview.indexOf("v_other_ded := round(v_other_ded + v_adj_row.amount")
    ) {
      throw Error("Preview claims an adjustment before checking the caps");
    }
  } finally {
    await db.close();
  }
}

await verifyPreviewTarget(false);
await verifyPreviewTarget(true);
console.log(
  "Payroll deduction migration preserves net-pay guards, applies 50%/10% caps, and patches both direct and employment-gap preview shapes",
);
