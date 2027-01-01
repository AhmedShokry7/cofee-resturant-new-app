import pg from "npm:pg@8.16.3";
const projectRef = "rvmrcmxktkfjaknohopv";
const userProfile = Deno.env.get("USERPROFILE");
if (!userProfile) throw Error("USERPROFILE is required for guarded config");
const configPath =
  `${userProfile}\\.supabase-migration-config\\zurich-destination.env`;
const config = new Map<string, string>();
for (const line of (await Deno.readTextFile(configPath)).split(/\r?\n/)) {
  const match = line.match(/^([A-Z_][A-Z_0-9]*)=(.*)$/);
  if (!match) continue;
  let value = match[2].trim();
  if (
    (value.startsWith('"') && value.endsWith('"')) ||
    (value.startsWith("'") && value.endsWith("'"))
  ) value = value.slice(1, -1);
  config.set(match[1], value);
}
if (config.get("DEST_PROJECT_REF") !== projectRef) {
  throw Error("Target project mismatch");
}
if (!config.get("PGUSER")?.includes(projectRef)) {
  throw Error("Database user does not match project");
}
const caPath = config.get("PGSSLROOTCERT");
const client = new pg.Client({
  host: config.get("PGHOST"),
  port: Number(config.get("PGPORT")),
  user: config.get("PGUSER"),
  password: config.get("PGPASSWORD"),
  database: config.get("PGDATABASE"),
  ssl: {
    ca: caPath ? await Deno.readTextFile(caPath) : undefined,
    rejectUnauthorized: true,
  },
  connectionTimeoutMillis: 12000,
});
await client.connect();
try {
  await client.query("begin read only");
  const files = [
    "20261231180000_hr_employee_obligations.sql",
    "20261231183000_hr_housing.sql",
    "20261231270000_hr_obligation_dashboard_due_summary.sql",
  ];
  const names: string[] = [];
  for (const file of files) {
    const sql = await Deno.readTextFile(
      new URL("../../supabase/migrations/" + file, import.meta.url),
    );
    names.push(
      ...Array.from(
        sql.matchAll(/create or replace function public\.(\w+)/gi),
        (m) => m[1],
      ),
    );
  }
  if (names.length !== 10) throw Error("Review RPC inventory");
  const row = (await client.query(
    `select
 array(select version from supabase_migrations.schema_migrations where version=any($1::text[])) as already_applied,
 array(select proname::text from pg_proc where pronamespace='public'::regnamespace and proname=any($2::text[])) as rpc_collisions,
 array(select t from unnest(array['hr.employee_obligations','hr.housing_sites','hr.housing_occupancies']) t where to_regclass(t) is not null) as table_collisions,
 array(select code::text from identity.permissions where code in ('hr.obligation.read','hr.obligation.manage','hr.housing.read','hr.housing.manage')) as existing_permissions,
 array(select f from unnest(array['hr.business_time_zone()','hr.require_permission(text)','hr.can_access_staff(uuid)','hr.assert_staff_access(uuid)','identity.can_manage_branch(uuid)','identity.audit(text,text,uuid,jsonb,jsonb,uuid)','extensions.gen_random_uuid()']) f where to_regprocedure(f) is null) as missing_helpers
`,
    [files.map((f) => f.split("_")[0]), names],
  )).rows[0];
  console.log({ projectRef, files, names, ...row });
  if (Object.values(row).some((val) => Array.isArray(val) && val.length)) {
    Deno.exitCode = 1;
  }
} finally {
  await client.query("rollback");
  await client.end();
}
