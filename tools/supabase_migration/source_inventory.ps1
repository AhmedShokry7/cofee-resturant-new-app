param(
  [Parameter(Mandatory)][string]$SourceProjectRef,
  [string]$EnvFile = '.env',
  [string]$OutputDirectory = '.tmp/supabase-migration/source-inventory',
  [switch]$SkipExactCounts,
  [switch]$ReuseExactCounts
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($SourceProjectRef -cne 'webzzasosevzymftgszn') { throw 'Source project identity mismatch.' }
if ($OutputDirectory -match '(^|[\\/])(docs|public|assets)([\\/]|$)') {
  throw 'Inventory evidence must stay outside public and documentation directories.'
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$destination = [IO.Path]::GetFullPath((Join-Path $root $OutputDirectory))
$privateRoot = [IO.Path]::GetFullPath((Join-Path $root '.tmp/supabase-migration'))
if (-not $destination.StartsWith($privateRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
  throw 'Inventory evidence must be under .tmp/supabase-migration.'
}

$token = [Environment]::GetEnvironmentVariable('SOURCE_SUPABASE_ACCESS_TOKEN')
if (-not $token) {
  $envPath = [IO.Path]::GetFullPath((Join-Path $root $EnvFile))
  if (-not (Test-Path -LiteralPath $envPath -PathType Leaf)) { throw 'Access token is unavailable.' }
  $line = Get-Content -LiteralPath $envPath | Where-Object { $_ -match '^SUPABASE_ACCESS_TOKEN=' } | Select-Object -First 1
  if ($line) { $token = ($line -split '=', 2)[1].Trim().Trim('"').Trim("'") }
}
if (-not $token) { throw 'Access token is unavailable.' }
$headers = @{ Authorization = "Bearer $token" }
$base = "https://api.supabase.com/v1/projects/$SourceProjectRef"

function Invoke-ManagementRead([string]$relative, [string]$method = 'GET', [string]$query = '') {
  $args = @{
    Uri = "$base$relative"; Method = $method; Headers = $headers
    TimeoutSec = 30; SkipHttpErrorCheck = $true
  }
  if ($method -eq 'POST') {
    $args['ContentType'] = 'application/json'
    $args['Body'] = @{ query = $query } | ConvertTo-Json -Compress
  }
  try { $response = Invoke-WebRequest @args }
  catch { throw "Read-only management request failed for $relative ($($_.Exception.GetType().Name))." }
  if ([int]$response.StatusCode -notin @(200, 201)) {
    throw "Read-only management request for $relative returned HTTP $([int]$response.StatusCode)."
  }
  if (-not $response.Content) { return $null }
  return ConvertFrom-Json -InputObject $response.Content
}

$project = Invoke-ManagementRead ''
if ($project.ref -cne $SourceProjectRef) { throw 'Management API returned a different project.' }
$queries = [ordered]@{
  schemas = "select nspname as name from pg_catalog.pg_namespace where nspname not like 'pg_toast%' and nspname not like 'pg_temp%' order by 1"
  relations = "select n.nspname as schema_name,c.relname as name,c.relkind,c.relpersistence,c.relispartition,c.relrowsecurity,c.relforcerowsecurity,c.reltuples::bigint as estimated_rows,pg_catalog.pg_get_userbyid(c.relowner) as owner from pg_catalog.pg_class c join pg_catalog.pg_namespace n on n.oid=c.relnamespace where c.relkind in ('r','p','v','m','f','S') and n.nspname not like 'pg_%' and n.nspname <> 'information_schema' order by 1,2"
  columns = "select n.nspname as schema_name,c.relname as relation_name,a.attname as name,pg_catalog.format_type(a.atttypid,a.atttypmod) as data_type,a.attnotnull as not_null,a.attidentity as identity_kind,pg_catalog.pg_get_expr(d.adbin,d.adrelid) as default_expression from pg_catalog.pg_attribute a join pg_catalog.pg_class c on c.oid=a.attrelid join pg_catalog.pg_namespace n on n.oid=c.relnamespace left join pg_catalog.pg_attrdef d on d.adrelid=c.oid and d.adnum=a.attnum where a.attnum>0 and not a.attisdropped and c.relkind in ('r','p','v','m','f') and n.nspname not like 'pg_%' and n.nspname <> 'information_schema' order by 1,2,a.attnum"
  constraints = "select n.nspname as schema_name,c.relname as relation_name,x.conname as name,x.contype,pg_catalog.pg_get_constraintdef(x.oid,true) as definition from pg_catalog.pg_constraint x join pg_catalog.pg_class c on c.oid=x.conrelid join pg_catalog.pg_namespace n on n.oid=c.relnamespace where n.nspname not like 'pg_%' order by 1,2,3"
  indexes = "select n.nspname as schema_name,c.relname as relation_name,i.relname as name,pg_catalog.pg_get_indexdef(i.oid) as definition from pg_catalog.pg_index x join pg_catalog.pg_class c on c.oid=x.indrelid join pg_catalog.pg_class i on i.oid=x.indexrelid join pg_catalog.pg_namespace n on n.oid=c.relnamespace where n.nspname not like 'pg_%' order by 1,2,3"
  functions = "select n.nspname as schema_name,p.proname as name,pg_catalog.pg_get_function_identity_arguments(p.oid) as arguments,pg_catalog.pg_get_function_result(p.oid) as result,p.prosecdef as security_definer,p.proconfig as settings,pg_catalog.pg_get_userbyid(p.proowner) as owner from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid=p.pronamespace where n.nspname not like 'pg_%' and n.nspname <> 'information_schema' order by 1,2,3"
  triggers = "select n.nspname as schema_name,c.relname as relation_name,t.tgname as name,t.tgenabled as enabled,pg_catalog.pg_get_triggerdef(t.oid,true) as definition from pg_catalog.pg_trigger t join pg_catalog.pg_class c on c.oid=t.tgrelid join pg_catalog.pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname not like 'pg_%' order by 1,2,3"
  policies = "select schemaname,tablename,policyname,permissive,roles,cmd,qual,with_check from pg_catalog.pg_policies order by 1,2,3"
  extensions = "select e.extname as name,e.extversion as version,n.nspname as schema_name from pg_catalog.pg_extension e join pg_catalog.pg_namespace n on n.oid=e.extnamespace order by 1"
  types = "select n.nspname as schema_name,t.typname as name,t.typtype,pg_catalog.format_type(t.oid,null) as formatted_type from pg_catalog.pg_type t join pg_catalog.pg_namespace n on n.oid=t.typnamespace where n.nspname not like 'pg_%' and n.nspname <> 'information_schema' and t.typtype in ('e','d','c') and t.typname not like '\\_%' order by 1,2"
  publications = "select p.pubname as name,p.puballtables,p.pubinsert,p.pubupdate,p.pubdelete,p.pubtruncate from pg_catalog.pg_publication p order by 1"
  publication_tables = "select pubname,schemaname,tablename from pg_catalog.pg_publication_tables order by 1,2,3"
  roles = "select rolname as name,rolcanlogin,rolinherit,rolcreaterole,rolcreatedb,rolreplication,rolbypassrls from pg_catalog.pg_roles order by 1"
  role_memberships = "select parent.rolname as role_name,member.rolname as member_name,m.admin_option from pg_catalog.pg_auth_members m join pg_catalog.pg_roles parent on parent.oid=m.roleid join pg_catalog.pg_roles member on member.oid=m.member order by 1,2"
  table_grants = "select table_schema,table_name,grantee,privilege_type,is_grantable from information_schema.table_privileges order by 1,2,3,4"
  sequences = "select schemaname,sequencename,sequenceowner,data_type,start_value,min_value,max_value,increment_by,cycle,cache_size from pg_catalog.pg_sequences order by 1,2"
  storage_buckets = "select id,name,public,file_size_limit,allowed_mime_types from storage.buckets order by id"
  storage_objects = "select bucket_id,name,owner,metadata->>'mimetype' as content_type,metadata->>'size' as size_bytes,metadata->>'cacheControl' as cache_control from storage.objects order by bucket_id,name"
  cron_jobs = "select jobid,schedule,active,username,database,md5(command) as command_md5 from cron.job order by jobid"
  migration_ledger = "select version,name from supabase_migrations.schema_migrations order by version"
  vault_references = "select id,name,description from vault.secrets order by name"
  version = "select current_setting('server_version') as server_version,current_setting('TimeZone') as timezone,current_setting('search_path') as search_path"
}

New-Item -ItemType Directory -Path $destination -Force | Out-Null
$inventory = [ordered]@{
  source_project_ref = $SourceProjectRef
  captured_at_utc = [DateTime]::UtcNow.ToString('o')
  source_region = $project.region
  method = 'Supabase Management API read-only SQL endpoint; separate requests, not one consistent snapshot'
  status = 'partial'
  sections = [ordered]@{}
  gaps = @()
}
if ($SkipExactCounts -and $ReuseExactCounts) { throw 'Choose either SkipExactCounts or ReuseExactCounts.' }
$previousCounts = $null
if ($ReuseExactCounts) {
  $previousPath = Join-Path $destination 'inventory.json'
  if (-not (Test-Path -LiteralPath $previousPath -PathType Leaf)) { throw 'No previous exact counts to reuse.' }
  $previous = Get-Content -LiteralPath $previousPath -Raw | ConvertFrom-Json
  if ($previous.source_project_ref -cne $SourceProjectRef -or -not $previous.sections.table_counts) { throw 'Previous exact counts do not match the source.' }
  $previousCounts = @($previous.sections.table_counts)
  $inventory['exact_counts_captured_at_utc'] = $previous.captured_at_utc
}
foreach ($name in $queries.Keys) {
  try {
    $rows = @(Invoke-ManagementRead '/database/query/read-only' 'POST' $queries[$name])
    $inventory.sections[$name] = $rows
  } catch {
    $inventory.sections[$name] = @()
    $inventory.gaps += "$name`: read-only query unavailable"
  }
}
try {
  $remoteFunctions = @(Invoke-ManagementRead '/functions')
  $inventory.sections['edge_functions'] = @($remoteFunctions | Select-Object slug,name,status,version,verify_jwt,source_sha256,import_map)
} catch {
  $inventory.sections['edge_functions'] = @()
  $inventory.gaps += 'Edge Function list unavailable'
}
try {
  $remoteBuckets = @(Invoke-ManagementRead '/storage/buckets')
  $inventory.sections['management_storage_buckets'] = @($remoteBuckets | ForEach-Object {
    [ordered]@{ id=$_.id; name=$_.name; public=$_.public }
  })
} catch {
  $inventory.sections['management_storage_buckets'] = @()
  $inventory.gaps += 'Management Storage bucket list unavailable'
}
try {
  $authConfig = Invoke-ManagementRead '/config/auth'
  $inventory.sections['auth_config_keys'] = @($authConfig.PSObject.Properties.Name | Sort-Object)
  $inventory.gaps += 'Auth config names captured; values require secure operator review'
} catch {
  $inventory.sections['auth_config_keys'] = @()
  $inventory.gaps += 'Auth config unavailable'
}
try {
  $remoteSecrets = @(Invoke-ManagementRead '/secrets')
  $inventory.sections['edge_secret_names'] = @($remoteSecrets | ForEach-Object { $_.name } | Where-Object { $_ } | Sort-Object -Unique)
  $inventory.gaps += 'Edge secret names captured; values are intentionally not stored'
} catch {
  $inventory.sections['edge_secret_names'] = @()
  $inventory.gaps += 'Edge secret names unavailable'
}
if ($ReuseExactCounts) {
  $inventory.sections['table_counts'] = $previousCounts
  $inventory.gaps += 'exact row counts reused from an earlier read-only pass; see exact_counts_captured_at_utc'
} elseif (-not $SkipExactCounts) {
  $counts = [System.Collections.Generic.List[object]]::new()
  $tables = @($inventory.sections.relations | Where-Object { $_.relkind -in @('r','p') -and -not $_.relispartition })
  for ($offset = 0; $offset -lt $tables.Count; $offset += 20) {
    $batch = @($tables | Select-Object -Skip $offset -First 20)
    $parts = @($batch | ForEach-Object {
      $schema = [string]$_.schema_name
      $table = [string]$_.name
      $quoted = '"' + $schema.Replace('"','""') + '"."' + $table.Replace('"','""') + '"'
      "select '$($schema.Replace("'","''"))' as schema_name,'$($table.Replace("'","''"))' as table_name,count(*)::bigint as row_count from $quoted"
    })
    try {
      $answers = @(Invoke-ManagementRead '/database/query/read-only' 'POST' ($parts -join ' union all '))
      if ($answers.Count -ne $batch.Count) { throw 'Count batch returned an unexpected number of rows.' }
      foreach ($answer in $answers) {
        $counts.Add([ordered]@{ schema_name=$answer.schema_name; table_name=$answer.table_name; row_count=$answer.row_count })
      }
    } catch {
      foreach ($relation in $batch) {
        $schema = [string]$relation.schema_name
        $table = [string]$relation.name
        $quoted = '"' + $schema.Replace('"','""') + '"."' + $table.Replace('"','""') + '"'
        try {
          $answer = Invoke-ManagementRead '/database/query/read-only' 'POST' "select count(*)::bigint as row_count from $quoted"
          $counts.Add([ordered]@{ schema_name=$schema; table_name=$table; row_count=$answer.row_count })
        } catch {
          $counts.Add([ordered]@{ schema_name=$schema; table_name=$table; row_count=$null; status='inaccessible' })
          $inventory.gaps += "exact count inaccessible: $schema.$table"
        }
      }
    }
    Write-Information "Counted $([Math]::Min($offset + 20, $tables.Count)) of $($tables.Count) relations."
  }
  $inventory.sections['table_counts'] = @($counts)
} else { $inventory.gaps += 'exact row counts skipped' }
$inventory.gaps += @(
  'row-content and primary-key hashes require a consistent privileged database snapshot',
  'Auth records and Storage object bytes are not exported by this metadata collector',
  'Edge Function source, secret values and project settings require separate exports'
)
$path = Join-Path $destination 'inventory.json'
$inventory | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $path -Encoding utf8
$sha = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
Write-Output ([ordered]@{ status='partial'; project_ref=$SourceProjectRef; evidence_path=$path; sha256=$sha; sections=@($inventory.sections.Keys); gap_count=$inventory.gaps.Count } | ConvertTo-Json -Compress)
