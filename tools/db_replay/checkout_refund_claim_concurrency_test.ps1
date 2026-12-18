param([string]$PgBin, [string]$WorkDir, [int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'
$env:PGHOST='127.0.0.1'; $env:PGPORT="$Port"; $env:PGUSER='postgres'; $env:PGPASSWORD=''
$tag=[guid]::NewGuid().ToString('N').Substring(0,12).ToLowerInvariant()
$user=[guid]::NewGuid().ToString(); $payment=[guid]::NewGuid().ToString()
$holderApp="checkout-refund-holder-$tag"; $claimApp="checkout-refund-claim-$tag"
$setup=Join-Path $WorkDir "checkout-refund-$tag-setup.sql"
$holderSql=Join-Path $WorkDir "checkout-refund-$tag-holder.sql"
$claimSql=Join-Path $WorkDir "checkout-refund-$tag-claim.sql"
$sessions=@()
function Invoke-Psql([string[]]$ArgsList) {
  $out=& $psql @ArgsList 2>&1
  if($LASTEXITCODE -ne 0){throw "psql failed ($LASTEXITCODE): $($out -join "`n")"}
  return $out
}
function Start-Psql([string]$App,[string]$File) {
  $info=[System.Diagnostics.ProcessStartInfo]::new(); $info.FileName=$psql
  foreach($a in @('-At','-q','-v','ON_ERROR_STOP=1','-d','postgres','-f',$File)){[void]$info.ArgumentList.Add($a)}
  $info.Environment['PGHOST']=$env:PGHOST; $info.Environment['PGPORT']=$env:PGPORT
  $info.Environment['PGUSER']=$env:PGUSER; $info.Environment['PGPASSWORD']=$env:PGPASSWORD
  $info.Environment['PGAPPNAME']=$App; $info.UseShellExecute=$false; $info.CreateNoWindow=$true
  $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true
  $p=[System.Diagnostics.Process]::new(); $p.StartInfo=$info
  if(-not $p.Start()){throw "Could not start psql for $App"}
  $entry=[pscustomobject]@{Process=$p;Out=$p.StandardOutput.ReadToEndAsync();Err=$p.StandardError.ReadToEndAsync()}
  $script:sessions += $entry
  return $entry
}
try {
  @"
begin;
insert into auth.users(id,email) values ('$user','checkout-refund-$tag@test.local');
insert into public.moyasar_checkout_intents(
  payment_id,user_id,checkout_payload,checkout_key,amount,currency_code,status
) values ('$payment','$user','{}'::jsonb,'checkout-refund-$tag',10,'SAR','captured');
commit;
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$setup)|Out-Null
  @"
begin;
select payment_id from public.moyasar_checkout_intents where payment_id='$payment' for update;
select pg_sleep(4);
update public.moyasar_checkout_intents set status='finalized',updated_at=now() where payment_id='$payment';
commit;
"@ | Set-Content -LiteralPath $holderSql -Encoding utf8
  @"
begin;
set local role service_role;
set local "request.jwt.claims" = '{"role":"service_role","aud":"service_role"}';
set local "request.jwt.claim.role" = 'service_role';
select public.claim_moyasar_checkout_refund('$payment');
commit;
"@ | Set-Content -LiteralPath $claimSql -Encoding utf8
  $holder=Start-Psql $holderApp $holderSql
  $held=$false
  for($i=0;$i -lt 50;$i++){
    $n=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%';")).Trim()
    if($n -eq '1'){$held=$true;break}; if($holder.Process.HasExited){break}; Start-Sleep -Milliseconds 100
  }
  if(-not $held){throw 'Finalization-side holder did not reach its lock-holding wait.'}
  $claim=Start-Psql $claimApp $claimSql
  $observed=$false
  for($i=0;$i -lt 50;$i++){
    $n=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$claimApp' and wait_event_type='Lock';")).Trim()
    if($n -eq '1'){$observed=$true;break}; if($claim.Process.HasExited){break}; Start-Sleep -Milliseconds 100
  }
  if(-not $observed){throw 'Refund claimant did not wait on the locked checkout intent.'}
  if(-not $holder.Process.WaitForExit(12000)){throw 'The checkout finalization-side lock holder did not finish.'}
  if($holder.Process.ExitCode -ne 0){throw "Checkout lock holder failed: $($holder.Err.Result)"}
  if(-not $claim.Process.WaitForExit(12000)){throw 'Refund claimant did not finish after releasing the intent lock.'}
  if($claim.Process.ExitCode -ne 0){throw "Refund claimant failed: $($claim.Err.Result)"}
  $claimRows=@("$($claim.Out.Result)" -split "`r?`n" | Where-Object { $_.Trim() -ne '' })
  if($claimRows.Count -eq 0 -or $claimRows[-1].Trim() -ne 'f'){
    throw "Refund claim incorrectly acquired a finalized intent: $($claim.Out.Result)"
  }
  $state=(Invoke-Psql @('-At','-d','postgres','-c',"select status from public.moyasar_checkout_intents where payment_id='$payment';")).Trim()
  if($state -ne 'finalized'){throw "Expected finalization to win the row lock; found $state"}
  Write-Host 'ok   checkout finalization and refund claim serialize on the intent row; finalized payment is not refunded'
} finally {
  foreach($entry in $script:sessions){if($null -ne $entry -and -not $entry.Process.HasExited){try{$entry.Process.Kill($true);$entry.Process.WaitForExit()}catch{}}}
  if(Test-Path -LiteralPath $setup){
    $cleanup=Join-Path $WorkDir "checkout-refund-$tag-cleanup.sql"
    @"
delete from public.moyasar_checkout_intents where payment_id='$payment';
delete from identity.profiles where id='$user';
delete from auth.users where id='$user';
"@ | Set-Content -LiteralPath $cleanup -Encoding utf8
    try{
      Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$cleanup)|Out-Null
      $residue=(Invoke-Psql @('-At','-d','postgres','-c',"select (exists(select 1 from public.moyasar_checkout_intents where payment_id='$payment') or exists(select 1 from identity.profiles where id='$user') or exists(select 1 from auth.users where id='$user'))::int;")).Trim()
      if($residue -ne '0'){throw 'Synthetic checkout refund rows remained after cleanup.'}
    }catch{Write-Error "Synthetic checkout refund cleanup failed: $_"}
    Remove-Item -LiteralPath $cleanup -Force -ErrorAction SilentlyContinue
  }
  foreach($file in @($setup,$holderSql,$claimSql)){if(Test-Path -LiteralPath $file){Remove-Item -LiteralPath $file -Force}}
}
