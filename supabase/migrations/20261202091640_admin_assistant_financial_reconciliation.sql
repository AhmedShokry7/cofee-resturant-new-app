-- Forward-only release for the owner-authorized AI assistant implementation.

begin;

-- Present only bounded, aggregate finance data to the assistant. The source
-- reconciliation RPC includes unbounded order identifiers and is never
-- returned directly by this wrapper.
create or replace function public.admin_assistant_financial_reconciliation(
  p_from timestamptz,
  p_until timestamptz,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_raw jsonb;
  v_orders jsonb;
  v_docs jsonb;
  v_refunds jsonb;
  v_sales jsonb;
  v_failed_invoice_documents bigint;
  v_over_reserved_refunds bigint;
  v_remaining_refundable_balance numeric;
  v_clean_adjustments jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'missing permission: payments.read' using errcode = '42501';
  end if;
  if p_from is null or p_until is null or p_until <= p_from
     or p_until - p_from > interval '366 days' then
    raise exception 'reporting period must be valid and no longer than 366 days' using errcode = '22023';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch is outside the caller scope' using errcode = '42501';
  end if;

  v_raw := public.admin_financial_reconciliation(p_from, p_until, p_branch_id);
  v_orders := coalesce(v_raw->'orders', '{}'::jsonb);
  v_docs := coalesce(v_raw->'invoice_documents', '{}'::jsonb);
  v_refunds := coalesce(v_raw->'refunds', '{}'::jsonb);
  v_sales := coalesce(v_raw->'net_sales', '{}'::jsonb);

  -- The source RPC predates a complete test_only filter in these four
  -- aggregates. Recompute them here with the production-record predicate.
  select count(*) into v_failed_invoice_documents
  from orders.invoice_documents d
  join orders.invoices i on i.id = d.invoice_id
  where i.test_only is not true
    and d.status = 'failed'
    and i.issued_at >= p_from and i.issued_at < p_until
    and identity.can_manage_branch(i.branch_id)
    and (p_branch_id is null or i.branch_id = p_branch_id);

  select count(*) into v_over_reserved_refunds
  from (
    select pt.id
    from payments.payment_transactions pt
    join orders.orders o on o.id = pt.order_id
    join payments.payment_refunds r on r.payment_transaction_id = pt.id
    join orders.orders refund_order on refund_order.id = r.order_id
    where o.test_only is not true
      and refund_order.test_only is not true
      and pt.status in ('captured', 'refunded')
      and identity.can_manage_branch(o.branch_id)
      and (p_branch_id is null or o.branch_id = p_branch_id)
    group by pt.id, pt.amount
    having sum(case
      when r.status = 'succeeded' then r.confirmed_amount
      when r.status in ('pending', 'unknown') then r.requested_amount
      else 0
    end) > pt.amount
  ) q;

  select coalesce(sum(greatest(pt.amount - coalesce(rsv.reserved, 0), 0)), 0)
  into v_remaining_refundable_balance
  from payments.payment_transactions pt
  join orders.orders o on o.id = pt.order_id
  left join lateral (
    select sum(case
      when r.status = 'succeeded' then r.confirmed_amount
      when r.status in ('pending', 'unknown') then r.requested_amount
      else 0
    end) as reserved
    from payments.payment_refunds r
    join orders.orders refund_order on refund_order.id = r.order_id
    where r.payment_transaction_id = pt.id
      and refund_order.test_only is not true
  ) rsv on true
  where o.test_only is not true
    and pt.status in ('captured', 'refunded')
    and identity.can_manage_branch(o.branch_id)
    and (p_branch_id is null or o.branch_id = p_branch_id);

  select jsonb_build_object(
    'credit_note_amount', coalesce(sum(a.amount) filter (where a.adjustment_type = 'credit_note'), 0),
    'credit_note_vat', coalesce(sum(a.vat_amount) filter (where a.adjustment_type = 'credit_note'), 0),
    'debit_note_amount', coalesce(sum(a.amount) filter (where a.adjustment_type = 'debit_note'), 0),
    'debit_note_vat', coalesce(sum(a.vat_amount) filter (where a.adjustment_type = 'debit_note'), 0)
  ) into v_clean_adjustments
  from orders.invoice_adjustments a
  join orders.invoices i on i.id = a.invoice_id
  where i.test_only is not true
    and a.issued_at >= p_from and a.issued_at < p_until
    and identity.can_manage_branch(i.branch_id)
    and (p_branch_id is null or i.branch_id = p_branch_id);

  return jsonb_build_object(
    'from', p_from,
    'until', p_until,
    'orders', jsonb_build_object(
      'paid_count', v_orders->'paid_count',
      'paid_total', v_orders->'paid_total',
      'missing_invoice_count', v_orders->'missing_invoice_count'
    ),
    'invoice_documents', jsonb_build_object(
      'not_ready_count', v_docs->'not_ready_count',
      'failed_count', v_failed_invoice_documents
    ),
    'duplicate_invoice_order_count', jsonb_array_length(coalesce(v_raw->'duplicate_invoice_orders', '[]'::jsonb)),
    'payment_invoice_mismatch_count', jsonb_array_length(coalesce(v_raw->'payment_invoice_mismatches', '[]'::jsonb)),
    'vat_by_treatment', coalesce(v_raw->'vat_by_treatment', '[]'::jsonb),
    'refunds', jsonb_build_object(
      'requested_amount', v_refunds->'requested_amount',
      'confirmed_amount', v_refunds->'confirmed_amount',
      'fully_refunded_payment_count', v_refunds->'fully_refunded_payment_count',
      'partially_refunded_payment_count', v_refunds->'partially_refunded_payment_count',
      'pending_count', v_refunds->'pending_count',
      'failed_count', v_refunds->'failed_count',
      'over_reserved_count', v_over_reserved_refunds,
      'remaining_refundable_balance', v_remaining_refundable_balance
    ),
    'adjustments', v_clean_adjustments,
    'net_sales', jsonb_build_object(
      'invoice_gross', v_sales->'invoice_gross',
      'invoice_taxable_base', v_sales->'invoice_taxable_base',
      'invoice_vat', v_sales->'invoice_vat',
      'net_taxable_sales', v_sales->'net_taxable_sales',
      'net_vat', v_sales->'net_vat'
    )
  );
end;
$fn$;

revoke all on function public.admin_assistant_financial_reconciliation(timestamptz, timestamptz, uuid) from public, anon;
grant execute on function public.admin_assistant_financial_reconciliation(timestamptz, timestamptz, uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
