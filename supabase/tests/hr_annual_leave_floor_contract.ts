import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const leave = "00000000-0000-0000-0000-000000000001";
try {
  await db.exec(`create role anon;create role authenticated;create schema hr;create schema extensions;
 create table hr.leave_types(id uuid primary key,code text unique,default_annual_days numeric);
 create table hr.leave_policy_versions(id uuid primary key,leave_type_id uuid references hr.leave_types(id),annual_entitlement_days numeric);
 insert into hr.leave_types values('${leave}','annual',null),('00000000-0000-0000-0000-000000000002','sick',null);
 insert into hr.leave_policy_versions values('00000000-0000-0000-0000-000000000003','${leave}',21);`);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231190000_hr_annual_leave_floor.sql",
        import.meta.url,
      ),
    ),
  );
  const check = await db.query<{ days: number }>(
    "select default_annual_days as days from hr.leave_types where code='annual'",
  );
  if (Number(check.rows[0].days) !== 21) throw Error("Annual default missing");
  async function rejected(query: string) {
    try {
      await db.exec(query);
      throw Error("subminimum annual entitlement accepted");
    } catch (e) {
      if (!(e instanceof Error) || !("code" in e) || e.code !== "23514") {
        throw e;
      }
    }
  }
  await rejected(
    `update hr.leave_types set default_annual_days=20 where code='annual'`,
  );
  await rejected(
    `insert into hr.leave_policy_versions values('00000000-0000-0000-0000-000000000004','${leave}',20)`,
  );
  await db.exec(
    `insert into hr.leave_policy_versions values('00000000-0000-0000-0000-000000000005','${leave}',30)`,
  );
  await db.exec(
    `insert into hr.leave_policy_versions values('00000000-0000-0000-0000-000000000006','00000000-0000-0000-0000-000000000002',0)`,
  );
  console.log(
    "Annual leave 21-day floor, 30-day policy, and non-annual leave cases passed",
  );
} finally {
  await db.close();
}

