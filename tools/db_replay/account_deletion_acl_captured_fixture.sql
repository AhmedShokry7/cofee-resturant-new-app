-- Isolated replay only: the hosted ACL captured before the revoke migration.
grant execute on function public.service_finish_account_deletion(uuid,uuid,text)
  to authenticated,service_role;
