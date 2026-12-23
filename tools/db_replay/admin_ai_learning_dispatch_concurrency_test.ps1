param(
  [Parameter(Mandatory = $true)][string] $PgBin,
  [Parameter(Mandatory = $true)][string] $WorkDir,
  [Parameter(Mandatory = $true)][int] $Port
)

$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath($WorkDir)
$expectedData = [System.IO.Path]::GetFullPath((Join-Path $root 'data'))
if (-not (Test-Path -LiteralPath $expectedData -PathType Container)) {
  throw "The isolated replay data directory does not exist: $expectedData"
}
$psql = Join-Path $PgBin 'psql.exe'
if (-not (Test-Path -LiteralPath $psql -PathType Leaf)) {
  throw "psql was not found at $psql"
}

$jobId = [guid]::NewGuid().ToString()
$query = "select jsonb_build_object('claimed', public.admin_ai_learning_dispatch_claim('$jobId'::uuid,false) is not null);"
$sessionSql = @"
\set ON_ERROR_STOP on
begin;
set role service_role;
$query
select pg_sleep(1);
commit;
"@
$sessionA = Join-Path $root "admin-ai-dispatch-a-$jobId.sql"
$sessionB = Join-Path $root "admin-ai-dispatch-b-$jobId.sql"
$outputA = Join-Path $root "admin-ai-dispatch-a-$jobId.out"
$outputB = Join-Path $root "admin-ai-dispatch-b-$jobId.out"
$errorA = Join-Path $root "admin-ai-dispatch-a-$jobId.err"
$errorB = Join-Path $root "admin-ai-dispatch-b-$jobId.err"
[System.IO.File]::WriteAllText($sessionA, $sessionSql)
[System.IO.File]::WriteAllText($sessionB, $sessionSql)

$env:PGHOST = '127.0.0.1'
$env:PGPORT = "$Port"
$env:PGUSER = 'postgres'
$env:PGPASSWORD = ''
$setup = "update ai.admin_ai_learning_dispatch_state set enabled=true, suspended_reason=null, dispatch_token_hash=null, dispatch_lease_expires_at=null, dispatch_generation=dispatch_generation+1 where singleton; insert into ai.admin_ai_learning_generation_jobs(id,dataset_version,generator_version,status) values ('$jobId'::uuid,'dispatch-concurrency-test-v1','admin-ai-learning-seeds-v1','pending');"
& $psql -X -q -v ON_ERROR_STOP=1 -d postgres -c $setup
if ($LASTEXITCODE -ne 0) { throw 'Could not create the isolated dispatch fixture.' }

try {
  $argsA = "-X -qAt -v ON_ERROR_STOP=1 -d postgres -f `"$sessionA`""
  $argsB = "-X -qAt -v ON_ERROR_STOP=1 -d postgres -f `"$sessionB`""
  $processA = Start-Process -FilePath $psql -ArgumentList $argsA -PassThru `
    -RedirectStandardOutput $outputA -RedirectStandardError $errorA -WindowStyle Hidden
  $processB = Start-Process -FilePath $psql -ArgumentList $argsB -PassThru `
    -RedirectStandardOutput $outputB -RedirectStandardError $errorB -WindowStyle Hidden
  Wait-Process -Id $processA.Id -Timeout 25 -ErrorAction SilentlyContinue
  Wait-Process -Id $processB.Id -Timeout 25 -ErrorAction SilentlyContinue
  $processA.Refresh()
  $processB.Refresh()
  if (-not $processA.HasExited) { Stop-Process -Id $processA.Id -Force; throw 'First dispatch session timed out.' }
  if (-not $processB.HasExited) { Stop-Process -Id $processB.Id -Force; throw 'Second dispatch session timed out.' }
  if ($processA.ExitCode -ne 0) { throw (Get-Content -LiteralPath $errorA -Raw) }
  if ($processB.ExitCode -ne 0) { throw (Get-Content -LiteralPath $errorB -Raw) }

  $claims = @()
  foreach ($file in @($outputA, $outputB)) {
    $jsonLine = Get-Content -LiteralPath $file | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -First 1
    if (-not $jsonLine) { throw "Concurrent dispatch result was missing from $file" }
    $claims += [bool](ConvertFrom-Json $jsonLine).claimed
  }
  $winnerCount = @($claims | Where-Object { $_ }).Count
  if ($winnerCount -ne 1) {
    throw "Expected exactly one active dispatch lease, observed $winnerCount."
  }
  Write-Output 'PASS: two concurrent PostgreSQL sessions produced exactly one active learning dispatcher lease.'
}
finally {
  $cleanup = "delete from ai.admin_ai_learning_generation_jobs where id='$jobId'::uuid; update ai.admin_ai_learning_dispatch_state set enabled=false, dispatch_token_hash=null, dispatch_lease_expires_at=null, dispatch_generation=dispatch_generation+1 where singleton;"
  & $psql -X -q -v ON_ERROR_STOP=1 -d postgres -c $cleanup | Out-Null
  foreach ($temporaryFile in @($sessionA,$sessionB,$outputA,$outputB,$errorA,$errorB)) {
    if (Test-Path -LiteralPath $temporaryFile -PathType Leaf) {
      Remove-Item -LiteralPath $temporaryFile -Force
    }
  }
}
