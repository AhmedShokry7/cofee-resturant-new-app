import pg from "npm:pg@8.16.3";
import { scanHrRpcNames } from "./hr_rpc_surface_scan.ts";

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

async function walk(path: URL): Promise<string[]> {
  const files: string[] = [];
  for await (const entry of Deno.readDir(path)) {
    const next = new URL(`${entry.name}${entry.isDirectory ? "/" : ""}`, path);
    if (entry.isDirectory) files.push(...await walk(next));
    else if (entry.isFile) files.push(next.pathname);
  }
  return files;
}

const featureRoot = new URL(
  "../../app/admin_app/lib/features/hr/",
  import.meta.url,
);
const migrationRoot = new URL("../../supabase/migrations/", import.meta.url);
const dartFiles = (await walk(featureRoot)).filter((path) =>
  path.endsWith(".dart")
);
const migrations = (await walk(migrationRoot)).filter((path) =>
  path.endsWith(".sql")
)
  .sort((left, right) => {
    const versionNumber = (path: string) => {
      const prefix = path.split(/[\\/]/).at(-1)!.split("_")[0];
      return BigInt(prefix.match(/^\d+/)?.[0] ?? "0");
    };
    const leftVersion = versionNumber(left);
    const rightVersion = versionNumber(right);
    return leftVersion < rightVersion
      ? -1
      : leftVersion > rightVersion
      ? 1
      : left.localeCompare(right);
  });
const rpcFiles = new Map<string, Set<string>>();
for (const path of dartFiles) {
  const source = await Deno.readTextFile(new URL(`file://${path}`));
  for (const name of scanHrRpcNames(source)) {
    if (!rpcFiles.has(name)) rpcFiles.set(name, new Set());
    rpcFiles.get(name)!.add(
      path.replaceAll("\\", "/").split("/features/hr/")[1],
    );
  }
}

function splitTypes(value: string): string[] {
  const result: string[] = [];
  let depth = 0;
  let start = 0;
  for (let i = 0; i < value.length; i++) {
    if (value[i] === "(") depth++;
    else if (value[i] === ")") depth--;
    else if (value[i] === "," && depth === 0) {
      result.push(value.slice(start, i).trim());
      start = i + 1;
    }
  }
  if (value.slice(start).trim()) result.push(value.slice(start).trim());
  return result;
}

function normalizeType(type: string): string {
  const compact = type.trim().replace(/\s+/g, " ").toLowerCase();
  const aliases: Record<string, string> = {
    int: "integer",
    int4: "integer",
    int8: "bigint",
    bool: "boolean",
    timestamptz: "timestamp with time zone",
    timestamp: "timestamp without time zone",
    time: "time without time zone",
    float8: "double precision",
    float4: "real",
  };
  return aliases[compact] ?? compact;
}

function normalizeBody(source: string): string | null {
  const match = source.match(/\bas\s+(\$[a-z_0-9]*\$)([\s\S]*?)\1/i);
  return match ? normalizeSql(match[2]) : null;
}

function normalizeSql(source: string): string {
  return source.replace(/\s+/g, " ").trim().toLowerCase();
}

function parseLocalArguments(argumentList: string): string[] {
  return splitTypes(argumentList).map((declaration) => {
    let value = declaration.replace(/--[^\n]*/g, " ").trim();
    value = value.replace(/\s+default\s+[\s\S]*$/i, "").trim();
    value = value.replace(/^(?:inout|in|out|variadic)\s+/i, "");
    const firstSpace = value.search(/\s/);
    if (firstSpace < 0) return normalizeType(value);
    return normalizeType(value.slice(firstSpace + 1));
  });
}

const latestLocal = new Map<
  string,
  { file: string; types: string[]; body: string | null }
