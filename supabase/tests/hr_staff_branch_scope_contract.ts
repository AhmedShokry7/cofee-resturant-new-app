import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const source = await Deno.readTextFile(
  new URL("../migrations/212_hr_workforce.sql", import.meta.url),
);
const start = source.indexOf(
  "create or replace function hr.can_access_staff(p_staff_id uuid)",
);
const end = source.indexOf("$fn$;", start) + 5;
if (start < 0 || end < 5) throw Error("Staff scope function missing");
const actualFunction = source.slice(start, end);
const db = new PGlite();
try {
  await db.exec(`create schema auth; create schema identity; create schema hr;
  create table identity.staff_members(id uuid primary key,user_id uuid,status text);
  create table identity.staff_roles(staff_id uuid,branch_id uuid);
  create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('test.user_id',true),'')::uuid$$;
  create function identity.manages_all_branches() returns boolean language sql stable as $$select current_setting('test.all_branches',true) = 'true'$$;`);
  await db.exec(actualFunction);
  const a = "00000000-0000-0000-0000-000000000001";
  const b = "00000000-0000-0000-0000-000000000002";
  const manager = "00000000-0000-0000-0000-000000000011";
  const colleague = "00000000-0000-0000-0000-000000000012";
  const other = "00000000-0000-0000-0000-000000000013";
  const both = "00000000-0000-0000-0000-000000000014";
  await db.exec(`insert into identity.staff_members values
    ('${manager}','00000000-0000-0000-0000-000000000021','active'),
    ('${colleague}','00000000-0000-0000-0000-000000000022','active'),
    ('${other}','00000000-0000-0000-0000-000000000023','active'),
    ('${both}','00000000-0000-0000-0000-000000000024','active');
    insert into identity.staff_roles values
    ('${manager}','${a}'),('${colleague}','${a}'),('${other}','${b}'),('${both}','${a}'),('${both}','${b}');
    set test.user_id='00000000-0000-0000-0000-000000000021';
    set test.all_branches='false';`);
  for (
    const [staff, expected] of [[manager, true], [colleague, true], [
      other,
      false,
    ], [both, true]] as const
  ) {
    const result = await db.query<{ allowed: boolean }>(
      "select hr.can_access_staff($1::uuid) as allowed",
      [staff],
    );
    if (result.rows[0].allowed !== expected) {
      throw Error(`Unexpected branch access for ${staff}`);
    }
  }
  await db.exec("set test.all_branches='true'");
  const global = await db.query<{ allowed: boolean }>(
    "select hr.can_access_staff($1::uuid) as allowed",
    [other],
  );
  if (!global.rows[0].allowed) throw Error("Global scope did not grant access");
  await db.exec("set test.user_id='00000000-0000-0000-0000-000000000099'");
  const outsider = await db.query<{ allowed: boolean }>(
    "select hr.can_access_staff($1::uuid) as allowed",
    [colleague],
  );
  if (outsider.rows[0].allowed) throw Error("Unknown identity gained access");
  console.log("6 staff branch-scope cases passed");
} finally {
  await db.close();
}
