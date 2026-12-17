param([string]$PgBin,[string]$WorkDir,[int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'; $env:PGHOST='127.0.0.1'; $env:PGPORT="$Port"; $env:PGUSER='postgres'; $env:PGPASSWORD=''
$tag=[guid]::NewGuid().ToString('N').Substring(0,12); $acct=('b'*52)+$tag; $phones=@(); $scripts=@(); $procs=@()
try {
 for($i=0;$i -lt 12;$i++) {
  $phone=('a'*48)+$tag+$i.ToString('x4'); $phones+=$phone
  $id="smsrace${tag}_$i"; $path=Join-Path $WorkDir "$id.sql"; $scripts+=$path
  @"
select set_config('request.jwt.claim.role','service_role',false);
select public.reserve_auth_sms_delivery('$id','$phone','$acct',NULL);
"@ | Set-Content -LiteralPath $path -Encoding utf8
  $info=[Diagnostics.ProcessStartInfo]::new(); $info.FileName=$psql
  foreach($arg in @('-At','-q','-v','ON_ERROR_STOP=1','-d','postgres','-f',$path)){[void]$info.ArgumentList.Add($arg)}
  foreach($key in @('PGHOST','PGPORT','PGUSER','PGPASSWORD')){$info.Environment[$key]=[Environment]::GetEnvironmentVariable($key)}
  $info.UseShellExecute=$false; $info.CreateNoWindow=$true; $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true
  $proc=[Diagnostics.Process]::new(); $proc.StartInfo=$info; [void]$proc.Start(); $procs+=$proc
 }
 $values=@(); foreach($proc in $procs){$out=$proc.StandardOutput.ReadToEnd();$err=$proc.StandardError.ReadToEnd();$proc.WaitForExit();if($proc.ExitCode -ne 0){throw "concurrent reservation failed: $err"};$values+=($out -split "`r?`n" | Where-Object {$_ -in @('reserved','limited')})}
 $accepted=($values | Where-Object {$_ -eq 'reserved'}).Count; $limited=($values | Where-Object {$_ -eq 'limited'}).Count
 if($accepted -ne 8 -or $limited -ne 4){throw "expected eight reservations and four account limits, got $accepted and $limited"}
 Write-Output 'ok   twelve concurrent SMS requests serialize to eight account reservations and four rate limits'
} finally {
 foreach($id in 0..11){$name="smsrace${tag}_$id"; & $psql -At -q -d postgres -c "delete from identity.auth_sms_delivery_attempts where webhook_id='$name'; delete from identity.auth_sms_hook_delivery_claims where webhook_id='$name'" 2>&1 | Out-Null}
 $allPhones=($phones | ForEach-Object {"'$_'"}) -join ','
 & $psql -At -q -d postgres -c "delete from identity.auth_sms_request_limits where subject_hash in ($allPhones,'$acct') or subject_kind='global'; delete from identity.auth_sms_phone_cooldowns where phone_hash in ($allPhones)" 2>&1 | Out-Null
 foreach($path in $scripts){if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path -Force}}
}
