do $repair$
declare
  target record;
  original text;
  revised text;
begin
  perform set_config('lock_timeout','2s',true);
  for target in select * from (values
    ('public.replace_cart_versioned(uuid,jsonb,bigint,uuid)'::regprocedure, '84e8a9768c6994e207f54bfcf2f29c70'),
    ('public.quote_checkout(uuid,jsonb,text,uuid,text,uuid,bigint)'::regprocedure, 'a2b77379aadc218221d48534895b55a0')
  ) as targets(fn, fingerprint) loop
    original := pg_get_functiondef(target.fn);
    if md5(original) <> target.fingerprint then raise exception 'Definition changed'; end if;
    revised := case target.fingerprint
      when '84e8a9768c6994e207f54bfcf2f29c70' then replace(original,$old$raise exception 'cart_revision_conflict'
      using errcode = '40001',
            detail = format('expected_revision=%s actual_revision=%s',
                            p_expected_revision, v_revision);$old$,$new$raise sqlstate 'PGRST' using
      message = json_build_object('code','40001','message','cart_revision_conflict',
        'details',format('expected_revision=%s actual_revision=%s',
                            p_expected_revision, v_revision),'hint',null)::text,
      detail = '{"status":409,"headers":{}}';$new$)
      when 'a2b77379aadc218221d48534895b55a0' then replace(original,$old$raise exception 'cart_revision_conflict'
      using errcode = '40001', detail = format(
        'expected_revision=%s actual_revision=%s',
        p_expected_cart_revision, v_revision);$old$,$new$raise sqlstate 'PGRST' using
      message = json_build_object('code','40001','message','cart_revision_conflict',
        'details',format(
        'expected_revision=%s actual_revision=%s',
        p_expected_cart_revision, v_revision),'hint',null)::text,
      detail = '{"status":409,"headers":{}}';$new$)
    end;
    if revised = original then raise exception 'Missing conflict clause'; end if;
    execute revised;
    if pg_get_functiondef(target.fn) <> revised then raise exception 'Unexpected definition'; end if;
  end loop;
end
$repair$;
