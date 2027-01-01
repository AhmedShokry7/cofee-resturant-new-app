import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
try {
  await db.exec(
    `create role anon; create role authenticated; create schema identity;
create table identity.permissions(id text generated always as (code) stored,code text primary key,name_ar text,name_en text,description text);
create table identity.roles(id bigint generated always as identity primary key, code text unique);
create table identity.role_permissions(role_id bigint, permission_id text, unique(role_id, permission_id));
grant usage on schema identity to authenticated;
create function identity.has_permission(text) returns boolean language sql as $$select current_setting($1,true)::boolean$$;
create function public.admin_hr_payroll_run(uuid) returns jsonb language plpgsql as $$
begin if identity.has_permission('hr.payroll.read') is not true then raise insufficient_privilege; end if; return '{"scope":"branches"}'; end; $$;`,
  );
  await db.exec(
    "insert into identity.roles(code) values ('manager'), ('branch_manager')",
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231173000_hr_payroll_export.sql",
        import.meta.url,
      ),
    ),
  );
  const assigned = await db.query<{ code: string }>(
    `select r.code from identity.role_permissions rp
     join identity.roles r on r.id = rp.role_id
     join identity.permissions p on p.id = rp.permission_id
     where p.code = 'hr.payroll.export' order by r.code`,
  );
  if (assigned.rows.map((row) => row.code).join(",") !== "manager") {
    throw Error("Unexpected payroll export role assignment");
  }
  for (
    const [role, read, exp, ok] of [
      ["anon", true, true, false],
      ["authenticated", true, false, false],
      ["authenticated", false, true, false],
      ["authenticated", true, true, true],
    ] as const
  ) {
    await db.exec(
      `set role ${role}; set hr.payroll.read='${read}'; set hr.payroll.export='${exp}';`,
    );
    try {
      const result = await db.query<{ scope: string }>(
        "select public.admin_hr_payroll_export(gen_random_uuid())->>'scope' as scope",
      );
      if (!ok || result.rows[0].scope !== "branches") {
        throw Error("Unexpected export");
      }
    } catch (e) {
      if (ok || !(e instanceof Error) || !("code" in e) || e.code !== "42501") {
        throw e;
      }
    }
    await db.exec("reset role");
  }
  console.log("4 payroll export permission cases passed");
} finally {
  await db.close();
}
