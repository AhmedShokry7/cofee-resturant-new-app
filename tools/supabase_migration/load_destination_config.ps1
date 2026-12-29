param(
  [ValidateSet('Check','LoadReadOnly')][string]$Action='Check',
  [string]$Path=(Join-Path $env:USERPROFILE '.supabase-migration-config/zurich-destination.env')
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$privateRoot=[IO.Path]::GetFullPath((Join-Path $env:USERPROFILE '.supabase-migration-config'))
$full=[IO.Path]::GetFullPath($Path)
if (-not $full.StartsWith($privateRoot+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Destination config must remain in the private profile directory.' }
if (-not (Test-Path -LiteralPath $full -PathType Leaf)) { throw 'Private destination config file is missing.' }
$values=@{}
foreach ($line in [IO.File]::ReadAllLines($full)) {
  if ($line.Trim().Length -eq 0 -or $line.TrimStart().StartsWith('#')) { continue }
  # This private file may also contain unrelated provider configuration whose
  # values use formats other than KEY=VALUE. Only collect conventional env
  # assignments; the required destination allowlist below remains strict.
  if ($line -cnotmatch '^([A-Z][A-Z0-9_]*)=(.*)$') { continue }
  $name=$Matches[1]
  if ($values.ContainsKey($name)) { throw "Duplicate destination config name: $name" }
  $values[$name]=$Matches[2]
}
$required=@('DEST_PROJECT_REF','DEST_REGION','DEST_SUPABASE_URL','PGHOST','PGPORT','PGUSER','PGDATABASE','PGPASSWORD','PGSSLMODE','PGSSLROOTCERT','DEST_SUPABASE_ACCESS_TOKEN')
$pending=@($required|Where-Object { -not $values.ContainsKey($_) -or -not $values[$_] -or $values[$_] -match '^__.*__$' })
if ($Action -eq 'Check') {
  @{ status=if($pending.Count){'pending'}else{'initial_read_only_fields_present'}; pending_field_names=$pending; secret_values_printed=$false; destination_contacted=$false }|ConvertTo-Json -Compress
  return
}
if ($pending.Count) { throw 'Initial read-only destination fields are incomplete; run Check for field names.' }
$ref=$values['DEST_PROJECT_REF']
if ($ref -cnotmatch '^[a-z0-9]{20}$' -or $ref -ceq 'webzzasosevzymftgszn') { throw 'Zurich project reference is invalid or is source.' }
if ($values['DEST_REGION'] -cne 'eu-central-2' -or $values['DEST_SUPABASE_URL'] -cne "https://$ref.supabase.co") { throw 'Zurich region or URL mismatch.' }
if ($values['PGPORT'] -cne '5432' -or $values['PGDATABASE'] -cne 'postgres' -or $values['PGSSLMODE'] -cne 'verify-full') { throw 'Destination database mode mismatch.' }
$pooler=$values['PGHOST'] -cmatch '^[a-z0-9.-]+\.pooler\.supabase\.com$' -and $values['PGUSER'] -ceq "postgres.$ref"
$direct=$values['PGHOST'] -ceq "db.$ref.supabase.co" -and $values['PGUSER'] -ceq 'postgres'
if (-not ($pooler -or $direct)) { throw 'Destination database host/user mismatch.' }
if (-not [IO.Path]::IsPathRooted($values['PGSSLROOTCERT']) -or -not (Test-Path -LiteralPath $values['PGSSLROOTCERT'] -PathType Leaf)) { throw 'Destination CA certificate is missing.' }
foreach ($name in $required) { [Environment]::SetEnvironmentVariable($name,$values[$name],'Process') }
@{ status='destination_read_only_config_loaded'; project_ref=$ref; region='eu-central-2'; connection_mode=if($pooler){'session_pooler'}else{'direct'}; secret_values_printed=$false; destination_contacted=$false; destination_writes_performed=$false }|ConvertTo-Json -Compress
