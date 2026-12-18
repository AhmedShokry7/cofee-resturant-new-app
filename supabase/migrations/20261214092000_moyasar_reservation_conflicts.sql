-- Staging only until the immutable checkout migration has been validated.
-- These deterministic mismatches need a new quote, never a transaction retry.
do $guard$
declare
  target regprocedure := 'public.reserve_moyasar_checkout_intent(uuid,uuid,text,jsonb,numeric,text)'::regprocedure;
  original text := pg_get_functiondef(target);
  revised text;
begin
  perform set_config('lock_timeout','2s',true);
  if regexp_count(original, $pattern$raise exception 'cart_revision_conflict'\s+using errcode = '40001'$pattern$) <> 2 then
    raise exception 'Unexpected reservation definition';
  end if;
  revised := regexp_replace(original,
    $pattern$(raise exception 'cart_revision_conflict'\s+using errcode = )'40001'$pattern$,
    $replacement$\1'PT409'$replacement$, 'g');
  execute revised;
  if pg_get_functiondef(target) <> revised then raise exception 'Reservation verification failed'; end if;
end
$guard$;
