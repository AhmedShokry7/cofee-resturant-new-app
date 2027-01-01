begin;
create or replace function public.admin_issue_refund_credit_note(
  p_refund_id uuid,
  p_vat_amount numeric,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_refund payments.payment_refunds%rowtype;
  v_invoice orders.invoices%rowtype;
  v_order orders.orders%rowtype;
  v_amount numeric(12,2);
  v_vat numeric(12,2);
  v_number text;
  v_snapshot jsonb;
  v_id uuid;
  v_prior_credit_amount numeric(12,2);
  v_prior_credit_vat numeric(12,2);
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'missing permission: payments.read' using errcode = '42501';
  end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'reason is required' using errcode = '22023';
  end if;
  select * into v_refund from payments.payment_refunds
   where id = p_refund_id for update;
  if not found or v_refund.status <> 'succeeded' then
    raise exception 'only a successful refund can be linked to a credit note' using errcode = '23514';
  end if;
  select * into v_invoice from orders.invoices where order_id = v_refund.order_id for update;
  if not found or v_invoice.invoice_type not in ('simplified','standard')
     or v_invoice.snapshot->>'tax_registration_status' is distinct from 'registered'
     or v_invoice.snapshot->>'tax_treatment' is distinct from 'standard'
     or coalesce(nullif(v_invoice.snapshot->>'tax_rate','')::numeric,-1) <> 15
     or v_invoice.currency_code is distinct from 'SAR' then
    raise exception 'refund has no issued ZATCA tax invoice' using errcode = '23514';
  end if;
  select * into v_order from orders.orders where id = v_refund.order_id;
  if not identity.can_manage_branch(v_invoice.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  select id into v_id from orders.invoice_adjustments where payment_refund_id = p_refund_id;
  if found then
    select adjustment_number into v_number from orders.invoice_adjustments where id = v_id;
    return jsonb_build_object('id', v_id, 'adjustment_number', v_number, 'reused', true);
  end if;

  if v_invoice.invoice_type='standard' and not exists(
    select 1 from einvoice.jobs j where j.id=v_invoice.id and j.state='cleared' and j.cleared_xml is not null
  ) then raise exception 'standard invoice pending clearance' using errcode='23514'; end if;
  if v_invoice.invoice_type='simplified' and not exists(
    select 1 from einvoice.jobs j where j.id=v_invoice.id and j.state='reported' and j.signed_xml is not null
  ) then raise exception 'simplified invoice pending reporting' using errcode='23514'; end if;
  v_amount := v_refund.confirmed_amount;
  if v_amount is null or v_amount<=0 or v_refund.currency_code is distinct from v_invoice.currency_code then
    raise exception 'invalid refund amount or currency' using errcode='23514';
  end if;
  if p_vat_amount is null or p_vat_amount < 0 or p_vat_amount >= v_amount
     or p_vat_amount <> round(p_vat_amount, 2)
     or round((v_amount-p_vat_amount)*0.15,2) <> p_vat_amount then
    raise exception 'accountant-confirmed VAT adjustment amount is required'
      using errcode = '22023';
  end if;
  v_vat := p_vat_amount;
  select coalesce(sum(amount), 0), coalesce(sum(vat_amount), 0)
    into v_prior_credit_amount, v_prior_credit_vat
    from orders.invoice_adjustments
   where invoice_id = v_invoice.id and adjustment_type = 'credit_note';
  if v_prior_credit_amount + v_amount > (v_invoice.snapshot->>'grand_total')::numeric
     or v_prior_credit_vat + v_vat > coalesce((v_invoice.snapshot->>'vat_amount')::numeric, 0) then
    raise exception 'credit notes would exceed the original invoice totals'
      using errcode = '23514';
  end if;
  v_number := 'CN-' || to_char(now(), 'YYYY') || '-' ||
    lpad(nextval('orders.adjustment_number_seq')::text, 8, '0');
  v_snapshot := jsonb_build_object(
    'adjustment_type', 'credit_note', 'issued_at', now(),
    'original_invoice_id', v_invoice.id,
    'original_invoice_number', v_invoice.invoice_number,
    'refund_id', v_refund.id,
    'order_id', v_order.id, 'order_number', v_order.order_number,
    'amount', v_amount, 'vat_amount', v_vat,
    'currency_code', v_refund.currency_code,
    'reason', left(btrim(p_reason), 500)
  );
  insert into orders.invoice_adjustments (
    adjustment_number, invoice_id, payment_refund_id, adjustment_type,
    currency_code, amount, vat_amount, reason, snapshot, snapshot_sha256, created_by
  ) values (
    v_number, v_invoice.id, p_refund_id, 'credit_note', v_refund.currency_code,
    v_amount, v_vat, left(btrim(p_reason), 500), v_snapshot,
    encode(extensions.digest(convert_to(v_snapshot::text, 'UTF8'), 'sha256'), 'hex'),
    auth.uid()
  ) returning id into v_id;
  perform identity.audit('orders.invoice.credit_note.issue', 'invoice_adjustment', v_id,
    null, v_snapshot, v_invoice.branch_id);
  return jsonb_build_object('id', v_id, 'adjustment_number', v_number, 'reused', false);
end;
$fn$;
revoke all on function public.admin_issue_refund_credit_note(uuid,numeric,text) from public, anon;
grant execute on function public.admin_issue_refund_credit_note(uuid,numeric,text) to authenticated;

create or replace function public.admin_issue_debit_note(
 p_invoice_id uuid,p_amount numeric,p_vat_amount numeric,p_reason text
)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare invoice orders.invoices%rowtype; order_row orders.orders%rowtype;
 note_id uuid; number text; snapshot jsonb;
begin
 if auth.uid() is null or not identity.is_staff() or
  not identity.has_permission('payments.refund.approve') then
  raise exception 'missing permission: payments.refund.approve' using errcode='42501'; end if;
 if nullif(btrim(coalesce(p_reason,'')),'') is null or length(btrim(p_reason))>500 then
  raise exception 'reason is required' using errcode='22023'; end if;
 select * into invoice from orders.invoices where id=p_invoice_id for update;
 if not found or invoice.invoice_type not in ('standard','simplified') or
  invoice.snapshot->>'tax_registration_status' is distinct from 'registered' or
  invoice.snapshot->>'tax_treatment' is distinct from 'standard' or
  coalesce(nullif(invoice.snapshot->>'tax_rate','')::numeric,-1)<>15 or
  invoice.currency_code is distinct from 'SAR' then
  raise exception 'unsupported_original_invoice_tax_profile' using errcode='23514'; end if;
 select * into order_row from orders.orders where id=invoice.order_id;
 if not found or not identity.can_manage_branch(invoice.branch_id) then
  raise exception 'branch out of scope' using errcode='42501'; end if;
 if invoice.invoice_type='standard' and not exists(
  select 1 from einvoice.jobs j where j.id=invoice.id and j.state='cleared' and j.cleared_xml is not null
 ) then raise exception 'standard invoice pending clearance' using errcode='23514'; end if;
 if invoice.invoice_type='simplified' and not exists(
  select 1 from einvoice.jobs j where j.id=invoice.id and j.state='reported' and j.signed_xml is not null
 ) then raise exception 'simplified invoice pending reporting' using errcode='23514'; end if;
 if p_amount is null or p_amount<=0 or p_amount<>round(p_amount,2) or
  p_vat_amount is null or p_vat_amount<0 or p_vat_amount>=p_amount or
  p_vat_amount<>round(p_vat_amount,2) or round((p_amount-p_vat_amount)*0.15,2)<>p_vat_amount then
  raise exception 'accountant_confirmed_supported_vat_amount_required' using errcode='22023'; end if;
 number:='DN-'||to_char(now(),'YYYY')||'-'||lpad(nextval('orders.adjustment_number_seq')::text,8,'0');
 snapshot:=jsonb_build_object(
  'adjustment_type','debit_note','issued_at',now(),
  'original_invoice_id',invoice.id,'original_invoice_number',invoice.invoice_number,
  'order_id',order_row.id,'order_number',order_row.order_number,
  'amount',p_amount,'vat_amount',p_vat_amount,'currency_code',invoice.currency_code,
  'reason',left(btrim(p_reason),500));
 insert into orders.invoice_adjustments(
  adjustment_number,invoice_id,adjustment_type,currency_code,amount,vat_amount,reason,snapshot,snapshot_sha256,created_by
 ) values(
  number,invoice.id,'debit_note',invoice.currency_code,p_amount,p_vat_amount,
  left(btrim(p_reason),500),snapshot,
  encode(extensions.digest(convert_to(snapshot::text,'UTF8'),'sha256'),'hex'),auth.uid()
 ) returning id into note_id;
 perform identity.audit('orders.invoice.debit_note.issue','invoice_adjustment',note_id,
  null,snapshot,invoice.branch_id);
 return jsonb_build_object('id',note_id,'adjustment_number',number,'reused',false);
end;
$fn$;
revoke all on function public.admin_issue_debit_note(uuid,numeric,numeric,text) from public,anon;
grant execute on function public.admin_issue_debit_note(uuid,numeric,numeric,text) to authenticated;
commit;
