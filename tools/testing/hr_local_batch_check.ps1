$ErrorActionPreference='Stop'
$bin=Resolve-Path "$PSScriptRoot/../../.tools/postgresql17/bin/psql.exe"
$expected=Resolve-Path "$PSScriptRoot/../../.tools/hr_contract_assets_replay_20270101/data"
$opts=@('-X','-h','127.0.0.1','-p','55472','-U','postgres','-d','postgres','-v','ON_ERROR_STOP=1')
if ([IO.Path]::GetFullPath((& $bin @opts -Atc 'show data_directory')) -ne $expected.Path) {throw 'Unexpected cluster'}
$body=@'
begin;
drop table hr.housing_occupancies,hr.housing_sites,hr.employee_obligations restrict;
savepoint before_batch;
'@
foreach($version in '20261231180000','20261231183000','20261231270000'){
 $sql=Get-Content "$PSScriptRoot/../../supabase/migrations/${version}_*.sql" -Raw
 if ($sql -notmatch '(?is)^\s*begin;(.+)commit;\s*$') {throw 'Unexpected wrapper'}
 $inner=$Matches[1]
 if ($inner -match '(?im)^\s*(commit|rollback|end transaction)\b') {throw 'Unexpected control'}
 $body+=$inner
}
$body+=@'
do $$ begin
 if (select count(*) from pg_proc where pronamespace='public'::regnamespace and proname ~ '^admin_hr_.*(housing|obligation)' and prosecdef and not has_function_privilege('anon',oid,'execute') and has_function_privilege('authenticated',oid,'execute'))<>10 then raise exception 'RPC ACL'; end if;
 if exists(select from pg_class where oid in ('hr.housing_sites'::regclass,'hr.housing_occupancies'::regclass,'hr.employee_obligations'::regclass) and (has_table_privilege('authenticated',oid,'select,insert,update,delete') or has_table_privilege('anon',oid,'select,insert,update,delete'))) then raise exception 'table ACL'; end if;
end $$;
rollback to before_batch;
do $$ begin
 if to_regclass('hr.housing_sites') is not null or to_regclass('hr.housing_occupancies') is not null or to_regclass('hr.employee_obligations') is not null then raise exception 'rollback failed'; end if;
end $$;
rollback;
'@
$body | & $bin @opts -q
if($LASTEXITCODE -ne 0){throw 'Rehearsal failed'}
Write-Output 'Local batch ACL and rollback passed'
