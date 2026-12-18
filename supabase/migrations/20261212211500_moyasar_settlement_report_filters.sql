-- Date and branch filtering is server-side so branch scoped roles cannot
-- infer hidden settlement rows from local UI filtering.
begin;

drop function if exists public.admin_moyasar_settlement_report(integer,integer);
create function public.admin_moyasar_settlement_report(
  p_limit integer default 100,
  p_offset integer default 0,
  p_date_from timestamptz default null,
  p_date_to timestamptz default null,
  p_branch_id uuid default null
) returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'payments.read required' using errcode='42501';
  end if;
  if p_date_from is not null and p_date_to is not null
      and p_date_to <= p_date_from then
    raise exception 'invalid settlement report date range' using errcode='22023';
  end if;
  with visible_lines as (
    select l.*,coalesce((i.checkout_payload->>'branch_id')::uuid,o.branch_id) branch_id,
      b.code branch_code,b.name_ar branch_name_ar,b.name_en branch_name_en,
      i.order_id checkout_order_id,t.order_id target_order_id
    from payments.moyasar_settlement_lines l
      left join public.moyasar_checkout_intents i on i.payment_id=l.payment_id
      left join payments.payment_transactions t on t.provider='moyasar'
        and t.provider_reference=l.payment_id::text
      left join orders.orders o on o.id=t.order_id
      left join core.branches b on b.id=coalesce((i.checkout_payload->>'branch_id')::uuid,o.branch_id)
  ), rows as (
    select s.id settlement_id,s.provider_created_at,s.status settlement_status,
      s.currency_code settlement_currency,
      case when identity.manages_all_branches() then s.amount_minor end settlement_amount_minor,
      case when identity.manages_all_branches() then s.fee_minor end settlement_fee_minor,
      case when identity.manages_all_branches() then s.tax_minor end settlement_tax_minor,
      case when identity.manages_all_branches() then s.settlement_count end settlement_count,
      l.page,l.ordinal,l.payment_id,
      l.line_type,l.currency_code,l.payment_amount_minor,l.amount_minor,
      l.settlement_amount_minor,l.fee_minor,l.tax_minor,l.transacted_at,
      coalesce(l.checkout_order_id,l.target_order_id) order_id,l.branch_id,
      l.branch_code,l.branch_name_ar,l.branch_name_en,
      (select count(*) from payments.moyasar_settlement_issues issue
       where issue.settlement_id=s.id and issue.resolved_at is null
         and (issue.branch_id=l.branch_id or issue.branch_id is null
           and identity.can_manage_branch(null::uuid))) open_issues,
      (select coalesce(jsonb_agg(distinct issue.kind),'[]'::jsonb)
         from payments.moyasar_settlement_issues issue
        where issue.settlement_id=s.id and issue.resolved_at is null
          and (issue.branch_id=l.branch_id or issue.branch_id is null
            and identity.can_manage_branch(null::uuid))) open_issue_kinds
    from payments.moyasar_settlements s
      join visible_lines l on l.settlement_id=s.id
    where identity.can_manage_branch(l.branch_id)
      and (p_branch_id is null or l.branch_id=p_branch_id)
      and (p_date_from is null or s.provider_created_at >= p_date_from)
      and (p_date_to is null or s.provider_created_at < p_date_to)
    order by s.provider_created_at desc,l.page,l.ordinal
    limit least(greatest(p_limit,1),500)
    offset greatest(p_offset,0)
  ) select coalesce(jsonb_agg(to_jsonb(rows)),'[]'::jsonb)
    into v_result from rows;
  return v_result;
end;
$fn$;
revoke all on function public.admin_moyasar_settlement_report(
  integer,integer,timestamptz,timestamptz,uuid) from public,anon;
grant execute on function public.admin_moyasar_settlement_report(
  integer,integer,timestamptz,timestamptz,uuid) to authenticated;

commit;
