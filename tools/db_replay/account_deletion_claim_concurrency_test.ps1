param(
  [Parameter(Mandatory = $true)][string] $PgBin,
  [Parameter(Mandatory = $true)][string] $WorkDir,
  [Parameter(Mandatory = $true)][int] $Port
)

$ErrorActionPreference = 'Stop'
$psql = Join-Path $PgBin 'psql.exe'
$env:PGHOST = '127.0.0.1'
$env:PGPORT = "$Port"
$env:PGUSER = 'postgres'
$env:PGPASSWORD = ''

$tag = [guid]::NewGuid().ToString('N').Substring(0, 12).ToLowerInvariant()
$admin = [guid]::NewGuid().ToString()
$customer = [guid]::NewGuid().ToString()
$staff = [guid]::NewGuid().ToString()
$requestId = [guid]::NewGuid().ToString()
$adminEmail = "deletion-admin-$tag@test.local"
$customerEmail = "deletion-customer-$tag@test.local"
$adminApp = "deletion-claim-admin-$tag"
$waiterApp = "deletion-claim-waiter-$tag"
$setup = Join-Path $WorkDir "deletion-claim-$tag-setup.sql"
$holderSql = Join-Path $WorkDir "deletion-claim-$tag-holder.sql"
$waiterSql = Join-Path $WorkDir "deletion-claim-$tag-waiter.sql"
$cleanupSql = Join-Path $WorkDir "deletion-claim-$tag-cleanup.sql"
$holder = $null
$waiter = $null
$permissionExisted = $false

