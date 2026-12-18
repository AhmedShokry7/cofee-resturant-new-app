param([string]$PgBin, [string]$WorkDir, [int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'
$env:PGHOST='127.0.0.1'; $env:PGPORT="$Port"; $env:PGUSER='postgres'; $env:PGPASSWORD=''
$tag=[guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$user=[guid]::NewGuid().ToString(); $branch=[guid]::NewGuid().ToString()
$cart=[guid]::NewGuid().ToString(); $coupon=[guid]::NewGuid().ToString(); $code="LOCKTEST$tag"
$holderApp="coupon-holder-$tag"; $waiterApp="coupon-waiter-$tag"
$setup=Join-Path $WorkDir "coupon-$tag-setup.sql"; $holdSql=Join-Path $WorkDir "coupon-$tag-holder.sql"
$waitSql=Join-Path $WorkDir "coupon-$tag-waiter.sql"; $holder=$null; $waiter=$null
function Invoke-Psql([string[]]$ArgsList) {
  $out=& $psql @ArgsList 2>&1
  if($LASTEXITCODE -ne 0){throw "psql failed ($LASTEXITCODE): $($out -join "`n")"}
  return $out
}
function Start-Psql([string]$App,[string]$File) {
  $info=[System.Diagnostics.ProcessStartInfo]::new(); $info.FileName=$psql
  foreach($a in @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$File)){[void]$info.ArgumentList.Add($a)}
  $info.Environment['PGHOST']=$env:PGHOST; $info.Environment['PGPORT']=$env:PGPORT
  $info.Environment['PGUSER']=$env:PGUSER; $info.Environment['PGPASSWORD']=$env:PGPASSWORD
  $info.Environment['PGAPPNAME']=$App; $info.UseShellExecute=$false; $info.CreateNoWindow=$true
  $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true
  $p=[System.Diagnostics.Process]::new(); $p.StartInfo=$info
  if(-not $p.Start()){throw "Could not start psql for $App"}
  return [pscustomobject]@{Process=$p;Out=$p.StandardOutput.ReadToEndAsync();Err=$p.StandardError.ReadToEndAsync()}
}
try {
  @"
insert into auth.users(id,email) values ('$user','coupon-lock-$tag@test.local');
insert into identity.profiles(id,full_name,email) values ('$user','Coupon Lock Test','coupon-lock-$tag@test.local')
on conflict (id) do update set full_name=excluded.full_name,email=excluded.email;
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active) values ('$branch','00000000-0000-4000-8000-000000000001','LOCK_$tag','اختبار','Lock Test','TEST ONLY',false);
insert into marketing.coupons(id,code,title_ar,title_en,discount_type,discount_value,per_user_limit) values ('$coupon','$code','اختبار','Lock Test','fixed_amount',1,1);
insert into orders.carts(id,user_id,branch_id) values ('$cart','$user','$branch');
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$setup)|Out-Null
  @"
begin;
select id from marketing.coupons where id='$coupon' for update;
select pg_sleep(5);
commit;
"@ | Set-Content -LiteralPath $holdSql -Encoding utf8
  @"
set application_name='$waiterApp';
select set_config('request.jwt.claim.sub','$user',false);
select * from orders.place_order_impl('$cart','coupon-lock-$tag','pickup',null,'$code',null,null);
"@ | Set-Content -LiteralPath $waitSql -Encoding utf8
  $holder=Start-Psql $holderApp $holdSql; $ready=$false
  for($i=0;$i -lt 40;$i++){
    $n=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%';")).Trim()
    if($n -eq '1'){$ready=$true;break}; if($holder.Process.HasExited){break}; Start-Sleep -Milliseconds 100
  }
  if(-not $ready){throw 'Coupon holder did not reach its lock-holding sleep.'}
  $waiter=Start-Psql $waiterApp $waitSql; $observed=$false
  for($i=0;$i -lt 35;$i++){
    $n=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$waiterApp' and wait_event_type='Lock';")).Trim()
    if($n -eq '1'){$observed=$true;break}; if($waiter.Process.HasExited){break}; Start-Sleep -Milliseconds 100
  }
  if(-not $observed){throw 'Checkout did not observably wait on the coupon row lock.'}
  if(-not $holder.Process.WaitForExit(10000)){throw 'Coupon holder did not finish.'}
  if($holder.Process.ExitCode -ne 0){throw "Coupon holder failed: $($holder.Err.Result)"}
  if(-not $waiter.Process.WaitForExit(10000)){throw 'Checkout did not finish after lock release.'}
  $text="$($waiter.Out.Result)`n$($waiter.Err.Result)"
  if($waiter.Process.ExitCode -eq 0 -or $text -notmatch 'cart is empty'){throw "Expected checkout validation error missing (exit $($waiter.Process.ExitCode)): $text"}
  Write-Host 'ok   checkout waits on coupon-row lock then reaches checkout validation'
} finally {
  foreach($s in @($waiter,$holder)){if($null -ne $s -and -not $s.Process.HasExited){try{$s.Process.Kill($true);$s.Process.WaitForExit()}catch{}}}
  if(Test-Path -LiteralPath $setup){
    $cleanup=Join-Path $WorkDir "coupon-$tag-cleanup.sql"
    "delete from orders.carts where id='$cart'; delete from marketing.coupons where id='$coupon'; delete from core.branches where id='$branch'; delete from identity.profiles where id='$user'; delete from auth.users where id='$user';" | Set-Content -LiteralPath $cleanup -Encoding utf8
    try{Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$cleanup)|Out-Null}catch{Write-Error "Synthetic cleanup failed: $_"}
    Remove-Item -LiteralPath $cleanup -Force -ErrorAction SilentlyContinue
  }
  foreach($f in @($setup,$holdSql,$waitSql)){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}}
}
