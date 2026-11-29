$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$outDir=Join-Path $root '.tmp/phase4-backup'
New-Item -ItemType Directory -Force $outDir | Out-Null
$line=[System.IO.File]::ReadAllLines((Join-Path $root '.env')) | Where-Object {$_ -match '^PASSWORD='} | Select-Object -Last 1
$env:PGPASSWORD=($line -split '=',2)[1].Trim().Trim('"').Trim("'")
$env:PGSSLMODE='require'
$psql=Join-Path $root '.tools/postgresql17/bin/psql.exe'
$queries=[ordered]@{
  'functions.jsonl'=@'
select row_to_json(x) from (
  select n.nspname as schema_name,p.proname as function_name,
    pg_get_function_identity_arguments(p.oid) as arguments,pg_get_functiondef(p.oid) as definition
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by n.nspname,p.proname,arguments
) x
'@;
  'triggers.jsonl'=@'
select row_to_json(x) from (
  select n.nspname as schema_name,c.relname as table_name,t.tgname as trigger_name,
    pg_get_triggerdef(t.oid,true) as definition
  from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace
  where not t.tgisinternal and n.nspname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by n.nspname,c.relname,t.tgname
) x
'@;
  'policies.jsonl'=@'
select row_to_json(x) from (
  select schemaname,tablename,policyname,permissive,roles,cmd,qual,with_check
  from pg_policies where schemaname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by schemaname,tablename,policyname
) x
'@;
  'tables-columns.jsonl'=@'
select row_to_json(x) from (
  select c.table_schema,c.table_name,c.column_name,c.ordinal_position,c.data_type,c.udt_name,c.is_nullable,c.column_default
  from information_schema.columns c where c.table_schema in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by c.table_schema,c.table_name,c.ordinal_position
) x
'@;
  'constraints.jsonl'=@'
select row_to_json(x) from (
  select n.nspname as schema_name,c.relname as table_name,k.conname as constraint_name,
    k.contype,pg_get_constraintdef(k.oid,true) as definition
  from pg_constraint k join pg_class c on c.oid=k.conrelid join pg_namespace n on n.oid=c.relnamespace
  where n.nspname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by n.nspname,c.relname,k.conname
) x
'@;
  'indexes.jsonl'=@'
select row_to_json(x) from (
  select schemaname,tablename,indexname,indexdef from pg_indexes
  where schemaname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by schemaname,tablename,indexname
) x
'@;
  'views.jsonl'=@'
select row_to_json(x) from (
  select n.nspname as schema_name,c.relname as view_name,c.relkind,
    pg_get_viewdef(c.oid,true) as definition
  from pg_class c join pg_namespace n on n.oid=c.relnamespace
  where c.relkind in ('v','m') and n.nspname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by n.nspname,c.relname
) x
'@;
  'rls-flags.jsonl'=@'
select row_to_json(x) from (
  select n.nspname as schema_name,c.relname as table_name,c.relrowsecurity,c.relforcerowsecurity
  from pg_class c join pg_namespace n on n.oid=c.relnamespace
  where c.relkind='r' and n.nspname in ('public','core','identity','catalog','orders','marketing','inventory','loyalty','engagement','payments','subscriptions','ai','storage','auth')
  order by n.nspname,c.relname
) x
'@;
  'realtime.jsonl'=@'
select row_to_json(x) from (
  select pubname,schemaname,tablename from pg_publication_tables order by pubname,schemaname,tablename
) x
'@;
  'extensions.jsonl'=@'
select row_to_json(x) from (
  select e.extname,e.extversion,n.nspname as schema_name from pg_extension e join pg_namespace n on n.oid=e.extnamespace order by e.extname
) x
'@;
  'settings.jsonl'=@'
select row_to_json(x) from (
  select 'brand' as setting_kind,b.id::text as id,to_jsonb(b) as value from core.brands b
  union all
  select 'branch' as setting_kind,b.id::text as id,to_jsonb(b) as value from core.branches b
) x
'@
}
try {
  foreach($entry in $queries.GetEnumerator()) {
    $dest=Join-Path $outDir $entry.Key
    & $psql -w -X -q -t -A -h 'db.webzzasosevzymftgszn.supabase.co' -U postgres -d postgres -c $entry.Value -o $dest 2> (Join-Path $outDir 'snapshot-errors.log')
    if($LASTEXITCODE -ne 0){throw "Snapshot failed: $($entry.Key)"}
    Write-Output "$($entry.Key) lines=$((Get-Content $dest | Measure-Object -Line).Lines) bytes=$((Get-Item $dest).Length)"
  }
} finally {Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue}
