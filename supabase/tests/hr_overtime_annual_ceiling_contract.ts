import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const worker = "00000000-0000-0000-0000-000000000011";
const other = "00000000-0000-0000-0000-000000000012";
try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema hr; create schema identity;
    create table identity.staff_members(id uuid primary key);
    insert into identity.staff_members values('${worker}'),('${other}');
    create table hr.adjustments(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      kind text not null, quantity numeric(10,2), effective_date date not null,
      status text not null
    );
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101141000_hr_overtime_annual_ceiling.sql",
    import.meta.url,
  )));

  await db.exec(`insert into hr.adjustments(staff_id,kind,quantity,effective_date,status)
    values ('${worker}','overtime',700,'2026-02-01','approved'),
           ('${worker}','overtime',20,'2026-11-01','pending'),
           ('${worker}','overtime',400,'2025-12-31','approved'),
           ('${other}','overtime',700,'2026-03-01','approved')`);
  const reject = async (sql: string, params: unknown[] = []) => {
    try { await db.query(sql, params); } catch { return; }
    throw new Error("Overtime ceiling contract expected rejection");
  };
  await reject(`insert into hr.adjustments(staff_id,kind,quantity,effective_date,status)
    values ('${worker}','overtime',0.01,'2026-12-01','pending')`);
  await reject(`insert into hr.adjustments(staff_id,kind,quantity,effective_date,status)
    values ('${worker}','overtime',1,'2026-12-01','pending')`);
  await reject(`insert into hr.adjustments(staff_id,kind,quantity,effective_date,status)
    values ('${worker}','overtime',1,'2026-12-01','approved')`);
  await reject(`insert into hr.adjustments(staff_id,kind,quantity,effective_date,status)
    values ('${worker}','overtime',null,'2026-12-01','pending')`);
  await db.exec(`insert into hr.adjustments(staff_id,kind,quantity,effective_date,status)
    values ('${worker}','bonus',100,'2026-12-01','pending'),
           ('${worker}','overtime',680,'2026-01-01','cancelled')`);
  const acl = await db.query<{ anon_exec: boolean; auth_exec: boolean }>(`
    select has_function_privilege('anon','hr.guard_annual_overtime_hours()','execute') anon_exec,
           has_function_privilege('authenticated','hr.guard_annual_overtime_hours()','execute') auth_exec`);
  if (acl.rows[0].anon_exec || acl.rows[0].auth_exec) {
    throw new Error("Overtime guard function must not be directly executable");
  }
  console.log("Annual overtime ceiling contract passed: pending/approved reservation, year and worker isolation, required hours, and ACL");
} finally {
  await db.close();
}