function Invoke-Psql([string[]] $ArgsList) {
  $output = & $psql @ArgsList 2>&1
  if ($LASTEXITCODE -ne 0) {
    throw "psql failed ($LASTEXITCODE): $($output -join "`n")"
  }
  return $output
}

function Start-Psql([string] $ApplicationName, [string] $File) {
  $info = [System.Diagnostics.ProcessStartInfo]::new()
  $info.FileName = $psql
  foreach ($argument in @('-A', '-t', '-v', 'ON_ERROR_STOP=1', '-d', 'postgres', '-f', $File)) {
    [void] $info.ArgumentList.Add($argument)
  }
  $info.Environment['PGHOST'] = $env:PGHOST
  $info.Environment['PGPORT'] = $env:PGPORT
  $info.Environment['PGUSER'] = $env:PGUSER
  $info.Environment['PGPASSWORD'] = $env:PGPASSWORD
  $info.Environment['PGAPPNAME'] = $ApplicationName
  $info.UseShellExecute = $false
  $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $true
  $info.RedirectStandardError = $true
  $process = [System.Diagnostics.Process]::new()
  $process.StartInfo = $info
  if (-not $process.Start()) { throw "Could not start psql for $ApplicationName" }
  return [pscustomobject]@{
    Process = $process
    Out = $process.StandardOutput.ReadToEndAsync()
    Err = $process.StandardError.ReadToEndAsync()
  }
}

try {
  $permissionExisted = (Invoke-Psql @(
      '-At', '-d', 'postgres', '-c',
      "select exists(select 1 from identity.role_permissions rp join identity.roles r on r.id=rp.role_id join identity.permissions p on p.id=rp.permission_id where r.code='manager' and p.code='admin.staff.write');"
    )).Trim() -eq 't'

  @"
\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values ('$admin','$adminEmail'),('$customer','$customerEmail');
insert into identity.profiles(id,full_name,email) values ('$customer','Deletion Concurrency Test','$customerEmail')
on conflict(id) do update set full_name=excluded.full_name,email=excluded.email;
insert into identity.staff_members(id,user_id,status,full_name,email) values ('$staff','$admin','active','Deletion Test Admin','$adminEmail');
insert into identity.staff_roles(staff_id,role_id,branch_id) select '$staff',id,null from identity.roles where code='manager';
insert into identity.role_permissions(role_id,permission_id) select r.id,p.id from identity.roles r join identity.permissions p on p.code='admin.staff.write' where r.code='manager' on conflict do nothing;
insert into identity.account_deletion_requests(id,user_id) values ('$requestId','$customer');
commit;
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v', 'ON_ERROR_STOP=1', '-d', 'postgres', '-f', $setup) | Out-Null

  @"
\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"$admin","role":"authenticated","aud":"authenticated"}',true);
select set_config('request.jwt.claim.sub','$admin',true);
select set_config('request.jwt.claim.role','authenticated',true);
select public.admin_claim_account_deletion_v2('$requestId');
select pg_sleep(3);
commit;
"@ | Set-Content -LiteralPath $holderSql -Encoding utf8

  @"
\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claims','{"sub":"$admin","role":"authenticated","aud":"authenticated"}',false);
select set_config('request.jwt.claim.sub','$admin',false);
select set_config('request.jwt.claim.role','authenticated',false);
select public.admin_claim_account_deletion_v2('$requestId');
"@ | Set-Content -LiteralPath $waiterSql -Encoding utf8

  $holder = Start-Psql $adminApp $holderSql
  $holderReady = $false
  for ($attempt = 0; $attempt -lt 80; $attempt++) {
    $count = (Invoke-Psql @(
        '-At', '-d', 'postgres', '-c',
        "select count(*) from pg_stat_activity where application_name='$adminApp' and query ilike '%pg_sleep%';"
      )).Trim()
    if ($count -eq '1') { $holderReady = $true; break }
    if ($holder.Process.HasExited) { break }
    Start-Sleep -Milliseconds 100
  }
  if (-not $holderReady) { throw 'First worker did not hold its claim transaction.' }

  $waiter = Start-Psql $waiterApp $waiterSql
  $waiterBlocked = $false
  for ($attempt = 0; $attempt -lt 80; $attempt++) {
    $count = (Invoke-Psql @(
        '-At', '-d', 'postgres', '-c',
        "select count(*) from pg_stat_activity where application_name='$waiterApp' and wait_event_type='Lock';"
      )).Trim()
    if ($count -eq '1') { $waiterBlocked = $true; break }
    if ($waiter.Process.HasExited) { break }
    Start-Sleep -Milliseconds 100
  }
  if (-not $waiterBlocked) { throw 'Second worker did not wait on the active claim row lock.' }

  if (-not $holder.Process.WaitForExit(10000)) { throw 'First worker did not finish.' }
  if ($holder.Process.ExitCode -ne 0) { throw "First worker failed: $($holder.Err.Result)" }
  if (-not $waiter.Process.WaitForExit(10000)) { throw 'Second worker did not finish after lock release.' }
  $waiterText = "$($waiter.Out.Result)`n$($waiter.Err.Result)"
  if ($waiter.Process.ExitCode -eq 0 -or $waiterText -notmatch 'active') {
    throw "Second worker was not rejected after the first claim committed: $waiterText"
  }

  $state = (Invoke-Psql @(
      '-At', '-d', 'postgres', '-c',
      "select status||':'||attempt_count||':'||(claim_token is not null)::text from identity.account_deletion_requests where id='$requestId';"
    )).Trim()
  if ($state -ne 'processing:1:true') { throw "Expected one active claim, got '$state'." }
  Write-Host 'ok   two concurrent Admin workers produce exactly one active claim'
} finally {
  foreach ($session in @($waiter, $holder)) {
    if ($null -ne $session -and -not $session.Process.HasExited) {
      try { $session.Process.Kill($true); $session.Process.WaitForExit() } catch { }
    }
  }

  if (Test-Path -LiteralPath $setup) {
    $permissionCleanup = if ($permissionExisted) { '' } else {
      "delete from identity.role_permissions where role_id=(select id from identity.roles where code='manager') and permission_id=(select id from identity.permissions where code='admin.staff.write');"
    }
    @"
delete from identity.account_deletion_requests where id='$requestId';
delete from identity.staff_roles where staff_id='$staff';
delete from hr.employment_records where staff_id='$staff';
delete from identity.staff_members where id='$staff';
$permissionCleanup
delete from identity.profiles where id='$customer';
delete from auth.users where id in ('$admin','$customer');
"@ | Set-Content -LiteralPath $cleanupSql -Encoding utf8
    try { Invoke-Psql @('-v', 'ON_ERROR_STOP=1', '-d', 'postgres', '-f', $cleanupSql) | Out-Null }
    catch { Write-Error "Synthetic account-deletion concurrency cleanup failed: $_" }
  }

  foreach ($file in @($setup, $holderSql, $waiterSql, $cleanupSql)) {
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
  }
}
