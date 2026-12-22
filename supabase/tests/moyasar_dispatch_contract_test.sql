begin;
do $test$
declare
  evidence regprocedure := 'public.moyasar_refund_was_dispatched(uuid)'::regprocedure;
  reservation regprocedure := 'public.reserve_moyasar_checkout_intent(uuid,uuid,text,jsonb,numeric,text)'::regprocedure;
begin
  if has_function_privilege('authenticated',evidence,'execute')
     or has_function_privilege('anon',evidence,'execute')
     or not has_function_privilege('service_role',evidence,'execute')
     or public.moyasar_refund_was_dispatched(gen_random_uuid()) is not false then
    raise exception 'invalid refund evidence access';
  end if;
  if regexp_count(pg_get_functiondef(reservation), 'PT409') <> 3
    or regexp_count(pg_get_functiondef(reservation), 'cart_revision_conflict') <> 2
    or regexp_count(pg_get_functiondef(reservation), 'checkout key already used') <> 1
    or position('40001' in pg_get_functiondef(reservation)) > 0 then
    raise exception 'reservation conflict can retry';
  end if;
end
$test$;
rollback;
