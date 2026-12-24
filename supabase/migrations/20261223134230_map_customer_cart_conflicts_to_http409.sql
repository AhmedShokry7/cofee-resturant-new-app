-- PostgREST 14 retries native 40001 forever. A stale customer cart/quote is
-- an application conflict, not a transaction that can succeed by repetition.
-- Keep the existing response code/message for installed clients while using
-- PGRST's explicit HTTP 409 envelope at the database/API boundary.
begin;
set local lock_timeout = '3s';
set local statement_timeout = '20s';

do $migration$
declare
  target text;
  src text;
  mapped text;
  handler constant text := $handler$
exception when serialization_failure then
  get stacked diagnostics v_api_conflict_detail = pg_exception_detail,
                          v_api_conflict_hint = pg_exception_hint;
  raise sqlstate 'PGRST' using
    message = json_build_object(
      'code','40001', 'message',sqlerrm,
      'details',nullif(v_api_conflict_detail,''),
      'hint',nullif(v_api_conflict_hint,'')
    )::text,
    detail = '{"status":409,"headers":{}}';
end;
$function$
$handler$;
begin
  foreach target in array array[
    'public.validate_coupon_for_cart(uuid,text,jsonb,bigint)',
    'public.quote_checkout_legacy(uuid,jsonb,text,uuid,text,uuid)',
    'public.quote_checkout(uuid,jsonb,text,uuid,text,uuid)',
    'public.quote_checkout(uuid,jsonb,text,uuid,text,uuid,bigint)',
    'public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)',
    'public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint)',
    'public.place_order_with_quote_unversioned(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)'
  ] loop
    src := replace(pg_get_functiondef(target::regprocedure),chr(13),'');
    if position('v_api_conflict_detail' in src)>0 then
      raise exception 'Conflict mapping already exists: %',target;
    end if;
    mapped := regexp_replace(src, '\mdeclare\M',
      'declare v_api_conflict_detail text; v_api_conflict_hint text;', 'i');
    if mapped=src then
      raise exception 'Review function declarations: %',target;
    end if;
    src := mapped;
    mapped := regexp_replace(src, E'\nend;\\s*\\$function\\$\\s*$',handler,'i');
    if mapped=src then
      raise exception 'Review function exception boundary: %',target;
    end if;
    execute mapped;
  end loop;
end;
$migration$;

commit;
