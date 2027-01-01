-- Allocate partial/full credit notes from the immutable original mixed tax
-- breakdown. Every cent follows a deterministic cumulative allocation.
begin;

create or replace function einvoice.allocate_adjustment_tax(
  p_amount numeric,
  p_original_breakdown jsonb
)
returns jsonb
language plpgsql
immutable
security definer
set search_path=''
as $fn$
declare
  result jsonb;
  source jsonb;
  lines jsonb := '[]'::jsonb;
  total_weight bigint;
  running_weight bigint := 0;
  amount_cents bigint := round(p_amount*100)::bigint;
  previous_target bigint := 0;
  target_cents bigint;
  allocated_cents bigint;
  taxable_cents bigint;
  vat_cents bigint;
  calculated_cents bigint := 0;
  rounding_delta bigint;
begin
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount,2)
     or p_original_breakdown is null then
    raise exception 'invalid_adjustment_tax_input' using errcode='22023';
  end if;
  if jsonb_typeof(p_original_breakdown) is distinct from 'array' then
    raise exception 'invalid_adjustment_tax_input' using errcode='22023';
  end if;
  if jsonb_array_length(p_original_breakdown)=0 then
    raise exception 'invalid_adjustment_tax_input' using errcode='22023';
  end if;
  if exists(
    select 1 from jsonb_array_elements(p_original_breakdown) g(value)
    where coalesce(g.value->>'category_code','') not in ('S','Z','E','O')
       -- jsonb_build_object can preserve numeric scale as trailing zeroes
       -- (for example 115.0000000000000000). Accept those while rejecting
       -- any value with meaningful precision beyond two decimal places.
       or coalesce(g.value->>'rate','') !~ '^[0-9]+(\.[0-9]{1,2}0*)?$'
       or coalesce(g.value->>'gross_total','') !~ '^[0-9]+(\.[0-9]{1,2}0*)?$'
       or (g.value->>'gross_total')::numeric <= 0
       or ((g.value->>'category_code')='S' and (g.value->>'rate')::numeric <= 0)
       or ((g.value->>'category_code')<>'S' and (g.value->>'rate')::numeric <> 0)
       or ((g.value->>'category_code')<>'S' and
           (nullif(g.value->>'reason_code','') is null or nullif(g.value->>'reason_text','') is null))
  ) then raise exception 'invalid_original_tax_breakdown' using errcode='23514'; end if;

  select sum(round((value->>'gross_total')::numeric*100))::bigint
    into total_weight from jsonb_array_elements(p_original_breakdown);
  if total_weight is null or total_weight<=0 then
    raise exception 'invalid_original_tax_breakdown' using errcode='23514';
  end if;
  for source in
    select value from jsonb_array_elements(p_original_breakdown) with ordinality x(value,ordinality)
    order by ordinality
  loop
    running_weight:=running_weight+round((source->>'gross_total')::numeric*100)::bigint;
    target_cents:=round(amount_cents::numeric*running_weight/total_weight)::bigint;
    allocated_cents:=target_cents-previous_target;
    previous_target:=target_cents;
    if source->>'category_code'='S' then
      taxable_cents:=round(allocated_cents*100/(100+(source->>'rate')::numeric))::bigint;
      vat_cents:=round(taxable_cents*(source->>'rate')::numeric/100)::bigint;
    else
      taxable_cents:=allocated_cents;
      vat_cents:=0;
    end if;
    calculated_cents:=calculated_cents+taxable_cents+vat_cents;
    lines:=lines||jsonb_build_array(jsonb_build_object(
      'category_code',source->>'category_code','rate',(source->>'rate')::numeric,
      'reason_code',source->'reason_code','reason_text',source->'reason_text',
      'taxable_base',taxable_cents/100.0,'vat_amount',vat_cents/100.0,
      'gross_total',allocated_cents/100.0));
  end loop;
  rounding_delta:=amount_cents-calculated_cents;
  select jsonb_build_object(
    'currency_code','SAR','taxable_base',sum((value->>'taxable_base')::numeric),
    'vat_amount',sum((value->>'vat_amount')::numeric),
    'rounding_amount',rounding_delta/100.0,
    'grand_total',sum((value->>'gross_total')::numeric),'breakdown',jsonb_agg(value order by ordinality))
    into result from jsonb_array_elements(lines) with ordinality x(value,ordinality);
  return result;
