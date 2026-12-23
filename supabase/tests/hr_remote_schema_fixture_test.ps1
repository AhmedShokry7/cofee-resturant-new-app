param(
  [int]$Port = 55464,
  [string]$DatabaseName = 'hr_remote_shape_20261222',
  [string]$ExpectedDataDirectoryPrefix = (Join-Path (Get-Location) '.tmp\hr-payroll-isolated-')
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$psql = Join-Path $repoRoot '.tools\postgresql17\bin\psql.exe'
$createdb = Join-Path $repoRoot '.tools\postgresql17\bin\createdb.exe'
$fixturePath = Join-Path $PSScriptRoot 'fixtures\hr_remote_schema_snapshot_20261222.json'
$dependencyPath = Join-Path $PSScriptRoot 'fixtures\hr_remote_schema_dependencies_20261222.json'

foreach ($required in @($psql, $createdb, $fixturePath, $dependencyPath)) {
  if (-not (Test-Path -LiteralPath $required)) { throw "Required fixture input is missing: $required" }
}
if ($DatabaseName -notmatch '^[a-z][a-z0-9_]{0,50}$') { throw "Unsafe fixture database name: $DatabaseName" }

function Invoke-Psql([string]$Database, [string]$Sql) {
  $output = & $psql -X -q -t -A -w -v ON_ERROR_STOP=1 -h 127.0.0.1 -p $Port -U postgres -d $Database -c $Sql 2>&1
  if ($LASTEXITCODE -ne 0) { throw ($output -join [Environment]::NewLine) }
  return (($output -join [Environment]::NewLine).Trim())
}

function Quote-Identifier([string]$Value) {
  return '"' + $Value.Replace('"', '""') + '"'
}

function Quote-Literal([string]$Value) {
  return "'" + $Value.Replace("'", "''") + "'"
}

$target = Invoke-Psql 'postgres' "select current_setting('data_directory') || '|' || current_setting('server_version')"
$targetParts = $target.Split('|', 2)
$expectedPrefix = [System.IO.Path]::GetFullPath($ExpectedDataDirectoryPrefix).TrimEnd('\', '/')
$actualDataDirectory = if ($targetParts.Count -gt 0) { [System.IO.Path]::GetFullPath($targetParts[0]) } else { '' }
if ($targetParts.Count -ne 2 -or
    -not $actualDataDirectory.StartsWith($expectedPrefix, [System.StringComparison]::OrdinalIgnoreCase) -or
    $targetParts[1] -notmatch '^17\.') {
  throw "Refusing fixture target $target; expected isolated PostgreSQL 17 under $expectedPrefix"
}

$existingDatabase = Invoke-Psql 'postgres' "select count(*) from pg_database where datname = $(Quote-Literal $DatabaseName)"
if ([int]$existingDatabase -ne 0) { throw "Refusing to reset existing local database $DatabaseName; choose a new fixture database name" }

$fixture = Get-Content -Raw -LiteralPath $fixturePath | ConvertFrom-Json
$dependencies = Get-Content -Raw -LiteralPath $dependencyPath | ConvertFrom-Json
if ($fixture.metadata.project_ref -ne 'webzzasosevzymftgszn' -or $fixture.metadata.includes_business_data -ne $false) {
  throw 'Fixture is not the expected data-free Supabase schema snapshot'
}

$roleSql = @'
DO $fixture_roles$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN CREATE ROLE anon NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN CREATE ROLE authenticated NOLOGIN; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN CREATE ROLE service_role NOLOGIN BYPASSRLS; END IF;
END
$fixture_roles$;
'@
Invoke-Psql 'postgres' $roleSql | Out-Null
& $createdb -h 127.0.0.1 -p $Port -U postgres $DatabaseName
if ($LASTEXITCODE -ne 0) { throw "Could not create isolated fixture database $DatabaseName" }

$ddl = [System.Collections.Generic.List[string]]::new()
$ddl.Add('-- Structural fixture derived from read-only Supabase catalog metadata. No employee/Auth/Storage rows are copied.')
$ddl.Add('CREATE SCHEMA auth; CREATE SCHEMA extensions; CREATE SCHEMA payments;')
$schemas = @($fixture.tables | ForEach-Object { $_.schema } | Sort-Object -Unique)
foreach ($schema in $schemas) { $ddl.Add("CREATE SCHEMA IF NOT EXISTS $(Quote-Identifier $schema);") }
foreach ($extension in $dependencies.extensions) {
  $ddl.Add("CREATE EXTENSION $(Quote-Identifier $extension.name) WITH SCHEMA $(Quote-Identifier $extension.schema);")
}
foreach ($type in $dependencies.types) {
  if ($type.kind -ne 'enum') { throw "Unsupported fixture type kind $($type.kind) for $($type.schema).$($type.name)" }
  $labels = @($type.labels | ForEach-Object { Quote-Literal ([string]$_) }) -join ', '
  $ddl.Add("CREATE TYPE $(Quote-Identifier $type.schema).$(Quote-Identifier $type.name) AS ENUM ($labels);")
}
foreach ($sequence in $dependencies.sequences) {
  $cycle = if ($sequence.cycle) { 'CYCLE' } else { 'NO CYCLE' }
  $ddl.Add("CREATE SEQUENCE $(Quote-Identifier $sequence.schema).$(Quote-Identifier $sequence.name) AS $($sequence.data_type) INCREMENT BY $($sequence.increment_by) MINVALUE $($sequence.min_value) MAXVALUE $($sequence.max_value) START WITH $($sequence.start_value) CACHE $($sequence.cache_size) $cycle;")
}
$ddl.Add(@'
CREATE OR REPLACE FUNCTION extensions.gen_random_uuid() RETURNS uuid
LANGUAGE sql VOLATILE AS $fixture_uuid$ SELECT pg_catalog.gen_random_uuid() $fixture_uuid$;
CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE AS $fixture_auth$ SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::uuid $fixture_auth$;
CREATE TABLE auth.users (id uuid PRIMARY KEY);
CREATE TABLE core.brands (id uuid PRIMARY KEY);
CREATE OR REPLACE FUNCTION core.normalize_ar(input text) RETURNS text
LANGUAGE sql IMMUTABLE STRICT AS $fixture_normalize$ SELECT input $fixture_normalize$;
-- Minimal return-shape stubs for baseline routines that forward migrations
-- rename/revoke. Their Production bodies are not required to verify the
-- forward migration contracts and are intentionally not represented as live.
CREATE OR REPLACE FUNCTION public.admin_hr_save_employment(uuid, text, text, text, text, text, date, date, text, text, text, text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.hr_request_leave(uuid, date, date, text, text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.admin_hr_leave_requests(text, uuid)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.admin_hr_review_leave(uuid, boolean, text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.admin_hr_schedules(date, date, uuid, uuid)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.admin_hr_review_attendance_correction(uuid, boolean, text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.admin_hr_finalize_offboarding(uuid, date, text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION public.admin_hr_set_offboarding_step(uuid, text, text, text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
CREATE OR REPLACE FUNCTION hr.offboarding_case_json(uuid)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::jsonb $fixture_stub$;
-- Minimal helper contracts required by the forward migration bodies. These
-- helpers intentionally deny access or return neutral values in this fixture.
CREATE OR REPLACE FUNCTION hr.require_staff() RETURNS uuid
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::uuid $fixture_stub$;
CREATE OR REPLACE FUNCTION hr.require_permission(text) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::void $fixture_stub$;
CREATE OR REPLACE FUNCTION hr.can_access_staff(uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT false $fixture_stub$;
CREATE OR REPLACE FUNCTION hr.assert_staff_access(uuid) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $fixture_stub$ SELECT NULL::void $fixture_stub$;
CREATE OR REPLACE FUNCTION hr.business_time_zone() RETURNS text
LANGUAGE sql STABLE SET search_path = '' AS $fixture_stub$ SELECT 'UTC'::text $fixture_stub$;
CREATE OR REPLACE FUNCTION hr.fmt_ts(timestamptz) RETURNS text
LANGUAGE sql STABLE SET search_path = '' AS $fixture_stub$ SELECT to_char($1 AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI') $fixture_stub$;
CREATE OR REPLACE FUNCTION storage.foldername(name text) RETURNS text[]
LANGUAGE sql IMMUTABLE SET search_path = '' AS $fixture_stub$ SELECT '{}'::text[] $fixture_stub$;
'@)

$allTables = @($fixture.tables) + @($dependencies.tables | Where-Object { $_.schema -eq 'payments' -and $_.name -eq 'pos_shifts' })
foreach ($table in $allTables) {
  $tableName = "$(Quote-Identifier $table.schema).$(Quote-Identifier $table.name)"
  $columns = @($fixture.columns + $dependencies.columns | Where-Object { $_.schema -eq $table.schema -and $_.table -eq $table.name } | Sort-Object ordinal)
  if ($columns.Count -eq 0) { throw "No captured columns for $($table.schema).$($table.name)" }
  $columnDefinitions = [System.Collections.Generic.List[string]]::new()
  foreach ($column in $columns) {
    $definition = "$(Quote-Identifier $column.name) $($column.type)"
    if ($column.identity -eq 'YES') {
      $identityMode = if ($column.identity_generation -eq 'ALWAYS') { 'ALWAYS' } else { 'BY DEFAULT' }
      $definition += " GENERATED $identityMode AS IDENTITY"
    } elseif ($column.generated -eq 'ALWAYS') {
      if ([string]::IsNullOrWhiteSpace($column.generation_expression)) { throw "Missing generated expression for $($table.schema).$($table.name).$($column.name)" }
      $definition += " GENERATED ALWAYS AS ($($column.generation_expression)) STORED"
    } elseif ($null -ne $column.default) {
      $definition += " DEFAULT $($column.default)"
    }
    if (-not $column.nullable) { $definition += ' NOT NULL' }
    $columnDefinitions.Add($definition)
  }
  $ddl.Add("CREATE TABLE $tableName (`n  $($columnDefinitions -join ",`n  ")`n);")
}

$allConstraints = @($fixture.constraints + $dependencies.constraints)
$orderedConstraints = @($allConstraints | Sort-Object @{ Expression = { if ($_.type -eq 'p' -or $_.type -eq 'u') { 0 } else { 1 } } }, schema, table, name)
foreach ($constraint in $orderedConstraints) {
  $tableName = "$(Quote-Identifier $constraint.schema).$(Quote-Identifier $constraint.table)"
  $ddl.Add("ALTER TABLE $tableName ADD CONSTRAINT $(Quote-Identifier $constraint.name) $($constraint.definition);")
}

foreach ($index in @($fixture.indexes + $dependencies.indexes)) {
  $definition = [string]$index.definition
  $definition = $definition -replace '^CREATE (UNIQUE )?INDEX ', 'CREATE $1INDEX IF NOT EXISTS '
  $ddl.Add("$definition;")
}

# Preserve the exact four read-only Production routine definitions required by
# pending forward migrations that perform pg_get_functiondef text replacements.
$baselineFunctions = @($fixture.baseline_function_definitions)
if ($baselineFunctions.Count -eq 1 -and $baselineFunctions[0] -is [Array]) {
  $baselineFunctions = @($baselineFunctions[0])
}
if ($baselineFunctions.Count -ne 4) { throw "Expected four exact baseline functions, found $($baselineFunctions.Count)" }
foreach ($function in $baselineFunctions) {
  $ddl.Add(([string]$function.definition).TrimEnd() + ';')
}

$allRlsTables = @($fixture.tables) + @($dependencies.tables | Where-Object { $_.schema -eq 'payments' -and $_.name -eq 'pos_shifts' })
foreach ($table in $allRlsTables) {
  $tableName = "$(Quote-Identifier $table.schema).$(Quote-Identifier $table.name)"
  if ($table.rls_enabled) { $ddl.Add("ALTER TABLE $tableName ENABLE ROW LEVEL SECURITY;") }
  if ($table.rls_forced) { $ddl.Add("ALTER TABLE $tableName FORCE ROW LEVEL SECURITY;") }
}
$ddl.Add('ALTER TABLE auth.users ENABLE ROW LEVEL SECURITY; ALTER TABLE core.brands ENABLE ROW LEVEL SECURITY;')

$bucket = $fixture.hr_storage_bucket
$mimeTypes = @($bucket.allowed_mime_types | ForEach-Object { Quote-Literal ([string]$_) }) -join ', '
$publicValue = if ($bucket.public) { 'true' } else { 'false' }
$ddl.Add("INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types) VALUES ($(Quote-Literal $bucket.id), $(Quote-Literal $bucket.name), $publicValue, $($bucket.file_size_limit), ARRAY[$mimeTypes]);")

$fixtureSqlPath = Join-Path $repoRoot ".tmp\$DatabaseName.sql"
Set-Content -LiteralPath $fixtureSqlPath -Value ($ddl -join "`n") -Encoding UTF8
& $psql -X -q -w -v ON_ERROR_STOP=1 -h 127.0.0.1 -p $Port -U postgres -d $DatabaseName -f $fixtureSqlPath
if ($LASTEXITCODE -ne 0) { throw "Schema fixture SQL failed. Database $DatabaseName was preserved for diagnosis: $fixtureSqlPath" }

$expectedColumns = $fixture.columns.Count + $dependencies.columns.Count + 2
$expectedConstraints = $allConstraints.Count + 2
$expectedIndexes = $fixture.indexes.Count + $dependencies.indexes.Count + 2
$expectedRls = $allRlsTables.Count + 2
$actual = Invoke-Psql $DatabaseName @"
SELECT concat(
  (SELECT count(*) FROM information_schema.tables WHERE table_schema NOT IN ('pg_catalog','information_schema') AND table_type='BASE TABLE'), '|',
  (SELECT count(*) FROM information_schema.columns WHERE table_schema IN ($(($schemas | ForEach-Object { Quote-Literal $_ }) -join ', '), 'auth','payments') AND table_name <> 'pg_stat_statements'), '|',
  (SELECT count(*) FROM pg_constraint con JOIN pg_class c ON c.oid=con.conrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ($(($schemas | ForEach-Object { Quote-Literal $_ }) -join ', '), 'auth','payments')), '|',
  (SELECT count(*) FROM pg_indexes WHERE schemaname IN ($(($schemas | ForEach-Object { Quote-Literal $_ }) -join ', '), 'auth','payments')), '|',
  (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE c.relkind IN ('r','p') AND c.relrowsecurity AND n.nspname IN ($(($schemas | ForEach-Object { Quote-Literal $_ }) -join ', '), 'auth','payments'))
)
"@
$counts = $actual.Split('|') | ForEach-Object { [int]$_ }
if ($counts[1] -ne $expectedColumns -or $counts[2] -ne $expectedConstraints -or $counts[3] -ne $expectedIndexes -or $counts[4] -ne $expectedRls) {
  throw "Fixture catalog mismatch. actual=$actual expected=table-columns-$expectedColumns constraints-$expectedConstraints indexes-$expectedIndexes rls-$expectedRls"
}

Write-Output "PASS remote-shaped HR schema fixture: target=$target database=$DatabaseName tables=$($allTables.Count+2) columns=$expectedColumns constraints=$expectedConstraints indexes=$expectedIndexes rls=$expectedRls"
Write-Output "Captured policy definitions=$($fixture.policies.Count), trigger definitions=$($fixture.triggers.Count), HR RPC signatures=$($fixture.hr_functions.Count); these definitions are retained in the JSON snapshot and are not activated in this structural fixture."
Write-Output 'Core normalization is an immutable identity stub used only to create captured expression indexes; application semantics are not claimed by this structural fixture.'
Write-Output "No employee, Auth, or Storage object rows were copied. The fixture database and SQL file were preserved at $fixtureSqlPath."
