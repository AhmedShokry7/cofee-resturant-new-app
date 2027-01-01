import pg from "npm:pg@8.16.3";
const path = `${
  Deno.env.get("USERPROFILE")
}\\.supabase-migration-config\\zurich-destination.env`;
const config = new Map<string, string>();
for (const line of (await Deno.readTextFile(path)).split(/\r?\n/)) {
  const match = line.match(/^([A-Z_][A-Z_0-9]*)=(.*)$/);
  if (!match) continue;
  let value = match[2].trim();
  if (
    (value.startsWith('"') && value.endsWith('"')) ||
    (value.startsWith("'") && value.endsWith("'"))
  ) value = value.slice(1, -1);
  config.set(match[1], value);
}
if (config.get("DEST_PROJECT_REF") !== "rvmrcmxktkfjaknohopv") {
  throw Error("Target project mismatch");
}
if (!config.get("PGUSER")?.includes("rvmrcmxktkfjaknohopv")) {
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
  const target = await client.query(
    "select current_database() as database, current_setting('server_version') as server_version",
  );
  const ledger = await client.query(
    "select version from supabase_migrations.schema_migrations where version in ('313','314','20261231173000','20261231180000') order by version",
  );
  const ledgerSummary = await client.query(
    "select count(*)::integer as count, max(version) as latest from supabase_migrations.schema_migrations",
  );
  const hrRealtimePrivileges = await client.query(
    `select has_schema_privilege('authenticated', 'hr', 'USAGE') as authenticated_hr_schema_usage,
       has_schema_privilege('anon', 'hr', 'USAGE') as anon_hr_schema_usage,
       has_schema_privilege('authenticated', 'public', 'USAGE') as authenticated_public_schema_usage,
       case when to_regclass('public.hr_staff_alerts') is null then null
            else has_table_privilege('authenticated', 'public.hr_staff_alerts', 'SELECT') end as authenticated_alert_select,
       exists (select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'hr_staff_alerts') as alert_in_realtime_publication,
       current_setting('pgrst.db_schemas', true) as postgrest_exposed_schemas`,
  );
  const ledgerAll = await client.query(
    "select version from supabase_migrations.schema_migrations",
  );
  const applied = new Set<string>(
    ledgerAll.rows.map((row: { version: string }) => row.version),
  );
  const localFiles: string[] = [];
  for await (
    const entry of Deno.readDir(
      new URL("../../supabase/migrations/", import.meta.url),
    )
  ) {
    if (entry.isFile && entry.name.endsWith(".sql")) {
      localFiles.push(entry.name);
    }
  }
  const pendingLocal = localFiles.filter((name) =>
    !applied.has(name.split("_")[0])
  );
  const functions = await client.query(
    "select p.oid::regprocedure::text as signature,pg_get_functiondef(p.oid) as definition, md5(pg_get_functiondef(p.oid)) as md5, pg_get_userbyid(p.proowner) as owner, has_function_privilege('authenticated',p.oid,'EXECUTE') as authenticated_execute, has_function_privilege('anon',p.oid,'EXECUTE') as anon_execute from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname in ('admin_hr_attendance_staff','admin_hr_request_attendance_record','admin_hr_preview_payroll','admin_hr_payroll_run') order by p.proname",
  );
  const reconciliation = await client.query(
    `select
       (select description from identity.permissions
         where code = 'hr.attendance.manage') as attendance_permission_description,
       obj_description('hr.attendance_sessions'::regclass, 'pg_class') as attendance_table_comment,
       obj_description('public.admin_hr_attendance_staff()'::regprocedure, 'pg_proc') as attendance_staff_comment,
       obj_description('public.admin_hr_request_attendance_record(uuid,uuid,date,time without time zone,time without time zone,text)'::regprocedure, 'pg_proc') as attendance_request_comment,
       obj_description('public.admin_hr_preview_payroll(integer,integer)'::regprocedure, 'pg_proc') as payroll_preview_comment`,
  );
  const migration313 = await Deno.readTextFile(
    new URL(
      "../../supabase/migrations/313_admin_hr_attendance_manual_entries.sql",
      import.meta.url,
    ),
  );
  const body = (source: string) => {
    const match = source.match(/\bas\s+(\$[a-z_]*\$)([\s\S]*?)\1/i);
    return match?.[2].replace(/\s+/g, "").toLowerCase() ?? "";
  };
  const functionByPrefix = (prefix: string) =>
    functions.rows.find((row: { signature: string }) =>
      row.signature.startsWith(prefix)
    );
  const staffListFunction = functionByPrefix("admin_hr_attendance_staff");
  const attendanceRequestFunction = functionByPrefix(
    "admin_hr_request_attendance_record",
  );
  const payrollPreviewFunction = functionByPrefix(
    "admin_hr_preview_payroll",
  );
  console.log(
    "project",
    config.get("DEST_PROJECT_REF"),
    "server",
    target.rows[0].server_version,
  );
  console.log("ledger", ledger.rows.map((r: { version: string }) => r.version));
  console.log("ledgerSummary", ledgerSummary.rows[0]);
  console.log("hrRealtimePrivileges", hrRealtimePrivileges.rows[0]);
  console.log("pendingLocalCount", pendingLocal.length);
  console.log(
    "pendingHr",
    pendingLocal.filter((name) => /(^313_|^314_|_hr_)/.test(name)).sort().join(
      ",",
    ),
  );
  const evidence = reconciliation.rows[0];
  console.log(
    "migration313SideEffects",
    JSON.stringify({
      attendancePermissionDescriptionMatches:
        evidence.attendance_permission_description ===
          "Review and approve attendance corrections and submit new attendance records for staff in scope.",
      attendanceTableCommentMatches: evidence.attendance_table_comment ===
        "Attendance sessions created by server-clock employee actions or approved manager requests. Historical times entered by managers are retained in the linked attendance_corrections review record and audit trail.",
      attendanceStaffCommentMatches: evidence.attendance_staff_comment ===
        "Employees and active branches available to an attendance manager for a manual attendance request. The function returns only staff in the caller's scope and includes the business time zone used by attendance.",
      attendanceRequestCommentMatches: evidence.attendance_request_comment ===
        "Requests a new attendance record in the business time zone. It remains a pending correction until an authorized manager approves it.",
    }),
  );
  for (const row of functions.rows) {
    const d = row.definition as string;
    const bytes = new TextEncoder().encode(d);
    const hash = Array.from(
      new Uint8Array(await crypto.subtle.digest("SHA-256", bytes)),
    ).map((b) => b.toString(16).padStart(2, "0")).join("");
    console.log(JSON.stringify({
      signature: row.signature,
      owner: row.owner,
      authenticatedExecute: row.authenticated_execute,
      anonExecute: row.anon_execute,
      sha256: hash,
      md5: row.md5,
      hasMissingEmployment: d.includes("no employment record"),
      hasLeftJoin: d.includes("left join hr.employment_records"),
      hasManagerScope: d.includes("identity.can_manage_branch"),
      hasAudit: d.includes("identity.audit"),
      hasPendingCorrection: d.includes("hr.attendance_corrections"),
      hasStaffScope: d.includes("hr.can_access_staff"),
      local313BodyMatches: row.signature.startsWith("admin_hr_attendance_staff")
        ? body(d) ===
          body(
            migration313.slice(
              migration313.indexOf(
                "create or replace function public.admin_hr_attendance_staff",
              ),
            ),
          )
        : row.signature.startsWith("admin_hr_request_attendance_record")
        ? body(d) ===
          body(
            migration313.slice(
              migration313.indexOf(
                "create or replace function public.admin_hr_request_attendance_record",
              ),
            ),
          )
        : null,
    }));
  }
  console.log(
    "migration314SideEffect",
    JSON.stringify({
      payrollPreviewCommentMatches: evidence.payroll_preview_comment ===
        "Permission-scoped preview; active staff without an employment record are listed as missing data and remain ineligible.",
      payrollPreviewKnownDefinition:
        functions.rows.find((row: { signature: string }) =>
          row.signature.startsWith("admin_hr_preview_payroll")
        )?.md5 === "2b68bfe45b3a2d744b56bfbfddf968bf",
      actualPayrollPreviewComment: evidence.payroll_preview_comment,
    }),
  );
  const migration313SideEffectsMatch =
    evidence.attendance_permission_description ===
      "Review and approve attendance corrections and submit new attendance records for staff in scope." &&
    evidence.attendance_table_comment ===
      "Attendance sessions created by server-clock employee actions or approved manager requests. Historical times entered by managers are retained in the linked attendance_corrections review record and audit trail." &&
    evidence.attendance_staff_comment ===
      "Employees and active branches available to an attendance manager for a manual attendance request. The function returns only staff in the caller's scope and includes the business time zone used by attendance." &&
    evidence.attendance_request_comment ===
      "Requests a new attendance record in the business time zone. It remains a pending correction until an authorized manager approves it.";
  const secureAuthenticatedRpc = (
    row: {
      owner: string;
      authenticated_execute: boolean;
      anon_execute: boolean;
    } | undefined,
  ) =>
    row?.owner === "postgres" && row.authenticated_execute &&
    !row.anon_execute;
  const local313StaffDefinition = migration313.slice(
    migration313.indexOf(
      "create or replace function public.admin_hr_attendance_staff",
    ),
  );
  const local313RequestDefinition = migration313.slice(
    migration313.indexOf(
      "create or replace function public.admin_hr_request_attendance_record",
    ),
  );
  const migration313BodiesMatch =
    typeof staffListFunction?.definition === "string" &&
    typeof attendanceRequestFunction?.definition === "string" &&
    body(staffListFunction.definition) === body(local313StaffDefinition) &&
    body(attendanceRequestFunction.definition) ===
      body(local313RequestDefinition);
  const migration313AclMatches = secureAuthenticatedRpc(staffListFunction) &&
    secureAuthenticatedRpc(attendanceRequestFunction);
  const migration314BodyMatches =
    payrollPreviewFunction?.md5 === "2b68bfe45b3a2d744b56bfbfddf968bf";
  const migration314CommentMatches = evidence.payroll_preview_comment ===
    "Permission-scoped preview; active staff without an employment record are listed as missing data and remain ineligible.";
  console.log(
    "migrationReconciliation",
    JSON.stringify({
      313: {
        ledgerPresent: applied.has("313"),
        functionBodiesMatch: migration313BodiesMatch,
        sideEffectsMatch: migration313SideEffectsMatch,
        aclMatches: migration313AclMatches,
        reconciled: applied.has("313") && migration313BodiesMatch &&
          migration313SideEffectsMatch && migration313AclMatches,
      },
      314: {
        ledgerPresent: applied.has("314"),
        functionBodyMatches: migration314BodyMatches,
        commentMatches: migration314CommentMatches,
        aclMatches: secureAuthenticatedRpc(payrollPreviewFunction),
        reconciled: applied.has("314") && migration314BodyMatches &&
          migration314CommentMatches &&
          secureAuthenticatedRpc(payrollPreviewFunction),
      },
    }),
  );
  await client.query("rollback");
} finally {
  await client.end();
}
