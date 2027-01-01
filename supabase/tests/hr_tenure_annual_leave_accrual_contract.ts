import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const lt = "00000000-0000-0000-0000-000000000001";
const senior = "00000000-0000-0000-0000-000000000011";
const transition = "00000000-0000-0000-0000-000000000012";
const junior = "00000000-0000-0000-0000-000000000013";
const exited = "00000000-0000-0000-0000-000000000014";
try {
  await db.exec(`create schema hr;create schema identity;
 create table hr.leave_policy_versions(id uuid primary key,leave_type_id uuid,status text,effective_from date,effective_to date,accrual_method text,annual_entitlement_days numeric,carryover_cap_days numeric,version integer);
 create table hr.leave_types(id uuid primary key,code text,tracks_balance boolean);
 create table hr.employment_records(staff_id uuid,hired_on date,terminated_on date);
 create table hr.leave_balances(staff_id uuid,leave_type_id uuid,year int,entitled_days numeric,used_days numeric default 0,unique(staff_id,leave_type_id,year));
 create table hr.leave_accrual_runs(staff_id uuid,leave_type_id uuid,year int,policy_version_id uuid,earned_days numeric,carried_days numeric,created_by uuid,unique(staff_id,leave_type_id,year));
 create function hr.require_permission(text) returns uuid language sql as $$select '00000000-0000-0000-0000-000000000099'::uuid$$;
 create function identity.manages_all_branches() returns boolean language sql as $$select true$$;
 create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
 insert into hr.leave_types values('${lt}','annual',true);
 insert into hr.leave_policy_versions values('00000000-0000-0000-0000-000000000002','${lt}','approved','2026-01-01','2026-12-31','service_day_prorated',21,0,1);
 insert into hr.employment_records values
 ('${senior}','2020-01-01',null),('${transition}','2021-07-01',null),
 ('${junior}','2026-07-01',null),('${exited}','2020-01-01','2026-06-30');`);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231191000_hr_tenure_annual_leave_accrual.sql",
        import.meta.url,
      ),
    ),
  );
  await db.query("select public.admin_hr_apply_leave_accrual($1::uuid,2026)", [
    lt,
  ]);
  const balances = await db.query<{ staff_id: string; entitled_days: number }>(
    "select staff_id,entitled_days from hr.leave_balances order by staff_id",
  );
  const get = (id: string) =>
    Number(balances.rows.find((r) => r.staff_id === id)?.entitled_days);
  if (get(senior) !== 30) {
    throw Error(`5+ years expected 30, received ${get(senior)}`);
  }
  if (get(transition) !== 25.54) {
    throw Error(
      `five-year transition expected 25.54, received ${get(transition)}`,
    );
  }
  if (get(junior) !== 10.59) {
    throw Error(`partial service expected 10.59, received ${get(junior)}`);
  }
  if (get(exited) !== 14.88) {
    throw Error(`terminated service expected 14.88, received ${get(exited)}`);
  }
  await db.exec(
    "update hr.leave_policy_versions set effective_to='2026-12-31',accrual_method='annual_upfront'; delete from hr.leave_accrual_runs; delete from hr.leave_balances",
  );
  await db.query(
    "select public.admin_hr_apply_leave_accrual($1::uuid,2026)",
    [lt],
  );
  const upfront = await db.query<{ staff_id: string; entitled_days: number }>(
    "select staff_id,entitled_days from hr.leave_balances where year=2026",
  );
  const upfrontDays = (id: string) =>
    Number(upfront.rows.find((r) => r.staff_id === id)?.entitled_days);
  if (
    upfrontDays(senior) !== 30 || upfrontDays(transition) !== 30 ||
    upfrontDays(junior) !== 21
  ) {
    throw Error("annual-upfront tenure entitlement was not applied");
  }
  console.log(
    "Annual leave tenure, anniversary transition, partial service, termination and upfront accrual passed",
  );
} finally {
  await db.close();
}

