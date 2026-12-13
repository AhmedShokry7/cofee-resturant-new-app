-- Detect incomplete or inconsistent settlement pages against the provider's
-- declared count of transactions in the settlement.
begin;

create or replace function public.finalize_moyasar_settlement(p_settlement_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $fn$
declare
  v_s payments.moyasar_settlements%rowtype;
  v_issues integer;
  v_line_count integer;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode='42501';
  end if;
  select * into v_s from payments.moyasar_settlements
    where id=p_settlement_id for update;
  if not found or v_s.total_pages is null or v_s.next_page <= v_s.total_pages
      then
    raise exception 'settlement pages incomplete' using errcode='23514';
  end if;
  update payments.moyasar_settlement_issues set resolved_at=now()
    where settlement_id=p_settlement_id and kind <> 'settlement_snapshot_changed'
      and resolved_at is null;
  insert into payments.moyasar_settlement_issues(
    settlement_id,page,ordinal,kind,payment_id,branch_id,
    expected_minor,observed_minor)
  select l.settlement_id,l.page,l.ordinal,
    case when i.payment_id is null and t.id is null then 'unmatched_payment'
      when coalesce(i.currency_code,t.currency_code) <> l.currency_code
        then 'payment_currency_mismatch'
      else 'payment_amount_mismatch' end,
    l.payment_id,coalesce((i.checkout_payload->>'branch_id')::uuid,o.branch_id),
    round(coalesce(i.amount,t.amount)*100)::bigint,l.payment_amount_minor
  from payments.moyasar_settlement_lines l
    left join public.moyasar_checkout_intents i on i.payment_id=l.payment_id
    left join payments.payment_transactions t on t.provider='moyasar'
      and t.provider_reference=l.payment_id::text
    left join orders.orders o on o.id=t.order_id
  where l.settlement_id=p_settlement_id and l.line_type='payment'
    and (i.payment_id is null and t.id is null
      or coalesce(i.currency_code,t.currency_code) <> l.currency_code
      or round(coalesce(i.amount,t.amount)*100)::bigint <> l.payment_amount_minor)
  on conflict (settlement_id,page,ordinal,kind) do update set
    last_seen_at=now(),resolved_at=null,
    expected_minor=excluded.expected_minor,observed_minor=excluded.observed_minor;
  insert into payments.moyasar_settlement_issues(
    settlement_id,page,ordinal,kind,payment_id,branch_id)
  select l.settlement_id,l.page,l.ordinal,'unmatched_refund',l.payment_id,o.branch_id
  from payments.moyasar_settlement_lines l
    left join payments.payment_transactions t on t.provider='moyasar'
      and t.provider_reference=l.payment_id::text
    left join orders.orders o on o.id=t.order_id
  where l.settlement_id=p_settlement_id and l.line_type='refund'
    and not exists (select 1 from payments.payment_refunds r
      where r.payment_transaction_id=t.id and r.status='succeeded')
  on conflict (settlement_id,page,ordinal,kind) do update
    set last_seen_at=now(),resolved_at=null;

  select count(*)::integer into v_line_count
    from payments.moyasar_settlement_lines
   where settlement_id=p_settlement_id;
  if v_line_count <> v_s.settlement_count then
    insert into payments.moyasar_settlement_issues(
      settlement_id,kind,expected_minor,observed_minor)
    values(p_settlement_id,'settlement_count_mismatch',
      v_s.settlement_count,v_line_count)
    on conflict (settlement_id,page,ordinal,kind) do update
      set last_seen_at=now(),resolved_at=null,
        expected_minor=excluded.expected_minor,observed_minor=excluded.observed_minor;
  end if;

  if (select coalesce(sum(settlement_amount_minor),0)
        from payments.moyasar_settlement_lines
        where settlement_id=p_settlement_id) <> v_s.amount_minor then
    insert into payments.moyasar_settlement_issues(
      settlement_id,kind,expected_minor,observed_minor)
    values(p_settlement_id,'settlement_total_mismatch',v_s.amount_minor,
      (select coalesce(sum(settlement_amount_minor),0)
       from payments.moyasar_settlement_lines where settlement_id=p_settlement_id))
    on conflict (settlement_id,page,ordinal,kind) do update
      set last_seen_at=now(),resolved_at=null,
        expected_minor=excluded.expected_minor,observed_minor=excluded.observed_minor;
  end if;
  select count(*) into v_issues from payments.moyasar_settlement_issues
    where settlement_id=p_settlement_id and resolved_at is null;
  update payments.moyasar_settlements set
    status=case when v_issues=0 then 'complete' else 'discrepancy' end,
    checked_at=now(),updated_at=now() where id=p_settlement_id;
  return jsonb_build_object('status',case when v_issues=0 then 'complete'
    else 'discrepancy' end,'issues',v_issues);
end;
$fn$;
revoke all on function public.finalize_moyasar_settlement(uuid)
  from public,anon,authenticated;
grant execute on function public.finalize_moyasar_settlement(uuid) to service_role;

commit;
