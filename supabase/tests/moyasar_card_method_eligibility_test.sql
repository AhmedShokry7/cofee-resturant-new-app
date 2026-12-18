-- The general card method must permit a fresh card form by default. Saved-card
-- only is an explicit configuration, while mada remains separately eligible.
\set ON_ERROR_STOP on
begin;

do $test$
begin
 if not exists(select from payments.payment_methods
     where code='card' and is_active is true and is_online is true
       and requires_saved_card is false) then
   raise exception 'general card method is still blocked from new-card checkout';
 end if;
 if not exists(select from payments.payment_methods
     where code='mada' and is_active is true and is_online is true
       and requires_saved_card is false) then
   raise exception 'mada should remain separately eligible for new-card checkout';
 end if;
 update payments.payment_methods
    set requires_saved_card=true,updated_at=clock_timestamp()
  where code='card';
 update payments.payment_methods
    set requires_saved_card=false,updated_at=clock_timestamp()
  where code='card' and is_active is true and is_online is true
    and requires_saved_card is true and created_at=updated_at;
 if not exists(select from payments.payment_methods
     where code='card' and requires_saved_card is true) then
   raise exception 'forward correction would overwrite an explicit Admin method setting';
 end if;
 raise notice 'PASS: default card and mada methods allow new-card checkout';
end $test$;

rollback;
