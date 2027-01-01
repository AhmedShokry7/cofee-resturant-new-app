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
console.log((await client.query(`
select (select name from supabase_migrations.schema_migrations where version='20270101131855') migration,
(select count(*) from pg_proc where pronamespace='public'::regnamespace and proname ~ '^admin_hr_.*(housing|obligation)' and prosecdef and has_function_privilege('authenticated',oid,'execute') and not has_function_privilege('anon',oid,'execute')) secured,
(select count(*) from pg_class where oid in ('hr.employee_obligations'::regclass,'hr.housing_sites'::regclass,'hr.housing_occupancies'::regclass) and relrowsecurity and not has_table_privilege('authenticated',oid,'select,insert,update,delete') and not has_table_privilege('anon',oid,'select,insert,update,delete')) isolated,
(select jsonb_object_agg(code,grants) from (select p.code,array_agg(r.code) grants from identity.permissions p join identity.role_permissions rp on rp.permission_id=p.id join identity.roles r on r.id=rp.role_id where p.code like 'hr.housing.%' or p.code like 'hr.obligation.%' group by p.code) s) roles
`)).rows[0]);
}finally{await client.query("rollback");await client.end()}
