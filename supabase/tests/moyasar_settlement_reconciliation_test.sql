begin;
select set_config('request.jwt.claim.role','service_role',true);
do $test$
declare
  v_settlement jsonb := jsonb_build_object(
    'id','3fa85f64-5717-4562-b3fc-2c963f66afa6',
    'currency','SAR','source_currency','SAR','invoicing_currency','SAR',
    'amount',960,'fee',4,'tax',1,'invoicing_fee',4,'invoicing_tax',1,
    'settlement_count',1,'created_at','2026-12-12T00:00:00Z',
    'source',jsonb_build_object('number','4111111111111111'));
  v_lines jsonb := jsonb_build_array(jsonb_build_object(
    'payment_id','a6fc1e70-d080-4eb7-9570-9d6e5a267b9e',
    'type','payment','currency','SAR','source_currency','SAR',
    'invoicing_currency','SAR','payment_amount',1000,'amount',960,
    'settlement_amount',960,'fee',40,'tax',5,
    'invoicing_fee',40,'invoicing_tax',5,
    'transacted_at','2026-12-11T00:00:00Z',
    'source',jsonb_build_object('number','4111111111111111')));
  v_result jsonb;
  v_claim jsonb;
begin
  v_claim := public.claim_moyasar_settlement_scan();
  if v_claim is null or public.claim_moyasar_settlement_scan() is not null then
    raise exception 'scan lease did not exclude concurrent worker';
  end if;
  perform public.finish_moyasar_settlement_scan((v_claim->>'lease_id')::uuid,1,0);
  if public.claim_moyasar_settlement_scan() is null then
    raise exception 'released scan lease did not allow retry';
  end if;
  v_result := public.record_moyasar_settlement_page(v_settlement,1,v_lines,1);
  if v_result->>'status' <> 'recorded' then raise exception 'page not recorded'; end if;
  perform public.record_moyasar_settlement_page(v_settlement,1,v_lines,1);
  if (select count(*) from payments.moyasar_settlement_lines
      where settlement_id=(v_settlement->>'id')::uuid) <> 1 then
    raise exception 'duplicate settlement line inserted';
  end if;
  if (select count(*) from payments.moyasar_settlement_issues
      where settlement_id=(v_settlement->>'id')::uuid) <> 0 then
    raise exception 'identical replay raised discrepancy';
  end if;
  v_result := public.finalize_moyasar_settlement((v_settlement->>'id')::uuid);
  if v_result->>'status' <> 'discrepancy' or
      not exists(select 1 from payments.moyasar_settlement_issues
        where settlement_id=(v_settlement->>'id')::uuid
          and kind='unmatched_payment' and resolved_at is null) then
    raise exception 'unmatched payment not reported';
  end if;
  perform public.finalize_moyasar_settlement((v_settlement->>'id')::uuid);
  if (select count(*) from payments.moyasar_settlement_issues
      where settlement_id=(v_settlement->>'id')::uuid
        and kind='unmatched_payment') <> 1 then
    raise exception 'duplicate issue inserted';
  end if;
  update payments.moyasar_settlements set settlement_count=2
    where id=(v_settlement->>'id')::uuid;
  v_result := public.finalize_moyasar_settlement((v_settlement->>'id')::uuid);
  if v_result->>'status' <> 'discrepancy' or
      not exists(select 1 from payments.moyasar_settlement_issues
        where settlement_id=(v_settlement->>'id')::uuid
          and kind='settlement_count_mismatch' and resolved_at is null
          and expected_minor=2 and observed_minor=1) then
    raise exception 'provider transaction count mismatch was not reported';
  end if;
  update payments.moyasar_settlements set settlement_count=1
    where id=(v_settlement->>'id')::uuid;
  perform public.finalize_moyasar_settlement((v_settlement->>'id')::uuid);
  if exists(select 1 from payments.moyasar_settlement_issues
      where settlement_id=(v_settlement->>'id')::uuid
        and kind='settlement_count_mismatch' and resolved_at is null) then
    raise exception 'resolved settlement count mismatch remained open';
  end if;
  if (select next_page from payments.moyasar_settlements
      where id=(v_settlement->>'id')::uuid) <> 2 then
    raise exception 'settlement cursor not durable';
  end if;
  if (select row_to_json(l)::text from payments.moyasar_settlement_lines l
      where settlement_id=(v_settlement->>'id')::uuid) like '%411111%' then
    raise exception 'cardholder data persisted';
  end if;
  perform public.record_moyasar_settlement_page(v_settlement,1,
    jsonb_set(v_lines,'{0,settlement_amount}','950'::jsonb),1);
  if not exists(select 1 from payments.moyasar_settlement_issues
      where settlement_id=(v_settlement->>'id')::uuid
        and kind='settlement_snapshot_changed' and resolved_at is null) then
    raise exception 'changed provider page was silently overwritten';
  end if;
  if (select settlement_amount_minor from payments.moyasar_settlement_lines
      where settlement_id=(v_settlement->>'id')::uuid) <> 960 then
    raise exception 'changed provider page replaced original financial evidence';
  end if;
end;
$test$;
rollback;
