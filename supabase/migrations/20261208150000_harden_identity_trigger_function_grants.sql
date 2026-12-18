-- Trigger functions are invoked by PostgreSQL through their attached triggers;
-- client roles do not need direct EXECUTE. Remove the default PUBLIC grant from
-- every application trigger function while preserving any explicit grants to
-- named roles (including the authenticated grants from migration 188).
do $$
declare
  v_function record;
begin
  for v_function in
    select p.oid::regprocedure as signature
      from pg_catalog.pg_proc p
      join pg_catalog.pg_namespace n on n.oid = p.pronamespace
     where p.prorettype = 'pg_catalog.trigger'::pg_catalog.regtype
     and n.nspname in ('public','identity','core','catalog','orders','cart','payments',
                       'marketing','loyalty','hr','pos','delivery','support','notifications',
                       'ai','engagement','floor','inventory','kitchen','subscriptions')
  loop
    execute pg_catalog.format('revoke execute on function %s from public, anon', v_function.signature);
  end loop;
end;
$$;

comment on function identity.handle_customer_profile_deletion() is
  'BEFORE DELETE trigger on identity.profiles that detaches and anonymizes related customer records. Trigger-only; direct EXECUTE revoked from PUBLIC and anon by 20261208150000.';

notify pgrst, 'reload schema';
