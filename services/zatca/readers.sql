begin;
create or replace function payments.pos_invoice_summary(p_order_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_order orders.orders%rowtype;
  v_branch core.branches%rowtype;
  v_tax_rate numeric := 0;
  v_vat numeric := 0;
  v_taxable numeric := 0;
  v_before numeric := 0;
  v_seller jsonb;
  v_invoice_number text;
begin
  select * into v_order from orders.orders where id = p_order_id;
  if not found then return '{}'::jsonb; end if;
  -- New paid POS sales synchronously enter the same durable invoice path that
  -- the deferred order trigger uses for online checkout. Legacy rows lack a
  -- tax/seller snapshot and are not retroactively issued here.
  if v_order.payment_status = 'paid' and v_order.seller_snapshot is not null then
    perform orders.issue_invoice_for_order(p_order_id);
    select i.invoice_number into v_invoice_number
      from orders.invoices i where i.order_id = p_order_id;
  end if;
  select * into v_branch from core.branches where id = v_order.branch_id;
  select coalesce(v_order.seller_snapshot, '{}'::jsonb) into v_seller;

  if v_order.vat_amount is not null then
    v_vat := v_order.vat_amount;
    v_taxable := coalesce(v_order.taxable_base, 0);
    v_tax_rate := coalesce(v_order.tax_rate_snapshot, 0);
  else
    -- Historical compatibility only: the original order never retained its
    -- old tax configuration, so this fallback is not used for archived tax
    -- invoices and must not be treated as a verified historical VAT amount.
    select coalesce(b.tax_rate, 0) into v_tax_rate
      from core.brands b order by b.created_at limit 1;
    if coalesce((select tax_included from core.brands order by created_at limit 1), true)
       and v_tax_rate > 0 then
      v_vat := round(v_order.grand_total * v_tax_rate / (100 + v_tax_rate), 2);
      v_taxable := round(v_order.grand_total - v_vat, 2);
    else
      v_vat := coalesce(v_order.tax_total, 0);
      v_taxable := round(v_order.subtotal - v_order.discount_total, 2);
    end if;
  end if;
  v_before := round(coalesce(v_order.subtotal, 0)
    + coalesce(v_order.product_discount_total, 0)
    + coalesce(v_order.discount_total, 0), 2);
  return jsonb_build_object(
    'product_discount_total', coalesce(v_order.product_discount_total, 0),
    'invoice_number', v_invoice_number,
    'phase2_invoice_id', (select j.id from orders.invoices i join einvoice.jobs j on j.id=i.id where i.order_id=p_order_id),
    'phase2_test', exists(select 1 from orders.invoices i join einvoice.jobs j on j.id=i.id join einvoice.units u on u.branch_id=j.branch_id where i.order_id=p_order_id and u.environment<>'production'),
    'company_buyer', (select i.snapshot->'buyer' from orders.invoices i where i.order_id=p_order_id and i.invoice_type='standard'),
    'invoice_issued_at', (select i.issued_at from orders.invoices i where i.order_id = p_order_id),
    'invoice_issued', v_invoice_number is not null,
    'invoice_type', (select i.invoice_type from orders.invoices i where i.order_id = p_order_id),
    'tax_registration_status', v_order.tax_registration_status_snapshot,
    'discount_total', coalesce(v_order.discount_total, 0),
    'before_discount_total', v_before,
    'taxable_total', v_taxable, 'vat_total', v_vat,
    'tax_rate', v_tax_rate, 'tax_included', coalesce(v_order.tax_included_snapshot, true),
    'seller_name_ar', case when v_order.seller_snapshot is not null
      then v_seller->>'name_ar' else v_branch.name_ar end,
    'seller_name_en', case when v_order.seller_snapshot is not null
      then v_seller->>'name_en' else v_branch.name_en end,
    'seller_legal_name', case when v_order.seller_snapshot is not null
      then v_seller->>'legal_name'
      else coalesce(v_branch.legal_name, v_branch.name_ar) end,
    'seller_vat_number', case when v_order.seller_snapshot is not null
      then v_seller->>'vat_number' else v_branch.vat_number end,
    'seller_address_ar', case when v_order.seller_snapshot is not null
      then v_seller->>'address_ar'
      else coalesce(v_branch.address_ar, v_branch.address) end,
    'seller_address_en', case when v_order.seller_snapshot is not null
      then v_seller->>'address_en'
      else coalesce(v_branch.address_en, v_branch.address) end,
    'seller_phone', case when v_order.seller_snapshot is not null
      then v_seller->>'phone' else v_branch.phone end
  );
end;
$fn$;
revoke all on function payments.pos_invoice_summary(uuid) from public, anon, authenticated;
create or replace function public.invoice_document_access(p_invoice_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select jsonb_build_object(
    'invoice_id', i.id, 'invoice_number', i.invoice_number,
    'invoice_type', i.invoice_type, 'status', i.status,
    'test_only', i.test_only, 'test_run_id', i.test_run_id,
    'issued_at', i.issued_at, 'currency_code', i.currency_code,
    'snapshot', i.snapshot, 'snapshot_sha256', i.snapshot_sha256,
    'phase2_required', j.id is not null or i.invoice_type='standard',
    'phase2_test', exists(select 1 from einvoice.units u where u.branch_id=j.branch_id and u.environment<>'production'),
    'phase2_qr', case when i.invoice_type<>'standard' or (j.state='cleared' and j.cleared_xml is not null) then j.qr end,
    'document_status', coalesce(d.status, 'pending')
  ) into v_result
  from orders.invoices i
  join orders.orders o on o.id = i.order_id left join einvoice.jobs j on j.id=i.id
  left join orders.invoice_documents d on d.invoice_id = i.id
  where i.id = p_invoice_id
    and i.status = 'issued'
    and (i.invoice_type<>'standard' or (j.state='cleared' and j.cleared_xml is not null and j.qr is not null))
    and (o.user_id = auth.uid() or (
      identity.is_staff() and identity.has_permission('orders.read')
      and identity.can_manage_branch(i.branch_id)
    ));
  if v_result is null then raise exception 'invoice not found' using errcode = 'P0002'; end if;
  return v_result;
end;
$fn$;
notify pgrst,'reload schema';
create function public.pos_signed_invoice_qr(p_invoice_id uuid) returns text
language sql stable security definer set search_path='' as $$
 select j.qr from einvoice.jobs j join orders.invoices i on i.id=j.id
 where i.id=p_invoice_id and (i.invoice_type='simplified' or
   (i.invoice_type='standard' and j.state='cleared' and j.cleared_xml is not null))
 and auth.uid() is not null and identity.is_staff()
 and identity.has_permission('pos.manage') and identity.can_manage_branch(i.branch_id)
$$;
revoke all on function public.pos_signed_invoice_qr(uuid) from public,anon;
grant execute on function public.pos_signed_invoice_qr(uuid) to authenticated;
revoke all on function public.invoice_document_access(uuid) from public,anon;
grant execute on function public.invoice_document_access(uuid) to authenticated;
commit;