>();
for (const path of migrations) {
  const source = await Deno.readTextFile(new URL(`file://${path}`));
  const re =
    /create\s+or\s+replace\s+function\s+(?:(?:public|hr)\.)?([a-z][a-z0-9_]*)\s*\(([\s\S]*?)\)\s*returns\b/gi;
  const matches = [...source.matchAll(re)];
  for (let index = 0; index < matches.length; index++) {
    const match = matches[index];
    const start = match.index ?? 0;
    const nextStart = matches[index + 1]?.index ?? source.length;
    const definition = source.slice(start, nextStart);
    latestLocal.set(match[1].toLowerCase(), {
      file: path.replaceAll("\\", "/").split("/migrations/")[1],
      types: parseLocalArguments(match[2]),
      body: normalizeBody(definition),
    });
  }

  // Some forward migrations preserve the current function and apply exact
  // text replacements inside a DO block instead of declaring a new function.
  // Include those replacements in the effective local definition so the RPC
  // inventory does not compare Production with a stale base migration body.
  const dynamicDefinitions = [...source.matchAll(
    /v_definition\s*:=\s*pg_get_functiondef\(\s*'public\.([a-z][a-z0-9_]*)\(([^']*)\)'::regprocedure\s*\)/gi,
  )];
  for (let index = 0; index < dynamicDefinitions.length; index++) {
    const target = dynamicDefinitions[index];
    const targetName = target[1].toLowerCase();
    const blockStart = (target.index ?? 0) + target[0].length;
    const nextTarget = dynamicDefinitions[index + 1]?.index ?? source.length;
    const block = source.slice(blockStart, nextTarget);
    const pairs = [...block.matchAll(
      /v_old\s*:=\s*\$old\$([\s\S]*?)\$old\$\s*;\s*v_new\s*:=\s*\$new\$([\s\S]*?)\$new\$\s*;/gi,
    )];
    if (pairs.length === 0) continue;
    const effective = latestLocal.get(targetName);
    if (!effective?.body) continue;
    let patchedBody = effective.body;
    for (const pair of pairs) {
      const oldText = normalizeSql(pair[1]);
      const newText = normalizeSql(pair[2]);
      const occurrences = patchedBody.split(oldText).length - 1;
      if (occurrences !== 1) {
        throw Error(
          `${
            path.split(/[\\/]/).at(-1)
          } has a dynamic ${targetName} patch with ${occurrences} matching local fragments; expected exactly one`,
        );
      }
      patchedBody = patchedBody.replace(oldText, newText);
    }
    latestLocal.set(targetName, {
      ...effective,
      file: path.replaceAll("\\", "/").split("/migrations/")[1],
      body: patchedBody,
    });
  }
}

const names = [...rpcFiles.keys()].sort();
const requestedBodyComparisons = new Set(
  Deno.args.filter((arg) => arg.startsWith("--compare-body="))
    .map((arg) => arg.slice("--compare-body=".length)),
);
interface RpcRow {
  schema_name: string;
  proname: string;
  signature: string;
  identity_types: string[];
  result_type: string;
  arguments: string;
  owner: string;
  security_definer: boolean;
  authenticated_execute: boolean;
  anon_execute: boolean;
  definition: string;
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
  const identity = await client.query<{
    server_version: string;
    ledger_count: number;
    latest: string | null;
  }>(
    "select current_setting('server_version') as server_version, count(*)::integer as ledger_count, max(version) as latest from supabase_migrations.schema_migrations",
  );
  const functions = await client.query(
    `select n.nspname as schema_name,p.proname,
       p.oid::regprocedure::text as signature,
       array(select format_type(arg.type_oid,null)
         from unnest(p.proargtypes::oid[]) with ordinality as arg(type_oid,ordinality)
         order by arg.ordinality) as identity_types,
       pg_get_function_result(p.oid) as result_type,
       pg_get_function_arguments(p.oid) as arguments,
       pg_get_userbyid(p.proowner) as owner,
       p.prosecdef as security_definer,
       has_function_privilege('authenticated',p.oid,'EXECUTE') as authenticated_execute,
       has_function_privilege('anon',p.oid,'EXECUTE') as anon_execute,
       pg_get_functiondef(p.oid) as definition
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
     where n.nspname in ('public','hr') and p.proname=any($1::text[])
     order by p.proname,p.oid`,
    [names],
  );
  const functionRows = functions.rows as RpcRow[];
  const byName = new Map<string, RpcRow[]>();
  for (const row of functionRows) {
    if (!byName.has(row.proname)) byName.set(row.proname, []);
    byName.get(row.proname)!.push(row);
  }

