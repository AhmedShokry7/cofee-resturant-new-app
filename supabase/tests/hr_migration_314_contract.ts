import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
try {
  await db.exec(`create schema identity; create schema hr;
 create table identity.staff_members(id uuid primary key,status text);
 create table hr.employment_records(staff_id uuid,employment_status text);
 create table hr.compensations(staff_id uuid,effective_from date,effective_to date);
 create function public.admin_hr_preview_payroll(integer,integer) returns jsonb language plpgsql as $fn$
 declare v_period_end date := current_date; v_start date := current_date; v_missing jsonb;
 begin
 select jsonb_agg(jsonb_build_object(
   'staff_id',sm.id, 'reason', 'no compensation covering the period')) into v_missing
    from identity.staff_members sm
    join hr.employment_records e on e.staff_id = sm.id
   where sm.status = 'active'
     and coalesce(e.employment_status, 'active') <> 'terminated'
     and not exists (
       select 1 from hr.compensations c
        where c.staff_id = sm.id
          and c.effective_from <= v_period_end
          and (c.effective_to is null or c.effective_to >= v_start)
     );
 return jsonb_build_object('missing_data',coalesce(v_missing,'[]'::jsonb));
 end;$fn$;`);
  const migration = await Deno.readTextFile(
    new URL(
      "../migrations/314_hr_payroll_missing_employment_preview.sql",
      import.meta.url,
    ),
  );
  await db.exec(migration);
  const def = await db.query<{ definition: string }>(
    "select pg_get_functiondef('public.admin_hr_preview_payroll(integer,integer)'::regprocedure) as definition",
  );
  if (
    !def.rows[0].definition.includes("no employment record") ||
    !def.rows[0].definition.includes("left join hr.employment_records")
  ) throw Error("Migration did not add missing employment handling");
  await db.exec(`
    insert into identity.staff_members(id,status) values
      ('00000000-0000-0000-0000-000000000031','active'),
      ('00000000-0000-0000-0000-000000000032','active'),
      ('00000000-0000-0000-0000-000000000033','active');
    insert into hr.employment_records(staff_id,employment_status) values
      ('00000000-0000-0000-0000-000000000032','active'),
      ('00000000-0000-0000-0000-000000000033','active');
    insert into hr.compensations(staff_id,effective_from,effective_to) values
      ('00000000-0000-0000-0000-000000000033',current_date - 1,null);
  `);
  const preview = await db.query<{ staff_id: string; reason: string }>(`
    select item->>'staff_id' as staff_id, item->>'reason' as reason
      from jsonb_array_elements(
        public.admin_hr_preview_payroll(2026,12)->'missing_data'
      ) as item
  `);
  const missingEmployment = preview.rows.filter(
    (row) => row.reason === "no employment record",
  );
  const missingCompensation = preview.rows.filter(
    (row) => row.reason === "no compensation covering the period",
  );
  if (
    missingEmployment.length !== 1 ||
    missingEmployment[0].staff_id !== "00000000-0000-0000-0000-000000000031" ||
    missingCompensation.length !== 1 ||
    missingCompensation[0].staff_id !==
      "00000000-0000-0000-0000-000000000032" ||
    preview.rows.some(
      (row) => row.staff_id === "00000000-0000-0000-0000-000000000033",
    )
  ) {
    throw Error(
      "314 preview did not distinguish missing employment/compensation from covered staff",
    );
  }
  const comment = await db.query<{ comment: string | null }>(`
    select obj_description(
      'public.admin_hr_preview_payroll(integer,integer)'::regprocedure,
      'pg_proc'
    ) as comment
  `);
  if (
    comment.rows[0].comment !==
      "Permission-scoped preview; active staff without an employment record are listed as missing data and remain ineligible."
  ) {
    throw Error(
      "314 preview contract comment does not describe its fail-closed behavior",
    );
  }
  console.log(
    "314 transformation, missing-data behavior, and contract comment passed",
  );
} finally {
  await db.close();
}
