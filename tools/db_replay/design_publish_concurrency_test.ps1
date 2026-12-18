param([string]$PgBin, [string]$WorkDir, [int]$Port)
$ErrorActionPreference='Stop'
$psql=Join-Path $PgBin 'psql.exe'
$env:PGHOST='127.0.0.1'; $env:PGPORT="$Port"; $env:PGUSER='postgres'; $env:PGPASSWORD=''
$tag=[guid]::NewGuid().ToString('N').Substring(0,12).ToLowerInvariant()
$owner=[guid]::NewGuid().ToString(); $publisher=[guid]::NewGuid().ToString()
$ownerStaff=[guid]::NewGuid().ToString(); $publisherStaff=[guid]::NewGuid().ToString()
$holdBytes=[guid]::NewGuid().ToByteArray()
$holdHi=[BitConverter]::ToInt32($holdBytes,0); $holdLo=[BitConverter]::ToInt32($holdBytes,4)
$ctlApp="design-lock-control-$tag"; $pubApp="design-publisher-$tag"; $revApp="design-revoker-$tag"
$setup=Join-Path $WorkDir "design-$tag-setup.sql"; $controlSql=Join-Path $WorkDir "design-$tag-control.sql"
$publishSql=Join-Path $WorkDir "design-$tag-publish.sql"; $revokeSql=Join-Path $WorkDir "design-$tag-revoke.sql"
$procs=@()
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
  $entry=[pscustomobject]@{Process=$p;Out=$p.StandardOutput.ReadToEndAsync();Err=$p.StandardError.ReadToEndAsync()}
  $script:procs += $entry
  return $entry
}
function Wait-ForLock([string]$App,[string]$Predicate,[int]$Attempts=80) {
  for($i=0;$i -lt $Attempts;$i++){
    $n=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$App' and wait_event_type='Lock' and $Predicate;")).Trim()
    if($n -eq '1'){return}
    $p=$script:procs | Where-Object { $_.Process.StartInfo.Environment['PGAPPNAME'] -eq $App } | Select-Object -Last 1
    if($null -ne $p -and $p.Process.HasExited){throw "$App exited before reaching the expected lock wait: $($p.Err.Result)"}
    Start-Sleep -Milliseconds 100
  }
  throw "$App did not reach the expected lock wait."
}
try {
  $existing=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from core.app_settings where key in ('app_design_published','app_design_modern_approval');")).Trim()
  if($existing -ne '0'){throw 'Disposable replay database has pre-existing protected theme settings; refusing to overwrite them.'}
  @"
begin;
insert into auth.users(id,email) values
 ('$owner','theme-owner-$tag@test.local'),('$publisher','theme-publisher-$tag@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
 ('$ownerStaff','$owner','active','Synthetic Theme Owner','theme-owner-$tag@test.local'),
 ('$publisherStaff','$publisher','active','Synthetic Theme Publisher','theme-publisher-$tag@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '$ownerStaff',id,null from identity.roles where code='owner';
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '$publisherStaff',id,null from identity.roles where code='manager';
insert into core.app_settings(key,value,value_type,is_public,description,updated_at,updated_by) values
 ('app_design_published','{"schema_version":3,"theme":{"preset":"classic"},"pages":[]}'::jsonb,'json',true,'Synthetic baseline',now(),null),
 ('app_design_modern_approval',jsonb_build_object('approved',true,'approved_by','$owner','approved_at',now(),'approval_note','synthetic race fixture'),'json',false,'Synthetic approval',now(),'$owner');
create function core.replay_pause_modern_publish() returns trigger language plpgsql as `$func`$begin
  if new.document #>> '{theme,preset}' = 'modern' and new.note = 'synthetic concurrency test' then
    perform pg_catalog.pg_advisory_xact_lock($holdHi,$holdLo);
  end if;
  return new;
end`$func`$;
create trigger zzz_replay_pause_modern_publish before insert on core.app_design_versions
for each row execute function core.replay_pause_modern_publish();
commit;
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$setup)|Out-Null
  "select pg_catalog.pg_advisory_lock($holdHi,$holdLo); select pg_sleep(4); select pg_catalog.pg_advisory_unlock($holdHi,$holdLo);" | Set-Content -LiteralPath $controlSql -Encoding utf8
  $document='{"schema_version":3,"theme":{"preset":"modern","spacing_scale":"spacious","motion_preset":"expressive","component_variants":{"product_card":"editorial","home_header":"editorial","bottom_navigation":"floating"}},"pages":[{"page":"home","root":{"id":"page-home","type":"page","visible":true,"properties":{},"children":[]}}]}'
  @"
begin;
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"$publisher","role":"authenticated","aud":"authenticated"}',true);
select public.admin_publish_app_design('$document'::jsonb,'Synthetic lock regression','synthetic concurrency test');
commit;
"@ | Set-Content -LiteralPath $publishSql -Encoding utf8
  @"
begin;
set local role authenticated;
select set_config('request.jwt.claims','{"sub":"$owner","role":"authenticated","aud":"authenticated"}',true);
select public.admin_set_modern_theme_approval(false,'Synthetic concurrent revocation');
commit;
"@ | Set-Content -LiteralPath $revokeSql -Encoding utf8

  $ctl=Start-Psql $ctlApp $controlSql
  $ctlReady=$false
  for($i=0;$i -lt 50;$i++){
    $n=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$ctlApp' and query ilike '%pg_sleep%';")).Trim()
    if($n -eq '1'){$ctlReady=$true;break}; Start-Sleep -Milliseconds 100
  }
  if(-not $ctlReady){throw 'Advisory-lock controller failed to acquire its test lock.'}
  $pub=Start-Psql $pubApp $publishSql
  Wait-ForLock $pubApp "query ilike '%admin_publish_app_design%'"
  $rev=Start-Psql $revApp $revokeSql
  Wait-ForLock $revApp "query ilike '%admin_set_modern_theme_approval%'"
  foreach($entry in @($pub,$rev)){
    if(-not $entry.Process.WaitForExit(12000)){throw 'A theme transaction did not finish after releasing the test lock.'}
  }
  if($pub.Process.ExitCode -ne 0){throw "Synthetic Modern publication failed: $($pub.Err.Result)"}
  $revText="$($rev.Out.Result)`n$($rev.Err.Result)"
  if($rev.Process.ExitCode -eq 0 -or $revText -notmatch 'modern_theme_must_be_rolled_back_before_revoking_approval'){
    throw "Expected revocation to observe the committed Modern publication: $revText"
  }
  $invariant=(Invoke-Psql @('-At','-d','postgres','-c',"select (p.value #>> '{theme,preset}'='modern' and a.value ->> 'approved'='true' and exists(select 1 from core.app_design_versions v where v.published_by='$publisher' and v.note='synthetic concurrency test'))::int from core.app_settings p cross join core.app_settings a where p.key='app_design_published' and a.key='app_design_modern_approval';")).Trim()
  if($invariant -ne '1'){throw 'Published design, approval state, and version history did not commit consistently.'}
  Write-Host 'ok   Modern publish serializes before owner approval revocation; no deadlock and version/settings remain consistent'
} finally {
  foreach($entry in $script:procs){if($null -ne $entry -and -not $entry.Process.HasExited){try{$entry.Process.Kill($true);$entry.Process.WaitForExit()}catch{}}}
  if(Test-Path -LiteralPath $setup){
    $cleanup=Join-Path $WorkDir "design-$tag-cleanup.sql"
    @"
drop trigger if exists zzz_replay_pause_modern_publish on core.app_design_versions;
drop function if exists core.replay_pause_modern_publish();
delete from identity.audit_log where actor_user_id in ('$owner','$publisher');
delete from core.app_design_versions where published_by='$publisher' and note='synthetic concurrency test';
delete from core.app_settings where key in ('app_design_published','app_design_modern_approval') and updated_by in ('$owner','$publisher');
delete from hr.employment_records where staff_id in ('$ownerStaff','$publisherStaff');
delete from identity.staff_roles where staff_id in ('$ownerStaff','$publisherStaff');
delete from identity.staff_members where id in ('$ownerStaff','$publisherStaff');
delete from identity.profiles where id in ('$owner','$publisher');
delete from auth.users where id in ('$owner','$publisher');
"@ | Set-Content -LiteralPath $cleanup -Encoding utf8
    try{
      Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$cleanup)|Out-Null
      $residue=(Invoke-Psql @('-At','-d','postgres','-c',"select (exists(select 1 from auth.users where id in ('$owner','$publisher')) or exists(select 1 from identity.staff_members where id in ('$ownerStaff','$publisherStaff')) or exists(select 1 from hr.employment_records where staff_id in ('$ownerStaff','$publisherStaff')) or exists(select 1 from core.app_design_versions where published_by='$publisher' and note='synthetic concurrency test') or exists(select 1 from identity.audit_log where actor_user_id in ('$owner','$publisher')) or exists(select 1 from core.app_settings where key in ('app_design_published','app_design_modern_approval')))::int;")).Trim()
      if($residue -ne '0'){throw 'Synthetic Theme Studio rows remained after cleanup.'}
      Write-Host 'ok   synthetic Theme Studio users, settings, version, audit, and employment rows cleaned'
    }catch{Write-Error "Synthetic Theme Studio cleanup failed: $_"}
    Remove-Item -LiteralPath $cleanup -Force -ErrorAction SilentlyContinue
  }
  foreach($f in @($setup,$controlSql,$publishSql,$revokeSql)){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f -Force}}
}