  const ledger = await client.query<{ version: string }>(
    "select version from supabase_migrations.schema_migrations",
  );
  const applied = new Set(
    (ledger.rows as { version: string }[]).map((row) => row.version),
  );
  const report = names.map((name) => {
    const local = latestLocal.get(name);
    const remote = byName.get(name) ?? [];
    const localTypes = local?.types ?? null;
    const signaturesMatch = remote.some((row) => {
      const remoteTypes = (row.identity_types as string[]).map(normalizeType);
      return localTypes?.length === remoteTypes.length &&
        localTypes.every((type, index) => type === remoteTypes[index]);
    });
    const matchingSignature = remote.find((row) => {
      const remoteTypes = row.identity_types.map(normalizeType);
      return localTypes?.length === remoteTypes.length &&
        localTypes.every((type, index) => type === remoteTypes[index]);
    });
    const localAndRemoteBodiesMatch = local?.body && matchingSignature
      ? normalizeBody(matchingSignature.definition) === local.body
      : null;
    return {
      name,
      repositoryFiles: [...rpcFiles.get(name)!].sort(),
      localMigration: local?.file ?? null,
      localMigrationLedgered: local
        ? applied.has(local.file.split("_")[0])
        : null,
      localArgumentTypes: localTypes,
      remoteOverloads: remote.map((row) => ({
        schema: row.schema_name,
        signature: row.signature,
        argumentTypes: row.identity_types,
        result: row.result_type,
        owner: row.owner,
        securityDefiner: row.security_definer,
        authenticatedExecute: row.authenticated_execute,
        anonExecute: row.anon_execute,
      })),
      signatureMatch: localTypes === null ? null : signaturesMatch,
      bodyMatch: localAndRemoteBodiesMatch,
      ...(requestedBodyComparisons.has(name)
        ? {
          localNormalizedBody: local?.body ?? null,
          remoteNormalizedBody: matchingSignature
            ? normalizeBody(matchingSignature.definition)
            : null,
        }
        : {}),
    };
  });
  const present = report.filter((entry) =>
    entry.remoteOverloads.length > 0
  ).length;
  const missing = report.filter((entry) =>
    entry.remoteOverloads.length === 0
  ).length;
  const mismatch =
    report.filter((entry) =>
      entry.remoteOverloads.length > 0 && entry.signatureMatch === false
    ).length;
  const bodyMismatch =
    report.filter((entry) => entry.bodyMatch === false).length;
  const bodyComparable =
    report.filter((entry) => entry.bodyMatch !== null).length;
  const insecure =
    report.filter((entry) =>
      entry.remoteOverloads.some((rpc) => rpc.anonExecute)
    ).length;
  const notAuthenticatedExecutable = report.filter((entry) =>
    entry.remoteOverloads.some((rpc) => !rpc.authenticatedExecute)
  ).length;
  const notSecurityDefiner = report.filter((entry) =>
    entry.remoteOverloads.some((rpc) => !rpc.securityDefiner)
  ).length;
  const notPostgresOwned = report.filter((entry) =>
    entry.remoteOverloads.some((rpc) =>
      rpc.owner !== "postgres"
    )
  ).length;
  console.log(JSON.stringify({
    target: projectRef,
    serverVersion: identity.rows[0].server_version,
    ledgerCount: identity.rows[0].ledger_count,
    latestLedgerVersion: identity.rows[0].latest,
    repositoryRpcNames: names.length,
    presentByName: present,
    missingByName: missing,
    namesWithNoRemoteSignatureMatch: mismatch,
    matchedLocalBodies: report.filter((entry) =>
      entry.bodyMatch === true
    ).length,
    comparedLocalBodies: bodyComparable,
    localRemoteBodyDifferences: bodyMismatch,
    namesWithNonSecurityDefinerOverload: notSecurityDefiner,
    namesWithNonPostgresOwnedOverload: notPostgresOwned,
    remoteFunctionsWithoutLocalDefinition: report.filter((entry) =>
      entry.remoteOverloads.length > 0 && !entry.localMigration
    ).map((entry) => entry.name),
    namesWithAnonExecutableOverload: insecure,
    namesWithNoAuthenticatedExecution: notAuthenticatedExecutable,
    report,
  }));
  await client.query("rollback");
} finally {
  await client.end();
}
