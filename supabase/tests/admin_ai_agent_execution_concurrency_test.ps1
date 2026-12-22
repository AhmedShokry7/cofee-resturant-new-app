param([string]$HostName='127.0.0.1',[int]$Port=55464,[string]$Database='postgres')
$ErrorActionPreference='Stop'; $PSNativeCommandUseErrorActionPreference=$false
$root=(Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$psql=Join-Path $root '.tools\postgresql17\bin\psql.exe'
if(-not(Test-Path -LiteralPath $psql)){throw "psql not found: $psql"}
if($HostName -notin @('127.0.0.1','::1') -or $Database -ne 'postgres'){throw 'Only local postgres is allowed.'}
$tag=[guid]::NewGuid().ToString('N'); $uid=[guid]::NewGuid().ToString(); $staff=[guid]::NewGuid().ToString(); $session=[guid]::NewGuid().ToString()
$owner=[guid]::NewGuid().ToString(); $token=[guid]::NewGuid().ToString(); $otherOwner=[guid]::NewGuid().ToString(); $otherToken=[guid]::NewGuid().ToString()
$bannerC=[guid]::NewGuid().ToString(); $bannerX=[guid]::NewGuid().ToString()
$convC="race-confirm-$tag"; $convX="race-cancel-$tag"; $convA="race-agent-$tag"
$temp=[System.Collections.Generic.List[string]]::new(); $jobs=[System.Collections.Generic.List[object]]::new()
function New-Sql([string]$Sql){$p=Join-Path ([IO.Path]::GetTempPath()) "ai-race-$tag-$([guid]::NewGuid().ToString('N')).sql";[IO.File]::WriteAllText($p,$Sql,[Text.UTF8Encoding]::new($false));$temp.Add($p);$p}
function Invoke-Sql([string]$Sql){$p=New-Sql $Sql;$o=& $psql -X -q -A -t -v ON_ERROR_STOP=1 -h $HostName -p $Port -U postgres -d $Database -f $p 2>&1|Out-String;if($LASTEXITCODE -ne 0){throw "psql failed:`n$o"};$o}
function Start-SqlJob([string]$Sql){$p=New-Sql $Sql;$j=Start-Job -ArgumentList $psql,$HostName,$Port,$Database,$p -ScriptBlock {param($client,$pgHost,$pgPort,$db,$file)$PSNativeCommandUseErrorActionPreference=$false;$o=& $client -X -q -A -t -v ON_ERROR_STOP=1 -h $pgHost -p $pgPort -U postgres -d $db -f $file 2>&1|Out-String;[pscustomobject]@{Code=$LASTEXITCODE;Output=$o}};$jobs.Add($j);$j}
try {
  $guard=Invoke-Sql "select (current_database()='postgres' and inet_server_addr() in ('127.0.0.1'::inet,'::1'::inet) and not pg_is_in_recovery() and to_regprocedure('public.admin_ai_agent_task_lease_claim(uuid,uuid,text,boolean)') is not null and to_regprocedure('public.admin_ai_execution_task_cancel(uuid)') is not null and to_regprocedure('public.admin_assistant_execute_banner_state(uuid)') is not null);"
  if($guard.Trim() -ne 't'){throw 'Local database or Admin AI execution prerequisites did not match.'}
  $setup=@"
\set ON_ERROR_STOP on
insert into auth.users(id,email) values ('$uid','ai-race-$tag@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values ('$staff','$uid','active','AI Race Test','ai-race-$tag@test.local');
insert into identity.staff_roles(staff_id,role_id) select '$staff',id from identity.roles where code='manager';
insert into marketing.banners(id,title_ar,title_en,image_url,target_type,target_id,is_published) values ('$bannerC','تأكيد سباق','AI confirm $tag','https://example.invalid/x.png','none',null,false),('$bannerX','إلغاء سباق','AI cancel $tag','https://example.invalid/x.png','none',null,false);
set role authenticated;
select set_config('request.jwt.claims','{"sub":"$uid","role":"authenticated","aud":"authenticated","session_id":"$session"}',false);
select set_config('request.jwt.claim.role','authenticated',false);
select public.admin_ai_conversation_save('$convC','Confirm race','[{"role":"user","text":"Publish confirm banner"}]');
select public.admin_ai_conversation_save('$convX','Cancel race','[{"role":"user","text":"Publish cancel banner"}]');
select public.admin_ai_conversation_save('$convA','Lease race','[{"role":"user","text":"Read test metrics"}]');
select (public.admin_assistant_prepare_banner_state('$bannerC',true)->>'preview_id') as preview_id \gset c_
select (public.admin_ai_execution_task_begin('$convC','banner_state',:'c_preview_id'::uuid,null)->>'task_id') as task_id \gset c_
select (public.admin_assistant_prepare_banner_state('$bannerX',true)->>'preview_id') as preview_id \gset x_
select (public.admin_ai_execution_task_begin('$convX','banner_state',:'x_preview_id'::uuid,null)->>'task_id') as task_id \gset x_
set role service_role;
select set_config('request.jwt.claims','{"sub":"00000000-0000-0000-0000-000000000001","role":"service_role","aud":"service_role"}',false);
select set_config('request.jwt.claim.role','service_role',false);
select (public.admin_ai_agent_task_plan_checkpoint('$uid','$convA',encode(extensions.digest(convert_to('Read test metrics','UTF8'),'sha256'),'hex'),'[{"step_key":"step_1_1","tool_name":"get_order_metrics","risk":"read_only","depends_on":[]}]','$owner','$token')->>'task_id') as task_id \gset a_
reset role;
select 'AGENT|'||:'a_task_id';
\echo CONFIRM|:c_task_id|:c_preview_id
\echo CANCEL|:x_task_id|:x_preview_id
"@
  $o=Invoke-Sql $setup; $ma=[regex]::Match($o,'AGENT\|([0-9a-f-]+)');$mc=[regex]::Match($o,'CONFIRM\|([0-9a-f-]+)\|([0-9a-f-]+)');$mx=[regex]::Match($o,'CANCEL\|([0-9a-f-]+)\|([0-9a-f-]+)')
  if(-not $ma.Success -or -not $mc.Success -or -not $mx.Success){throw "Fixture IDs unavailable:`n$o"}
  $run=$ma.Groups[1].Value;$taskC=$mc.Groups[1].Value;$previewC=$mc.Groups[2].Value;$taskX=$mx.Groups[1].Value;$previewX=$mx.Groups[2].Value

  $a=Start-SqlJob @"
set role service_role;select set_config('request.jwt.claims','{"sub":"00000000-0000-0000-0000-000000000001","role":"service_role","aud":"service_role"}',false);
select set_config('request.jwt.claim.role','service_role',false);
begin;select public.admin_ai_agent_task_lease_claim('$run','$owner','$token',false);select pg_sleep(1);commit;
"@;Start-Sleep -Milliseconds 200
  $b=Start-SqlJob @"
set role service_role;select set_config('request.jwt.claims','{"sub":"00000000-0000-0000-0000-000000000001","role":"service_role","aud":"service_role"}',false);
select set_config('request.jwt.claim.role','service_role',false);
select public.admin_ai_agent_task_lease_claim('$run','$otherOwner','$otherToken',false);
"@
  $ra=Receive-Job $a -Wait;$rb=Receive-Job $b -Wait
  if($ra.Code -ne 0 -or $rb.Code -eq 0 -or $rb.Output -notmatch 'lease is active'){throw "Lease race failed:`n$($ra.Output)`n$($rb.Output)"}

  $a=Start-SqlJob @"
begin;select id from _ops.admin_assistant_banner_state_previews where id='$previewC' for update;
set role authenticated;select set_config('request.jwt.claims','{"sub":"$uid","role":"authenticated","aud":"authenticated","session_id":"$session"}',false);select set_config('request.jwt.claim.role','authenticated',false);select pg_sleep(1);
select public.admin_assistant_execute_banner_state('$previewC');commit;
"@;Start-Sleep -Milliseconds 200
  $b=Start-SqlJob @"
set role authenticated;select set_config('request.jwt.claims','{"sub":"$uid","role":"authenticated","aud":"authenticated","session_id":"$session"}',false);select set_config('request.jwt.claim.role','authenticated',false);
select public.admin_ai_execution_task_cancel('$taskC');
"@
  $ra=Receive-Job $a -Wait;$rb=Receive-Job $b -Wait
  if($ra.Code -ne 0 -or $rb.Code -eq 0 -or $rb.Output -notmatch 'recover receipt before cancellation'){throw "Confirmation-wins race failed:`n$($ra.Output)`n$($rb.Output)"}
  [void](Invoke-Sql @"
set role authenticated;select set_config('request.jwt.claims','{"sub":"$uid","role":"authenticated","aud":"authenticated","session_id":"$session"}',false);select set_config('request.jwt.claim.role','authenticated',false);
select public.admin_ai_execution_receipt_capture('$convC','banner_state','$previewC');
"@)

  $a=Start-SqlJob @"
begin;select id from _ops.admin_assistant_banner_state_previews where id='$previewX' for update;
set role authenticated;select set_config('request.jwt.claims','{"sub":"$uid","role":"authenticated","aud":"authenticated","session_id":"$session"}',false);select set_config('request.jwt.claim.role','authenticated',false);select pg_sleep(1);
select public.admin_ai_execution_task_cancel('$taskX');commit;
"@;Start-Sleep -Milliseconds 200
  $b=Start-SqlJob @"
set role authenticated;select set_config('request.jwt.claims','{"sub":"$uid","role":"authenticated","aud":"authenticated","session_id":"$session"}',false);select set_config('request.jwt.claim.role','authenticated',false);
select public.admin_assistant_execute_banner_state('$previewX');
"@
  $ra=Receive-Job $a -Wait;$rb=Receive-Job $b -Wait
  if($ra.Code -ne 0 -or $rb.Code -eq 0){throw "Cancellation-wins race failed:`n$($ra.Output)`n$($rb.Output)"}
  $verify=Invoke-Sql "select ((select is_published from marketing.banners where id='$bannerC') and (select state='completed' from public.admin_ai_tasks where id='$taskC') and not (select is_published from marketing.banners where id='$bannerX') and (select state='cancelled' from public.admin_ai_tasks where id='$taskX') and (select lease_owner_id='$owner' from public.admin_ai_agent_task_runs where id='$run'));"
  if($verify.Trim() -ne 't'){throw "Race outcome verification failed: $verify"}
  Write-Output 'PASS: local PostgreSQL sessions fenced lease claims and both confirmation/cancellation race orders.'
}
finally {
  foreach($job in $jobs){if($job.State -in @('Running','NotStarted')){Stop-Job $job -ErrorAction SilentlyContinue};Remove-Job $job -Force -ErrorAction SilentlyContinue}
  $cleanup=@"
delete from public.admin_ai_execution_receipts where staff_user_id='$uid';
delete from public.admin_ai_tasks where staff_user_id='$uid';
delete from public.admin_ai_agent_task_steps s using public.admin_ai_agent_task_runs r where s.task_run_id=r.id and r.staff_user_id='$uid';
delete from public.admin_ai_agent_task_runs where staff_user_id='$uid';
delete from _ops.admin_assistant_banner_state_previews where actor_user_id='$uid';
delete from public.admin_ai_conversations where staff_user_id='$uid';
delete from identity.staff_roles where staff_id='$staff';
delete from hr.employment_change_history where staff_id='$staff' or actor_id='$staff';
delete from hr.employment_records where staff_id='$staff';
delete from identity.staff_members where id='$staff';
delete from marketing.banners where id in ('$bannerC','$bannerX');
delete from auth.users where id='$uid';
"@
  try{[void](Invoke-Sql $cleanup)}catch{Write-Warning "Fixture cleanup needs attention: $($_.Exception.Message)"}
  foreach($p in $temp){if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p -Force}}
}
