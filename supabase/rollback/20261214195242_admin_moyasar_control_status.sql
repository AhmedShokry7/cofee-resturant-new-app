-- Roll back only the status RPC from this standalone migration.
-- Refuse the operation when the later operational-controls migration is present,
-- since its versioned status RPC and payment-entry safeguards depend on it.
begin;
set local lock_timeout = '2s';
set local statement_timeout = '15s';

do $guard$
begin
  if to_regprocedure('public.admin_moyasar_control_status_v2()') is not null then
    raise exception
      'rollback refused: roll back the later Moyasar operational-controls migration first';
  end if;
end
$guard$;

drop function if exists public.admin_moyasar_control_status();
notify pgrst, 'reload schema';
commit;
