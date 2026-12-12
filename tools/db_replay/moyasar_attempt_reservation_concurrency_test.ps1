param([string]$PgBin, [string]$WorkDir, [int]$Port)
$ErrorActionPreference = 'Stop'
$psql = Join-Path $PgBin 'psql.exe'
$env:PGHOST = '127.0.0.1'; $env:PGPORT = "$Port"; $env:PGUSER = 'postgres'; $env:PGPASSWORD = ''
$user = [guid]::NewGuid().ToString()
$first = [guid]::NewGuid().ToString()
$second = [guid]::NewGuid().ToString()
$tag = [guid]::NewGuid().ToString('N').Substring(0,12)
$oneFile = Join-Path $WorkDir "moyasar-reserve-$tag-one.sql"
$twoFile = Join-Path $WorkDir "moyasar-reserve-$tag-two.sql"
$sessions = @()
function Invoke-Psql([string]$Sql) {
  $out = & $psql -At -v ON_ERROR_STOP=1 -d postgres -c $Sql 2>&1
  if ($LASTEXITCODE -ne 0) { throw "psql failed: $($out -join "`n")" }
  return ($out -join "`n").Trim()
}
function Start-Psql([string]$App,[string]$File) {
  $info = [Diagnostics.ProcessStartInfo]::new()
  $info.FileName = $psql
  foreach ($arg in @('-At','-q','-v','ON_ERROR_STOP=1','-d','postgres','-f',$File)) { [void]$info.ArgumentList.Add($arg) }
  foreach ($key in @('PGHOST','PGPORT','PGUSER','PGPASSWORD')) { $info.Environment[$key] = [Environment]::GetEnvironmentVariable($key) }
  $info.Environment['PGAPPNAME'] = $App
  $info.UseShellExecute = $false; $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
  $process = [Diagnostics.Process]::new(); $process.StartInfo = $info
  if (-not $process.Start()) { throw "Could not start $App" }
  $session = [pscustomobject]@{ Process=$process; Out=$process.StandardOutput.ReadToEndAsync(); Err=$process.StandardError.ReadToEndAsync() }
  $script:sessions += $session
  return $session
}
try {
  Invoke-Psql "insert into auth.users(id,email) values ('$user','reservation-$tag@test.local')" | Out-Null
  $payload = '{"cart_revision":42,"payment_method_code":"card"}'
  @"
begin;
set local role service_role;
set local "request.jwt.claim.role" = 'service_role';
select public.reserve_moyasar_checkout_intent('$user','$first','device-one-$tag','$payload'::jsonb,10,'SAR');
select pg_sleep(3);
commit;
"@ | Set-Content -LiteralPath $oneFile -Encoding utf8
  @"
begin;
set local role service_role;
set local "request.jwt.claim.role" = 'service_role';
select public.reserve_moyasar_checkout_intent('$user','$second','device-two-$tag','$payload'::jsonb,10,'SAR');
commit;
"@ | Set-Content -LiteralPath $twoFile -Encoding utf8
  $holderApp = "moyasar-reserve-holder-$tag"
  $waiterApp = "moyasar-reserve-waiter-$tag"
  $holder = Start-Psql $holderApp $oneFile
  $held = $false
  for ($i=0; $i -lt 50; $i++) {
    if ((Invoke-Psql "select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%'") -eq '1') { $held = $true; break }
    if ($holder.Process.HasExited) { break }; Start-Sleep -Milliseconds 100
  }
  if (-not $held) { throw 'First reservation did not hold its transaction lock' }
  $waiter = Start-Psql $waiterApp $twoFile
  $blocked = $false
  for ($i=0; $i -lt 50; $i++) {
    if ((Invoke-Psql "select count(*) from pg_stat_activity where application_name='$waiterApp' and wait_event_type='Lock'") -eq '1') { $blocked = $true; break }
    if ($waiter.Process.HasExited) { break }; Start-Sleep -Milliseconds 100
  }
  if (-not $blocked) { throw 'Second device did not wait for the first reservation' }
  foreach ($session in @($holder,$waiter)) {
    if (-not $session.Process.WaitForExit(12000)) { throw 'Reservation session timed out' }
    if ($session.Process.ExitCode -ne 0) { throw "Reservation failed: $($session.Err.Result)" }
  }
  $rows = Invoke-Psql "select count(*) || ':' || (array_agg(payment_id))[1]::text from public.moyasar_checkout_intents where user_id='$user' and checkout_payload->>'cart_revision'='42'"
  if ($rows -ne "1:$first") { throw "Two devices allocated different attempts: $rows" }
  if (-not $waiter.Out.Result.Contains($first)) { throw 'Second device did not receive the original payment ID' }
  if (-not $waiter.Out.Result.Contains('"same_checkout": false')) { throw 'Different checkout key was not flagged for recovery' }
  Write-Host 'ok   two devices serialize on cart revision and share the original provider UUID'
} finally {
  foreach ($session in $script:sessions) {
    if ($null -ne $session -and -not $session.Process.HasExited) { try { $session.Process.Kill($true); $session.Process.WaitForExit() } catch {} }
  }
  try { Invoke-Psql "delete from public.moyasar_checkout_intents where user_id='$user'; delete from identity.profiles where id='$user'; delete from auth.users where id='$user'" | Out-Null } catch { Write-Error "Fixture cleanup failed: $_" }
  foreach ($file in @($oneFile,$twoFile)) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force } }
}
