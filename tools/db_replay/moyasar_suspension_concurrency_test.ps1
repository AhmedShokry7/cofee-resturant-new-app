param([string]$PgBin,[string]$WorkDir,[int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'
$env:PGHOST='127.0.0.1'; $env:PGPORT="$Port"; $env:PGUSER='postgres'; $env:PGPASSWORD=''
$user=[guid]::NewGuid().ToString(); $owner=[guid]::NewGuid().ToString()
$first=[guid]::NewGuid().ToString(); $second=[guid]::NewGuid().ToString()
$tag=[guid]::NewGuid().ToString('N').Substring(0,12)
$files=@(
  (Join-Path $WorkDir "moyasar-suspend-reserve-first-$tag.sql"),
  (Join-Path $WorkDir "moyasar-suspend-first-$tag.sql"),
  (Join-Path $WorkDir "moyasar-suspend-reserve-second-$tag.sql"),
  (Join-Path $WorkDir "moyasar-suspend-last-$tag.sql")
)
$sessions=@()
function Invoke-Psql([string]$Sql,[bool]$AllowFailure=$false) {
  $out=& $psql -At -v ON_ERROR_STOP=1 -d postgres -c $Sql 2>&1
  $code=$LASTEXITCODE
  if ($code -ne 0 -and -not $AllowFailure) { throw "psql failed: $($out -join "`n")" }
  return [pscustomobject]@{Code=$code;Output=($out -join "`n")}
}
function Start-Psql([string]$App,[string]$File,[switch]$Hold) {
  $info=[Diagnostics.ProcessStartInfo]::new(); $info.FileName=$psql
  $source=if($Hold){'-'}else{$File}
  $info.RedirectStandardInput=$Hold.IsPresent
  foreach($arg in @('-X','-At','-q','-v','ON_ERROR_STOP=1','-d','postgres','-f',$source)){[void]$info.ArgumentList.Add($arg)}
  foreach($key in @('PGHOST','PGPORT','PGUSER','PGPASSWORD')){$info.Environment[$key]=[Environment]::GetEnvironmentVariable($key)}
  $info.Environment['PGAPPNAME']=$App; $info.UseShellExecute=$false; $info.CreateNoWindow=$true
  $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true
  $p=[Diagnostics.Process]::new(); $p.StartInfo=$info
  if(-not $p.Start()){throw "Could not start $App"}
  $s=[pscustomobject]@{Process=$p;Out=$p.StandardOutput.ReadToEndAsync();Err=$p.StandardError.ReadToEndAsync()}
  $script:sessions += $s
  if($Hold){
    $p.StandardInput.WriteLine((Get-Content -LiteralPath $File -Raw))
    $p.StandardInput.Flush()
  }
  return $s
}
function Wait-ForLock([string]$App,[string]$Blocker) {
  for($i=0;$i -lt 60;$i++){
    if((Invoke-Psql "select count(*) from pg_stat_activity w join pg_stat_activity b on b.pid=any(pg_blocking_pids(w.pid)) where w.application_name='$App' and w.wait_event_type='Lock' and b.application_name='$Blocker'").Output.Trim() -eq '1'){return}
    Start-Sleep -Milliseconds 100
  }
  throw "$App did not wait on the payment-control row lock"
}
function Wait-Session($Session,[int]$Timeout=12000) {
  if(-not $Session.Process.WaitForExit($Timeout)){throw 'Concurrency session timed out'}
}
try {
  [void](Invoke-Psql "insert into auth.users(id,email) values('$user','suspension-$tag@test.local'),('$owner','suspension-owner-$tag@test.local')")
  [void](Invoke-Psql "insert into identity.staff_members(user_id,status,full_name,email) values('$owner','active','Suspension Test Owner','suspension-owner-$tag@test.local')")
  [void](Invoke-Psql "insert into identity.staff_roles(staff_id,role_id,branch_id) select sm.id,r.id,null from identity.staff_members sm cross join identity.roles r where sm.user_id='$owner' and r.code='owner'")
  [void](Invoke-Psql "update payments.moyasar_payment_control set suspended=false,reason=null where singleton")

  $reserveFirst=@"
begin;
insert into public.moyasar_checkout_intents(payment_id,user_id,checkout_payload,checkout_key,amount,currency_code)
values('$first','$user','{}','suspend-first-$tag',1,'SAR');
set local idle_in_transaction_session_timeout='90s';
"@
  $suspendAfter=@"
begin;
update payments.moyasar_payment_control set suspended=true,reason='suspension race fixture',changed_at=clock_timestamp() where singleton;
select pg_sleep(0.2);
commit;
"@
  Set-Content -LiteralPath $files[0] -Value $reserveFirst -Encoding utf8
  Set-Content -LiteralPath $files[1] -Value $suspendAfter -Encoding utf8
  # Keep the holder open until PostgreSQL confirms the actual blocking PID.
  # A fixed sleep can expire while Windows starts the second psql process.
  $holder=Start-Psql "suspend-reserve-first-$tag" $files[0] -Hold
  $ready=$false
  for($i=0;$i -lt 60;$i++){
    if((Invoke-Psql "select count(*) from pg_stat_activity where application_name='suspend-reserve-first-$tag' and state='idle in transaction' and query ilike 'set local idle_in_transaction_session_timeout%'").Output.Trim() -eq '1'){$ready=$true;break}
    if($holder.Process.HasExited){break}; Start-Sleep -Milliseconds 100
  }
  if(-not $ready){throw 'Initial checkout reservation did not acquire the shared payment-control lock'}
  $suspender=Start-Psql "suspend-after-reserve-$tag" $files[1]
  Wait-ForLock "suspend-after-reserve-$tag" "suspend-reserve-first-$tag"
  $holder.Process.StandardInput.WriteLine('commit;')
  $holder.Process.StandardInput.Close()
  Wait-Session $holder; Wait-Session $suspender
  if($holder.Process.ExitCode -ne 0 -or $suspender.Process.ExitCode -ne 0){throw 'First concurrency ordering failed'}
  if((Invoke-Psql "select suspended from payments.moyasar_payment_control where singleton").Output.Trim() -ne 't'){throw 'Suspension did not commit after the existing reservation'}
  $denied=Invoke-Psql "insert into public.moyasar_checkout_intents(payment_id,user_id,checkout_payload,checkout_key,amount,currency_code) values('$second','$user','{}','suspend-denied-$tag',1,'SAR')" $true
  if($denied.Code -eq 0 -or $denied.Output -notmatch 'new electronic payment attempts are suspended'){throw 'A new checkout was accepted after suspension completed'}

  [void](Invoke-Psql "update payments.moyasar_payment_control set suspended=false,reason=null where singleton")
  $suspendFirst=@"
begin;
update payments.moyasar_payment_control set suspended=true,reason='suspension race fixture',changed_at=clock_timestamp() where singleton;
set local idle_in_transaction_session_timeout='90s';
"@
  $reserveAfter=@"
begin;
insert into public.moyasar_checkout_intents(payment_id,user_id,checkout_payload,checkout_key,amount,currency_code)
values('$second','$user','{}','suspend-denied-$tag',1,'SAR');
commit;
"@
  Set-Content -LiteralPath $files[2] -Value $suspendFirst -Encoding utf8
  Set-Content -LiteralPath $files[3] -Value $reserveAfter -Encoding utf8
  $holder=Start-Psql "suspend-first-$tag" $files[2] -Hold
  $ready=$false
  for($i=0;$i -lt 60;$i++){
    if((Invoke-Psql "select count(*) from pg_stat_activity where application_name='suspend-first-$tag' and state='idle in transaction' and query ilike 'set local idle_in_transaction_session_timeout%'").Output.Trim() -eq '1'){$ready=$true;break}
    if($holder.Process.HasExited){break}; Start-Sleep -Milliseconds 100
  }
  if(-not $ready){throw 'Suspension did not acquire the payment-control row lock'}
  $waiter=Start-Psql "suspend-reservation-waiter-$tag" $files[3]
  Wait-ForLock "suspend-reservation-waiter-$tag" "suspend-first-$tag"
  $holder.Process.StandardInput.WriteLine('commit;')
  $holder.Process.StandardInput.Close()
  Wait-Session $holder; Wait-Session $waiter
  if($holder.Process.ExitCode -ne 0){throw 'Suspension transaction failed'}
  if($waiter.Process.ExitCode -eq 0 -or $waiter.Err.Result -notmatch 'new electronic payment attempts are suspended'){
    throw 'Reservation waiting behind a committed suspension was not rejected'
  }
  Write-Host 'ok   suspension and checkout reservation serialize in both lock orderings; existing reservations remain intact'
} finally {
  foreach($session in $sessions){if($null -ne $session -and -not $session.Process.HasExited){try{$session.Process.Kill($true);$session.Process.WaitForExit()}catch{}}}
  try {
    [void](Invoke-Psql "update payments.moyasar_payment_control set suspended=false,reason=null where singleton; delete from public.moyasar_checkout_intents where payment_id in ('$first','$second'); delete from identity.staff_roles where staff_id in (select id from identity.staff_members where user_id='$owner'); delete from hr.employment_records where staff_id in (select id from identity.staff_members where user_id='$owner'); delete from identity.staff_members where user_id='$owner'; delete from auth.users where id in ('$user','$owner')")
  } catch { Write-Error "Fixture cleanup failed: $_" }
  foreach($file in $files){if(Test-Path -LiteralPath $file){Remove-Item -LiteralPath $file -Force}}
}
