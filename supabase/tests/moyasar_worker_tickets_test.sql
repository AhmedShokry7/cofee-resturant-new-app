begin;
do $test$
declare token text:=repeat('a',64);
begin
 if has_function_privilege('authenticated','public.consume_moyasar_ticket(text,text)','execute')
    or has_function_privilege('anon','public.consume_moyasar_ticket(text,text)','execute') then raise exception 'ticket ACL'; end if;
 insert into payments.moyasar_worker_dispatch(worker,project_ref,enabled,token_hash,issued_at)
 values('reconcile',repeat('x',20),true,extensions.digest(token,'sha256'),clock_timestamp());
 perform set_config('request.jwt.claim.role','service_role',true);
 if public.consume_moyasar_ticket('settlement-reconcile',token)
   or public.consume_moyasar_ticket('reconcile',repeat('b',64))
   or not public.consume_moyasar_ticket('reconcile',token)
   or public.consume_moyasar_ticket('reconcile',token)
   or public.dispatch_moyasar_reconciliation() then raise exception 'worker lease or ticket failure'; end if;
 update payments.moyasar_worker_dispatch set token_hash=extensions.digest(token,'sha256'),
   consumed_at=null,issued_at=clock_timestamp()-interval '1 minute' where worker='reconcile';
 if public.consume_moyasar_ticket('reconcile',token) then raise exception 'expired'; end if;
end $test$;
rollback;
