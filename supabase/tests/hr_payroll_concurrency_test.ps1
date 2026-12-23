param(
  [int]$Port = 55464,
  [string]$ExpectedDataDirectoryPrefix = (Join-Path (Get-Location) '.tmp\hr-payroll-isolated-')
)
# Run from the repository root against an isolated PostgreSQL 17 clone. The
# target guard refuses data directories outside the explicit isolated prefix;
# every random synthetic fixture is cleaned in a finally block. Live psql
# sessions cover effective-date overlap, attendance overlap, self-service
# duplicate claims, same-period payroll generation, and cross-period advances.
$ErrorActionPreference = 'Stop'
$psql = Join-Path (Get-Location) '.tools\postgresql17\bin\psql.exe'
function Invoke-Sql([string]$sql) {
  $out = & $psql -X -q -t -A -w -v ON_ERROR_STOP=1 -h 127.0.0.1 -p $Port -U postgres -d postgres -c $sql 2>&1
  if ($LASTEXITCODE -ne 0) { throw ($out -join [Environment]::NewLine) }
  return (($out -join [Environment]::NewLine).Trim())
}
function ConvertTo-WindowsArgument([string]$value) {
  $builder = [System.Text.StringBuilder]::new()
  [void]$builder.Append('"')
  $backslashes = 0
  foreach ($character in $value.ToCharArray()) {
    if ($character -eq '\') {
      $backslashes++
      continue
    }
    if ($character -eq '"') {
      [void]$builder.Append(('\' * (($backslashes * 2) + 1)))
      [void]$builder.Append('"')
    } else {
      if ($backslashes -gt 0) { [void]$builder.Append(('\' * $backslashes)) }
      [void]$builder.Append($character)
    }
    $backslashes = 0
  }
  if ($backslashes -gt 0) { [void]$builder.Append(('\' * ($backslashes * 2))) }
  [void]$builder.Append('"')
  return $builder.ToString()
}
function Start-SqlSession([string]$sql) {
  $info = [System.Diagnostics.ProcessStartInfo]::new($psql)
  $info.UseShellExecute = $false
  $info.RedirectStandardOutput = $true
  $info.RedirectStandardError = $true
  $arguments = @('-X','-q','-t','-A','-w','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p',"$Port",'-U','postgres','-d','postgres','-c',$sql)
  $info.Arguments = (($arguments | ForEach-Object { ConvertTo-WindowsArgument $_ }) -join ' ')
  return [System.Diagnostics.Process]::Start($info)
}
function Run-Parallel([int]$yearA,[int]$monthA,[int]$yearB,[int]$monthB,[string]$claims) {
  $sqlA = "begin; select set_config('request.jwt.claims', '$claims', true); select (public.admin_hr_generate_payroll($yearA,$monthA,'concurrency A')->>'run_id'); select pg_sleep(5); commit;"
  $sqlB = "begin; select set_config('request.jwt.claims', '$claims', true); select (public.admin_hr_generate_payroll($yearB,$monthB,'concurrency B')->>'run_id'); commit;"
  $a = Start-SqlSession $sqlA
  try {
    Start-Sleep -Seconds 1
    $b = Start-SqlSession $sqlB
    try {
      $outA = $a.StandardOutput.ReadToEnd(); $errA = $a.StandardError.ReadToEnd(); $a.WaitForExit()
      $outB = $b.StandardOutput.ReadToEnd(); $errB = $b.StandardError.ReadToEnd(); $b.WaitForExit()
      if ($a.ExitCode -ne 0) { throw "A failed: $errA $outA" }
      if ($b.ExitCode -ne 0) { throw "B failed: $errB $outB" }
      $pattern = '(?m)^\s*([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\s*$'
      $mA = [regex]::Matches($outA,$pattern); $mB = [regex]::Matches($outB,$pattern)
      if ($mA.Count -eq 0 -or $mB.Count -eq 0) { throw "Missing run ids: $outA | $outB" }
      return @($mA[$mA.Count-1].Groups[1].Value.ToLowerInvariant(),$mB[$mB.Count-1].Groups[1].Value.ToLowerInvariant())
    } finally { if (-not $b.HasExited) { $b.Kill() }; $b.Dispose() }
  } finally { if (-not $a.HasExited) { $a.Kill() }; $a.Dispose() }
}
function Run-CompensationPair([string]$staffId,[string]$claims) {
  $sqlA = "begin; select set_config('request.jwt.claims', '$claims', true); select (public.admin_hr_set_compensation('$staffId',6100,0,0,0,date_trunc('month',current_date)::date,'concurrency A')->>'id'); select pg_sleep(5); commit;"
  $sqlB = "begin; select set_config('request.jwt.claims', '$claims', true); do `$block`$ declare v jsonb; begin v:=public.admin_hr_set_compensation('$staffId',6200,0,0,0,date_trunc('month',current_date)::date,'concurrency B'); perform set_config('test.compensation_concurrency','unexpected-success',true); exception when unique_violation then perform set_config('test.compensation_concurrency','duplicate-rejected',true); end `$block`$; select current_setting('test.compensation_concurrency'); commit;"
  $a = Start-SqlSession $sqlA
  try {
    Start-Sleep -Seconds 1
    $b = Start-SqlSession $sqlB
    try {
      $outA = $a.StandardOutput.ReadToEnd(); $errA = $a.StandardError.ReadToEnd(); $a.WaitForExit()
      $outB = $b.StandardOutput.ReadToEnd(); $errB = $b.StandardError.ReadToEnd(); $b.WaitForExit()
      if ($a.ExitCode -ne 0) { throw "Compensation session A failed: $errA $outA" }
      if ($b.ExitCode -ne 0) { throw "Compensation session B failed: $errB $outB" }
      if ($outB -notmatch '(?m)^duplicate-rejected\s*$') {
        throw "Concurrent compensation was not rejected as a same-date conflict: $outB"
      }
      return $true
    } finally { if (-not $b.HasExited) { $b.Kill() }; $b.Dispose() }
  } finally { if (-not $a.HasExited) { $a.Kill() }; $a.Dispose() }
}

function Run-AttendanceOverlapPair([string]$staffId,[string]$claims) {
  $start = "(date_trunc('day',current_timestamp)-interval '2 days'+interval '9 hours')"
  $end = "(date_trunc('day',current_timestamp)-interval '2 days'+interval '17 hours')"
  $request = "public.admin_hr_request_attendance_correction('$staffId',null,$start,$end,'isolated overlapping request')"
  $sqlA = "begin; select set_config('request.jwt.claims', '$claims', true); select ($request->>'id'); select pg_sleep(5); commit;"
  $sqlB = "begin; select set_config('request.jwt.claims', '$claims', true); select ($request->>'id'); commit;"
  $a = Start-SqlSession $sqlA
  try {
    Start-Sleep -Seconds 1
    $b = Start-SqlSession $sqlB
    try {
      $outA = $a.StandardOutput.ReadToEnd(); $errA = $a.StandardError.ReadToEnd(); $a.WaitForExit()
      $outB = $b.StandardOutput.ReadToEnd(); $errB = $b.StandardError.ReadToEnd(); $b.WaitForExit()
      if ($a.ExitCode -ne 0) { throw "Attendance session A failed: $errA $outA" }
      if ($b.ExitCode -eq 0 -or (($errB + $outB) -notmatch 'an overlapping attendance request is already pending')) {
        throw "Overlapping attendance request B was not rejected by the serialized trigger: $errB $outB"
      }
      return $true
    } finally { if (-not $b.HasExited) { $b.Kill() }; $b.Dispose() }
  } finally { if (-not $a.HasExited) { $a.Kill() }; $a.Dispose() }
}

function Run-SelfMissingAttendancePair([string]$branchId,[string]$claims) {
  $start = "(date_trunc('day',current_timestamp)-interval '4 days'+interval '9 hours')"
  $end = "(date_trunc('day',current_timestamp)-interval '4 days'+interval '17 hours')"
  $request = "public.hr_request_missing_attendance('$branchId',$start,$end,'isolated concurrent missing-attendance request')"
  $sqlA = "begin; select set_config('request.jwt.claims', '$claims', true); select ($request->>'id'); select pg_sleep(5); commit;"
  $sqlB = "begin; select set_config('request.jwt.claims', '$claims', true); select ($request->>'id'); commit;"
  $a = Start-SqlSession $sqlA
  try {
    Start-Sleep -Seconds 1
    $b = Start-SqlSession $sqlB
    try {
      $outA = $a.StandardOutput.ReadToEnd(); $errA = $a.StandardError.ReadToEnd(); $a.WaitForExit()
      $outB = $b.StandardOutput.ReadToEnd(); $errB = $b.StandardError.ReadToEnd(); $b.WaitForExit()
      if ($a.ExitCode -ne 0) { throw "Self-service attendance session A failed: $errA $outA" }
      if ($b.ExitCode -eq 0 -or (($errB + $outB) -notmatch 'an overlapping attendance request is already pending')) {
        throw "Concurrent self-service missing-attendance request was not rejected: $errB $outB"
      }
      return $true
    } finally { if (-not $b.HasExited) { $b.Kill() }; $b.Dispose() }
  } finally { if (-not $a.HasExited) { $a.Kill() }; $a.Dispose() }
}

$ownerUser = [guid]::NewGuid().ToString(); $ownerStaff = [guid]::NewGuid().ToString()
$empUser = [guid]::NewGuid().ToString(); $empStaff = [guid]::NewGuid().ToString(); $advance = [guid]::NewGuid().ToString(); $branch = [guid]::NewGuid().ToString()
$branchCode = 'HR-CC-' + [guid]::NewGuid().ToString('N').Substring(0,10).ToUpperInvariant()
$setup = $false
try {
  $target = Invoke-Sql "select current_setting('data_directory') || '|' || current_setting('server_version')"
  $targetParts = $target.Split('|',2)
  $expectedPrefix = [System.IO.Path]::GetFullPath($ExpectedDataDirectoryPrefix).TrimEnd('\','/')
  $actualDataDirectory = if ($targetParts.Count -gt 0) { $targetParts[0].Replace('/','\') } else { '' }
  if ($targetParts.Count -ne 2 -or
      -not $actualDataDirectory.StartsWith($expectedPrefix,[System.StringComparison]::OrdinalIgnoreCase) -or
      $targetParts[1] -notmatch '^17\.') { throw "Refusing target $target; expected isolated data directory under $expectedPrefix" }
  $periodText = Invoke-Sql "select to_char(date_trunc('month',current_date)-interval '1 month','YYYY|MM') || ',' || to_char(current_date,'YYYY|MM')"
  $prev,$cur = $periodText.Split(','); $py,$pm = $prev.Split('|'); $cy,$cm = $cur.Split('|')
  $py=[int]$py; $pm=[int]$pm; $cy=[int]$cy; $cm=[int]$cm
  $existing = Invoke-Sql "select count(*) from hr.payroll_runs where (period_year=$py and period_month=$pm) or (period_year=$cy and period_month=$cm)"
  if ([int]$existing -ne 0) { throw 'A test payroll period already exists; no rows were changed.' }
  $setupSql = @"
begin;
insert into auth.users(id,email) values ('$ownerUser','hr-test-owner-$ownerUser@test.local'),('$empUser','hr-test-employee-$empUser@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values ('$ownerStaff','$ownerUser','active','HR Test Owner','hr-test-owner-$ownerUser@test.local'),('$empStaff','$empUser','active','HR Test Employee','hr-test-employee-$empUser@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id) select '$ownerStaff',id,null from identity.roles where code='owner';
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings)
values ('$branch','00000000-0000-4000-8000-000000000001','$branchCode','Payroll Test Branch','Payroll Test Branch','isolated',true,'{}');
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '$empStaff',id,'$branch' from identity.roles where code='cashier';
update hr.employment_records set hired_on=null,terminated_on=date_trunc('month',current_date)::date-1,employment_status='terminated' where staff_id='$ownerStaff';
update hr.employment_records set hired_on=(date_trunc('month',current_date)-interval '1 month')::date,terminated_on=null,employment_status='active' where staff_id='$empStaff';
insert into hr.compensations(staff_id,basic_salary,effective_from) values ('$empStaff',6000,(date_trunc('month',current_date)-interval '1 month')::date);
insert into hr.salary_advances(id,staff_id,amount,installment_amount,reason,status,requested_by,reviewed_by,reviewed_at,disbursed_by,disbursed_at)
values ('$advance','$empStaff',1000,1000,'isolated two-session concurrency test','disbursed','$ownerStaff','$ownerStaff',now(),'$ownerStaff',now());
commit;
"@
  Invoke-Sql $setupSql | Out-Null; $setup = $true
  $claims = '{"sub":"' + $ownerUser + '","role":"authenticated","aud":"authenticated"}'
  $employeeClaims = '{"sub":"' + $empUser + '","role":"authenticated","aud":"authenticated"}'
  [void](Run-CompensationPair $empStaff $claims)
  $compensationResult = Invoke-Sql "select concat((select count(*) from hr.compensations where staff_id='$empStaff' and effective_from=date_trunc('month',current_date)::date),'|',(select count(*) from hr.compensations a join hr.compensations b on a.staff_id=b.staff_id and a.id<b.id where a.staff_id='$empStaff' and daterange(a.effective_from,coalesce(a.effective_to,'infinity'::date),'[]') && daterange(b.effective_from,coalesce(b.effective_to,'infinity'::date),'[]')),'|',(select (effective_to=date_trunc('month',current_date)::date-1)::text from hr.compensations where staff_id='$empStaff' and effective_from=(date_trunc('month',current_date)-interval '1 month')::date))"
  if ($compensationResult -ne '1|0|true') { throw "Concurrent compensation result was $compensationResult" }
  Write-Output 'PASS compensation effective-date concurrency: one same-date version, no overlap, prior version closed'
  [void](Run-AttendanceOverlapPair $empStaff $claims)
  $attendanceResult = Invoke-Sql "select count(*) from hr.attendance_corrections where staff_id='$empStaff' and status='pending' and proposed_clock_in::date=current_date-2"
  if ([int]$attendanceResult -ne 1) { throw "Concurrent attendance requests produced $attendanceResult pending rows" }
  Write-Output "PASS attendance overlap concurrency: exact_pending_count=$attendanceResult; second request rejected"
  [void](Run-SelfMissingAttendancePair $branch $employeeClaims)
  $missingAttendanceResult = Invoke-Sql "select count(*) from hr.attendance_corrections where staff_id='$empStaff' and status='pending' and session_id is null and proposed_clock_in::date=current_date-4"
  if ([int]$missingAttendanceResult -ne 1) { throw "Concurrent missing-attendance requests produced $missingAttendanceResult pending rows" }
  Write-Output "PASS self-service missing-attendance concurrency: exact_pending_count=$missingAttendanceResult; concurrent duplicate rejected"
  $same = Run-Parallel $cy $cm $cy $cm $claims
  if ($same[0] -ne $same[1]) { throw "Same-period runs differ: $($same -join ',')" }
  $sameResult = Invoke-Sql "select concat((select count(*) from hr.payroll_runs where period_year=$cy and period_month=$cm),'|',(select count(*) from hr.payroll_statements s join hr.payroll_runs r on r.id=s.run_id where r.period_year=$cy and r.period_month=$cm),'|',(select max(calc_seq) from hr.payroll_runs where period_year=$cy and period_month=$cm),'|',(select count(*) from hr.payroll_line_items l join hr.payroll_runs r on r.id=l.payroll_run_id where r.period_year=$cy and r.period_month=$cm and l.source_type='salary_advance' and l.source_id='$advance'))"
  if ($sameResult -ne '1|1|2|1') { throw "Same-period result was $sameResult" }
  Invoke-Sql "delete from hr.payroll_runs where period_year=$cy and period_month=$cm and calculated_by='$ownerStaff'" | Out-Null

  $cross = Run-Parallel $cy $cm $py $pm $claims
  $claimsCount = Invoke-Sql "select count(*) from hr.payroll_line_items l join hr.payroll_runs r on r.id=l.payroll_run_id where ((r.period_year=$cy and r.period_month=$cm) or (r.period_year=$py and r.period_month=$pm)) and l.source_type='salary_advance' and l.source_id='$advance'"
  if ([int]$claimsCount -ne 1) { throw "Concurrent periods produced $claimsCount advance claims, run ids $($cross -join ',')" }
  Write-Output "PASS same-period concurrency: shared_run=$($same[0]); run/statement/calc_seq/advance_line=$sameResult"
  Write-Output "PASS cross-period advance concurrency: exact_claim_count=$claimsCount; runs=$($cross -join ',')"
} finally {
  if ($setup) {
    $cleanup = @"
begin;
delete from hr.payroll_runs where calculated_by='$ownerStaff';
delete from hr.attendance_corrections where staff_id='$empStaff';
delete from hr.salary_advances where id='$advance';
delete from hr.compensations where staff_id='$empStaff';
delete from hr.employment_records where staff_id in ('$ownerStaff','$empStaff');
delete from identity.staff_roles where staff_id in ('$ownerStaff','$empStaff');
delete from identity.staff_members where id in ('$ownerStaff','$empStaff');
delete from core.branches where id='$branch';
delete from identity.audit_log where actor_user_id in ('$ownerUser','$empUser');
delete from auth.users where id in ('$ownerUser','$empUser');
commit;
"@
    Invoke-Sql $cleanup | Out-Null
    $residue = Invoke-Sql "select ((select count(*) from auth.users where id in ('$ownerUser','$empUser'))+(select count(*) from identity.staff_members where id in ('$ownerStaff','$empStaff'))+(select count(*) from core.branches where id='$branch')+(select count(*) from hr.attendance_corrections where staff_id='$empStaff')+(select count(*) from hr.salary_advances where id='$advance')+(select count(*) from hr.compensations where staff_id='$empStaff')+(select count(*) from identity.audit_log where actor_user_id in ('$ownerUser','$empUser')))"
    if ([int]$residue -ne 0) { throw "Synthetic HR concurrency fixture cleanup left $residue rows" }
    Write-Output 'PASS synthetic HR concurrency fixture cleanup: exact residue count=0'
  }
}