end;
$fn$;
revoke all on function einvoice.allocate_adjustment_tax(numeric,jsonb) from public,anon,authenticated,service_role;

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
  v_breakdown jsonb;
  v_original_breakdown jsonb;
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
  select * into v_refund from payments.payment_refunds where id=p_refund_id for update;
  if not found or v_refund.status <> 'succeeded' then
    raise exception 'only a successful refund can be linked to a credit note' using errcode = '23514';
  end if;
  select * into v_invoice from orders.invoices where order_id=v_refund.order_id for update;
  if not found or v_invoice.invoice_type not in ('simplified','standard')
     or v_invoice.snapshot->>'tax_registration_status' is distinct from 'registered'
     or v_invoice.snapshot->>'tax_treatment' is distinct from 'standard'
     or v_invoice.currency_code is distinct from 'SAR' then
    raise exception 'refund_has_no_supported_zatca_tax_invoice' using errcode = '23514';
  end if;
  select * into v_order from orders.orders where id=v_refund.order_id;
  if not identity.can_manage_branch(v_invoice.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  select id,adjustment_number into v_id,v_number
    from orders.invoice_adjustments where payment_refund_id=p_refund_id;
  if found then return jsonb_build_object('id',v_id,'adjustment_number',v_number,'reused',true); end if;
  if v_invoice.invoice_type='standard' and not exists(
    select 1 from einvoice.jobs j where j.id=v_invoice.id and j.state='cleared' and j.cleared_xml is not null
  ) then raise exception 'standard invoice pending clearance' using errcode='23514'; end if;
  if v_invoice.invoice_type='simplified' and not exists(
    select 1 from einvoice.jobs j where j.id=v_invoice.id and j.state='reported' and j.signed_xml is not null
  ) then raise exception 'simplified invoice pending reporting' using errcode='23514'; end if;
  v_amount:=v_refund.confirmed_amount;
  if v_amount is null or v_amount<=0 or v_refund.currency_code is distinct from v_invoice.currency_code then
    raise exception 'invalid refund amount or currency' using errcode='23514';
  end if;
  v_original_breakdown:=v_invoice.snapshot->'tax_breakdown'->'breakdown';
  if jsonb_typeof(v_original_breakdown) is distinct from 'array' then
    v_original_breakdown:=jsonb_build_array(jsonb_build_object(
      'category_code','S','rate',coalesce(nullif(v_invoice.snapshot->>'tax_rate','')::numeric,15),
      'reason_code',null,'reason_text',null,
      'taxable_base',coalesce(nullif(v_invoice.snapshot->>'taxable_base','')::numeric,0),
      'vat_amount',coalesce(nullif(v_invoice.snapshot->>'vat_amount','')::numeric,0),
      'gross_total',v_invoice.snapshot->>'grand_total'));
  end if;
  v_breakdown:=einvoice.allocate_adjustment_tax(v_amount,v_original_breakdown);
  v_vat:=(v_breakdown->>'vat_amount')::numeric;
  if p_vat_amount is null or p_vat_amount<0 or p_vat_amount>=v_amount
     or p_vat_amount<>round(p_vat_amount,2) or p_vat_amount<>v_vat then
    raise exception 'accountant_confirmed_mixed_tax_adjustment_amount_required' using errcode='22023';
  end if;
  select coalesce(sum(amount),0),coalesce(sum(vat_amount),0)
    into v_prior_credit_amount,v_prior_credit_vat
    from orders.invoice_adjustments where invoice_id=v_invoice.id and adjustment_type='credit_note';
  if v_prior_credit_amount+v_amount>(v_invoice.snapshot->>'grand_total')::numeric
     or v_prior_credit_vat+v_vat>coalesce((v_invoice.snapshot->>'vat_amount')::numeric,0) then
    raise exception 'credit notes would exceed the original invoice totals' using errcode='23514';
  end if;
  v_number:='CN-'||to_char(now(),'YYYY')||'-'||lpad(nextval('orders.adjustment_number_seq')::text,8,'0');
  v_snapshot:=jsonb_build_object(
    'adjustment_type','credit_note','issued_at',now(),'original_invoice_id',v_invoice.id,
    'original_invoice_number',v_invoice.invoice_number,'refund_id',v_refund.id,
    'order_id',v_order.id,'order_number',v_order.order_number,'amount',v_amount,
    'vat_amount',v_vat,'tax_breakdown',v_breakdown,
    'rounding_amount',(v_breakdown->>'rounding_amount')::numeric,
    'currency_code',v_refund.currency_code,
    'reason',left(btrim(p_reason),500));
  insert into orders.invoice_adjustments(
    adjustment_number,invoice_id,payment_refund_id,adjustment_type,currency_code,
    amount,vat_amount,reason,snapshot,snapshot_sha256,created_by
  ) values(v_number,v_invoice.id,p_refund_id,'credit_note',v_refund.currency_code,
    v_amount,v_vat,left(btrim(p_reason),500),v_snapshot,
    encode(extensions.digest(convert_to(v_snapshot::text,'UTF8'),'sha256'),'hex'),auth.uid())
    returning id into v_id;
  perform identity.audit('orders.invoice.credit_note.issue','invoice_adjustment',v_id,null,v_snapshot,v_invoice.branch_id);
  return jsonb_build_object('id',v_id,'adjustment_number',v_number,'reused',false);
end;
$fn$;
revoke all on function public.admin_issue_refund_credit_note(uuid,numeric,text) from public,anon;
grant execute on function public.admin_issue_refund_credit_note(uuid,numeric,text) to authenticated;

create or replace function einvoice.adjustment_document_context(p_adjustment_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'document_id',a.id,'adjustment_id',a.id,'document_type',a.adjustment_type,
  'invoice_id',i.id,'invoice_number',a.adjustment_number,'original_invoice_number',i.invoice_number,
  'invoice_type',i.invoice_type,'issued_at',a.issued_at,'snapshot_sha256',a.snapshot_sha256,
  'phase2_required',true,'phase2_test',u.environment<>'production','phase2_qr',j.qr,
  'document_status',coalesce(d.status,'pending'),
  'snapshot',jsonb_build_object(
   'seller',i.snapshot->'seller','buyer',i.snapshot->'buyer','issued_at',a.issued_at,
   'currency_code',a.currency_code,'adjustment_type',a.adjustment_type,
   'adjustment_number',a.adjustment_number,'original_invoice_id',i.id,
   'original_invoice_number',i.invoice_number,'reason',a.reason,
   'subtotal',coalesce(nullif(a.snapshot#>>'{tax_breakdown,taxable_base}','')::numeric,a.amount-a.vat_amount),
   'discount_total',0,'delivery_fee',0,
   'taxable_base',coalesce(nullif(a.snapshot#>>'{tax_breakdown,taxable_base}','')::numeric,a.amount-a.vat_amount),
   'tax_rate',i.snapshot->'tax_rate',
   'tax_included',i.snapshot->'tax_included','vat_amount',a.vat_amount,
   'rounding_amount',coalesce(nullif(a.snapshot->>'rounding_amount','')::numeric,0),
   'tax_total',i.snapshot->'tax_total','grand_total',a.amount,
   'tax_breakdown',a.snapshot->'tax_breakdown','payments',i.snapshot->'payments',
   'lines',coalesce((select jsonb_agg(jsonb_build_object(
     'name_ar',a.reason,'name_en',a.reason,'quantity',1,
       'unit_price',g.value->'taxable_base','line_total',g.value->'gross_total',
     'discount',0,'tax_snapshot',g.value) order by g.ordinality)
     from jsonb_array_elements(a.snapshot->'tax_breakdown'->'breakdown') with ordinality g(value,ordinality)),
     jsonb_build_array(jsonb_build_object('name_ar',a.reason,'name_en',a.reason,
       'quantity',1,'unit_price',a.amount-a.vat_amount,'line_total',a.amount,'discount',0)))
  )
 )
 from orders.invoice_adjustments a
 join orders.invoices i on i.id=a.invoice_id
 join einvoice.jobs j on j.adjustment_id=a.id
 join einvoice.units u on u.id=j.unit_id
 left join orders.invoice_adjustment_documents d on d.adjustment_id=a.id
 where a.id=p_adjustment_id
  and ((i.invoice_type='standard' and j.state='cleared' and j.cleared_xml is not null and j.qr is not null)
    or (i.invoice_type='simplified' and j.state='reported' and j.signed_xml is not null and j.qr is not null))
$$;
revoke all on function einvoice.adjustment_document_context(uuid) from public,anon,authenticated,service_role;

commit;
