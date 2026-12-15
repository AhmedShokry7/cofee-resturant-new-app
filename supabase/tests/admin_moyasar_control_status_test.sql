-- Verifies the deployment contract and deny-by-default authorization without
-- inserting or changing business data.
\set ON_ERROR_STOP on
begin;
do $test$
begin
  if to_regprocedure('public.admin_moyasar_control_status()') is null then
    raise exception 'control status RPC is missing';
  end if;
  if not has_function_privilege('authenticated',
      'public.admin_moyasar_control_status()', 'execute') then
    raise exception 'authenticated Admin role lacks RPC execute';
  end if;
  if has_function_privilege('anon',
      'public.admin_moyasar_control_status()', 'execute') or
     exists (select from pg_proc p cross join lateral aclexplode(p.proacl) a
       where p.oid='public.admin_moyasar_control_status()'::regprocedure
         and a.grantee=0 and a.privilege_type='EXECUTE') then
    raise exception 'public or anon can execute control status';
  end if;
  perform set_config('request.jwt.claim.role','authenticated',true);
  perform set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000000',true);
  begin
    perform public.admin_moyasar_control_status();
    raise exception 'non-staff caller was allowed';
  exception when sqlstate '42501' then
    null;
  end;
end
$test$;
rollback;

