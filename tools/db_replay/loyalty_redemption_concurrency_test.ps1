param([string]$PgBin, [string]$WorkDir, [int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'
$env:PGHOST='127.0.0.1';$env:PGPORT="$Port";$env:PGUSER='postgres';$env:PGPASSWORD=''
$tag=[guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$user=[guid]::NewGuid().ToString();$planA=[guid]::NewGuid().ToString();$planB=[guid]::NewGuid().ToString()
$rewardA=[guid]::NewGuid().ToString();$rewardB=[guid]::NewGuid().ToString()
$holderApp="loyalty-holder-$tag";$appA="loyalty-redemption-a-$tag";$appB="loyalty-redemption-b-$tag"
$setup=Join-Path $WorkDir "loyalty-$tag-setup.sql";$hold=Join-Path $WorkDir "loyalty-$tag-hold.sql"
$fileA=Join-Path $WorkDir "loyalty-$tag-a.sql";$fileB=Join-Path $WorkDir "loyalty-$tag-b.sql"
$holder=$null;$waiterA=$null;$waiterB=$null
function Invoke-Psql([string[]]$ArgList){$out=& $psql @ArgList 2>&1;if($LASTEXITCODE -ne 0){throw "psql failed ($LASTEXITCODE): $($out -join "`n")"};return $out}
function Start-PsqlFile([string]$App,[string]$File){
  $i=[System.Diagnostics.ProcessStartInfo]::new();$i.FileName=$psql
  foreach($a in @('-A','-t','-v','ON_ERROR_STOP=1','-d','postgres','-f',$File)){[void]$i.ArgumentList.Add($a)}
  $i.Environment['PGHOST']=$env:PGHOST;$i.Environment['PGPORT']=$env:PGPORT;$i.Environment['PGUSER']=$env:PGUSER;$i.Environment['PGPASSWORD']=$env:PGPASSWORD;$i.Environment['PGAPPNAME']=$App
  $i.UseShellExecute=$false;$i.CreateNoWindow=$true;$i.RedirectStandardOutput=$true;$i.RedirectStandardError=$true
  $p=[System.Diagnostics.Process]::new();$p.StartInfo=$i;if(-not $p.Start()){throw "Could not start psql for $App"}
  return [pscustomobject]@{Process=$p;Out=$p.StandardOutput.ReadToEndAsync();Err=$p.StandardError.ReadToEndAsync()}
}
try{
  @"
insert into auth.users(id,email) values ('$user','loyalty-lock-$tag@test.local');
insert into identity.profiles(id,full_name,email) values ('$user','Loyalty Lock Test','loyalty-lock-$tag@test.local') on conflict(id) do update set full_name=excluded.full_name,email=excluded.email;
insert into loyalty.loyalty_accounts(user_id,points_balance,lifetime_points) values ('$user',120,120);
insert into subscriptions.plans(id,code,name_ar,name_en,price,duration_days,cups_per_cycle,rollover_cap_cups) values ('$planA','LCKA_$tag','اختبار','Lock Plan A',1,30,0,0),('$planB','LCKB_$tag','اختبار','Lock Plan B',1,30,0,0);
insert into loyalty.loyalty_rewards(id,product_id,points_cost,stock_available,is_active,reward_type,bundle_id,plan_id) values ('$rewardA',null,60,null,true,'plan',null,'$planA'),('$rewardB',null,60,null,true,'plan',null,'$planB');
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$setup)|Out-Null
  @"
begin;
select user_id from loyalty.loyalty_accounts where user_id='$user' for update;
select pg_sleep(5);
commit;
"@ | Set-Content -LiteralPath $hold -Encoding utf8
  foreach($entry in @(@{File=$fileA;App=$appA;Reward=$rewardA},@{File=$fileB;App=$appB;Reward=$rewardB})){
    @"
set application_name='$($entry.App)';
set role authenticated;
select set_config('request.jwt.claim.sub','$user',false);
select public.redeem_loyalty_reward('$($entry.Reward)',null);
"@ | Set-Content -LiteralPath $entry.File -Encoding utf8
  }
  $holder=Start-PsqlFile $holderApp $hold;$ready=$false
  for($i=0;$i -lt 40;$i++){$n=(Invoke-Psql @('-A','-t','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%';")).Trim();if($n -eq '1'){$ready=$true;break};if($holder.Process.HasExited){break};Start-Sleep -Milliseconds 100}
  if(-not $ready){throw 'Loyalty lock holder did not reach its sleep.'}
  $waiterA=Start-PsqlFile $appA $fileA;$waiterB=Start-PsqlFile $appB $fileB;$blocked=$false
  for($i=0;$i -lt 35;$i++){$n=(Invoke-Psql @('-A','-t','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name in ('$appA','$appB') and wait_event_type='Lock';")).Trim();if($n -eq '2'){$blocked=$true;break};if($waiterA.Process.HasExited -or $waiterB.Process.HasExited){break};Start-Sleep -Milliseconds 100}
  if(-not $blocked){throw 'Both concurrent redemptions did not wait on the account balance row.'}
  if(-not $holder.Process.WaitForExit(10000)){throw 'Loyalty holder did not finish.'};if($holder.Process.ExitCode -ne 0){throw "Loyalty holder failed: $($holder.Err.Result)"}
  foreach($s in @($waiterA,$waiterB)){if(-not $s.Process.WaitForExit(15000)){throw 'A redemption did not finish after lock release.'};if($s.Process.ExitCode -ne 0){throw "Authenticated redemption failed: $($s.Err.Result)"}}
  $balances=@(($waiterA.Out.Result -split "`r?`n"|Where-Object{$_ -match '^\d+$'}|Select-Object -Last 1),($waiterB.Out.Result -split "`r?`n"|Where-Object{$_ -match '^\d+$'}|Select-Object -Last 1))|ForEach-Object{[int]$_}|Sort-Object
  if(($balances -join ',') -ne '0,60'){throw "Expected serialized post-spend balances 0 and 60; got $($balances -join ',')."}
  Write-Host 'ok   authenticated loyalty redemptions return serialized post-spend balances 0 and 60'
}finally{
  foreach($s in @($waiterB,$waiterA,$holder)){if($null -ne $s -and -not $s.Process.HasExited){try{$s.Process.Kill($true);$s.Process.WaitForExit()}catch{}}}
  if(Test-Path -LiteralPath $setup){$cleanup=Join-Path $WorkDir "loyalty-$tag-cleanup.sql";"delete from subscriptions.subscriptions where user_id='$user'; delete from loyalty.loyalty_rewards where id in ('$rewardA','$rewardB'); delete from subscriptions.plans where id in ('$planA','$planB'); delete from loyalty.loyalty_transactions where user_id='$user'; delete from loyalty.loyalty_accounts where user_id='$user'; delete from identity.profiles where id='$user'; delete from auth.users where id='$user';"|Set-Content -LiteralPath $cleanup -Encoding utf8;try{Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$cleanup)|Out-Null}catch{Write-Error "Synthetic loyalty fixture cleanup failed: $_"};Remove-Item -LiteralPath $cleanup -Force -ErrorAction SilentlyContinue}
  foreach($f in @($setup,$hold,$fileA,$fileB)){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}}
}
