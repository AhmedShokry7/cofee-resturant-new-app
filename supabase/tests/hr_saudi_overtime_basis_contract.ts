import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const staff = "00000000-0000-0000-0000-000000000011";
const outside = "00000000-0000-0000-0000-000000000012";
try {
  await db.exec(`create role anon; create role authenticated; create schema hr;
create function hr.require_permission(text) returns uuid language plpgsql as $$
begin if current_setting('hr.finance.adjust',true) is distinct from 'true' then raise insufficient_privilege; end if; return '00000000-0000-0000-0000-000000000099'; end$$;
create function hr.assert_staff_access(uuid) returns void language plpgsql as $$
begin if $1 <> '${staff}'::uuid then raise insufficient_privilege; end if; end$$;
create table hr.compensations(staff_id uuid,effective_from date,effective_to date,
 created_at timestamptz,currency_code text,basic_salary numeric,housing_allowance numeric,
 transport_allowance numeric,other_allowance numeric);
insert into hr.compensations values
 ('${staff}','2026-01-01',null,now(),'SAR',4000,1000,500,500);`);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231192000_hr_saudi_overtime_basis.sql", import.meta.url,
  )));

  await db.exec("set role authenticated; set hr.finance.adjust='true'");
  const result = await db.query<{ overtime_hourly_rate: number; effective_monthly_wage: number }>(
    "select (public.admin_hr_overtime_basis($1::uuid,'2026-06-01')->>'overtime_hourly_rate')::numeric as overtime_hourly_rate, (public.admin_hr_overtime_basis($1::uuid,'2026-06-01')->>'effective_monthly_wage')::numeric as effective_monthly_wage",
    [staff],
  );
  if (Number(result.rows[0].effective_monthly_wage) !== 6000 || Number(result.rows[0].overtime_hourly_rate) !== 33.333333) {
    throw Error(`Unexpected Saudi overtime basis: ${JSON.stringify(result.rows[0])}`);
  }
  for (const [id, date] of [[outside, "2026-06-01"], [staff, "2025-12-31"]]) {
    try {
      await db.query("select public.admin_hr_overtime_basis($1::uuid,$2::date)", [id, date]);
      throw Error(`Expected scope or effective-date rejection for ${id}/${date}`);
    } catch (e) {
      if (e instanceof Error && e.message.startsWith("Expected scope")) throw e;
    }
  }
  await db.exec("reset role; set role authenticated; set hr.finance.adjust='false'");
  try {
    await db.query("select public.admin_hr_overtime_basis($1::uuid,'2026-06-01')", [staff]);
    throw Error("Missing finance permission was accepted");
  } catch (e) {
    if (e instanceof Error && e.message === "Missing finance permission was accepted") throw e;
  }
  await db.exec("reset role; set role anon");
  try {
    await db.query("select public.admin_hr_overtime_basis($1::uuid,'2026-06-01')", [staff]);
    throw Error("Anonymous execution was accepted");
  } catch (e) {
    if (e instanceof Error && e.message === "Anonymous execution was accepted") throw e;
  }
  console.log("Saudi overtime basis, effective compensation, branch scope and permission checks passed");
} finally {
  await db.close();
}
