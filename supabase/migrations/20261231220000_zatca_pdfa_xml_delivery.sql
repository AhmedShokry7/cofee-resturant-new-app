begin;

-- Expose only the XML selected for the already-authorized immutable document:
-- cleared XML for standard invoices, signed XML for reported simplified ones.
create or replace function public.invoice_document_access(p_invoice_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'invoice_id', i.id,
    'invoice_number', i.invoice_number,
    'invoice_type', i.invoice_type,
    'status', i.status,
    'test_only', i.test_only,
    'test_run_id', i.test_run_id,
    'issued_at', i.issued_at,
    'currency_code', i.currency_code,
    'snapshot', i.snapshot,
    'snapshot_sha256', i.snapshot_sha256,
    'phase2_required', j.id is not null or i.invoice_type = 'standard',
    'phase2_test', exists (
      select 1 from einvoice.units u
      where u.branch_id = j.branch_id and u.environment <> 'production'
    ),
    'phase2_qr', case
      when i.invoice_type <> 'standard'
        or (j.state = 'cleared' and j.cleared_xml is not null)
      then j.qr end,
    'phase2_xml', case
      when i.invoice_type = 'standard'
        and j.state = 'cleared'
        and j.cleared_xml is not null then j.cleared_xml
      when i.invoice_type = 'simplified'
        and j.state = 'reported'
        and j.signed_xml is not null then j.signed_xml
      else null end,
    'document_status', coalesce(d.status, 'pending')
  ) into v_result
  from orders.invoices i
  join orders.orders o on o.id = i.order_id
  left join einvoice.jobs j on j.id = i.id
  left join orders.invoice_documents d on d.invoice_id = i.id
  where i.id = p_invoice_id
    and i.status = 'issued'
    and (i.invoice_type <> 'standard' or
      (j.state = 'cleared' and j.cleared_xml is not null and j.qr is not null))
    and (o.user_id = auth.uid() or (
      identity.is_staff()
      and identity.has_permission('orders.read')
      and identity.can_manage_branch(i.branch_id)
    ));
  if v_result is null then
    raise exception 'invoice not found' using errcode = 'P0002';
  end if;
  return v_result;
end;
$fn$;
revoke all on function public.invoice_document_access(uuid) from public, anon;
grant execute on function public.invoice_document_access(uuid) to authenticated;

create or replace function einvoice.adjustment_document_context(p_adjustment_id uuid)
returns jsonb language sql stable security definer set search_path = '' as $fn$
  select jsonb_build_object(
    'document_id', a.id,
    'adjustment_id', a.id,
    'document_type', a.adjustment_type,
    'invoice_id', i.id,
    'invoice_number', a.adjustment_number,
    'original_invoice_number', i.invoice_number,
    'invoice_type', i.invoice_type,
    'issued_at', a.issued_at,
    'snapshot_sha256', a.snapshot_sha256,
    'phase2_required', true,
    'phase2_test', u.environment <> 'production',
    'phase2_qr', j.qr,
    'phase2_xml', case when i.invoice_type = 'standard'
      then j.cleared_xml else j.signed_xml end,
    'document_status', coalesce(d.status, 'pending'),
    'snapshot', jsonb_build_object(
      'seller', i.snapshot->'seller',
      'buyer', i.snapshot->'buyer',
      'issued_at', a.issued_at,
      'currency_code', a.currency_code,
      'adjustment_type', a.adjustment_type,
      'adjustment_number', a.adjustment_number,
      'original_invoice_id', i.id,
      'original_invoice_number', i.invoice_number,
      'reason', a.reason,
      'subtotal', a.amount - a.vat_amount,
      'discount_total', 0,
      'delivery_fee', 0,
      'taxable_base', a.amount - a.vat_amount,
      'tax_rate', i.snapshot->'tax_rate',
      'vat_amount', a.vat_amount,
      'grand_total', a.amount,
      'payments', i.snapshot->'payments',
      'lines', jsonb_build_array(jsonb_build_object(
        'name_ar', a.reason,
        'name_en', a.reason,
        'quantity', 1,
        'unit_price', a.amount - a.vat_amount,
        'line_total', a.amount - a.vat_amount,
        'discount', 0
      ))
    )
  )
  from orders.invoice_adjustments a
  join orders.invoices i on i.id = a.invoice_id
  join einvoice.jobs j on j.adjustment_id = a.id
  join einvoice.units u on u.id = j.unit_id
  left join orders.invoice_adjustment_documents d on d.adjustment_id = a.id
  where a.id = p_adjustment_id
    and ((i.invoice_type = 'standard' and j.state = 'cleared'
      and j.cleared_xml is not null and j.qr is not null)
      or (i.invoice_type = 'simplified' and j.state = 'reported'
        and j.signed_xml is not null and j.qr is not null));
$fn$;
revoke all on function einvoice.adjustment_document_context(uuid)
  from public, anon, authenticated, service_role;

-- Version the PDF object paths so existing ordinary PDF archives stay
-- immutable while every regenerated document moves to the PDF/A-3 renderer.
create or replace function public.claim_invoice_document_generation(p_invoice_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_invoice orders.invoices%rowtype;
  v_doc orders.invoice_documents%rowtype;
  v_path text;
begin
  select * into v_invoice from orders.invoices
    where id = p_invoice_id and status = 'issued';
  if not found then
    raise exception 'issued invoice not found' using errcode = 'P0002';
  end if;
  insert into orders.invoice_documents(invoice_id) values (p_invoice_id)
    on conflict(invoice_id) do nothing;
  select * into v_doc from orders.invoice_documents
    where invoice_id = p_invoice_id for update;
  v_path := 'invoices/' || v_invoice.id::text || '/' ||
    v_invoice.snapshot_sha256 || '-pdfa3.pdf';
  if v_doc.status = 'ready' and v_doc.object_path = v_path then
    return jsonb_build_object('status','ready','object_path',v_path,
      'content_sha256',v_doc.content_sha256,'content_length',v_doc.content_length);
  end if;
  if v_doc.status = 'generating'
     and v_doc.generation_started_at > now() - interval '10 minutes' then
    return jsonb_build_object('status','generating');
  end if;
  update orders.invoice_documents set status = 'generating', object_path = v_path,
    content_sha256 = null, content_length = null, generated_at = null,
    generation_started_at = now(), generation_attempts = generation_attempts + 1,
    last_error_code = null, updated_at = now()
   where invoice_id = p_invoice_id;
  return jsonb_build_object('status','claimed','object_path',v_path,
    'invoice_id',v_invoice.id,'invoice_number',v_invoice.invoice_number,
    'snapshot',v_invoice.snapshot,'snapshot_sha256',v_invoice.snapshot_sha256);
end;
$fn$;
revoke all on function public.claim_invoice_document_generation(uuid)
  from public, anon, authenticated;
grant execute on function public.claim_invoice_document_generation(uuid)
  to service_role;

create or replace function public.complete_invoice_document_generation(
  p_invoice_id uuid,p_object_path text,p_content_sha256 text,p_content_length bigint
)
returns void language plpgsql security definer set search_path = '' as $fn$
declare v_invoice orders.invoices%rowtype; v_expected text;
begin
  select * into v_invoice from orders.invoices
    where id = p_invoice_id and status = 'issued';
  if not found then
    raise exception 'issued invoice not found' using errcode = 'P0002';
  end if;
  v_expected := 'invoices/' || v_invoice.id::text || '/' ||
    v_invoice.snapshot_sha256 || '-pdfa3.pdf';
  if p_object_path is distinct from v_expected
     or p_content_sha256 !~ '^[0-9a-f]{64}$'
     or p_content_length not between 1 and 10485760 then
    raise exception 'invalid invoice document metadata' using errcode = '22023';
  end if;
  update orders.invoice_documents set status = 'ready', object_path = v_expected,
    content_sha256 = p_content_sha256, content_length = p_content_length,
    generated_at = now(), updated_at = now(), last_error_code = null
   where invoice_id = p_invoice_id and status = 'generating';
  if not found then
    raise exception 'document generation was not claimed' using errcode = '55000';
  end if;
end;
$fn$;
revoke all on function public.complete_invoice_document_generation(uuid,text,text,bigint)
  from public, anon, authenticated;
grant execute on function public.complete_invoice_document_generation(uuid,text,text,bigint)
  to service_role;

create or replace function public.claim_invoice_adjustment_document_generation(
  p_adjustment_id uuid
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  context jsonb;
  document orders.invoice_adjustment_documents%rowtype;
  path text;
begin
  if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
    raise exception 'server only' using errcode = '42501';
  end if;
  context := einvoice.adjustment_document_context(p_adjustment_id);
  if context is null then
    raise exception 'reported adjustment not found' using errcode = 'P0002';
  end if;
  insert into orders.invoice_adjustment_documents(adjustment_id)
    values(p_adjustment_id) on conflict(adjustment_id) do nothing;
  select * into document from orders.invoice_adjustment_documents
    where adjustment_id = p_adjustment_id for update;
  path := 'adjustments/' || p_adjustment_id::text || '/' ||
    (context->>'snapshot_sha256') || '-pdfa3.pdf';
  if document.status = 'ready' and document.object_path = path then
    return jsonb_build_object('status','ready','object_path',path,
      'content_sha256',document.content_sha256,
      'content_length',document.content_length);
  end if;
  if document.status = 'generating'
     and document.generation_started_at > now() - interval '10 minutes' then
    return jsonb_build_object('status','generating');
  end if;
  update orders.invoice_adjustment_documents set status = 'generating',
    object_path = path, content_sha256 = null, content_length = null,
    generated_at = null, generation_started_at = now(),
    generation_attempts = generation_attempts + 1, last_error_code = null,
    updated_at = now()
   where adjustment_id = p_adjustment_id;
  return jsonb_build_object('status','claimed','object_path',path) || context;
end;
$fn$;
revoke all on function public.claim_invoice_adjustment_document_generation(uuid)
  from public, anon, authenticated;
grant execute on function public.claim_invoice_adjustment_document_generation(uuid)
  to service_role;

create or replace function public.complete_invoice_adjustment_document_generation(
  p_adjustment_id uuid,p_object_path text,p_content_sha256 text,p_content_length bigint
)
returns void language plpgsql security definer set search_path = '' as $fn$
declare context jsonb; expected text;
begin
  if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
    raise exception 'server only' using errcode = '42501';
  end if;
  context := einvoice.adjustment_document_context(p_adjustment_id);
  if context is null then
    raise exception 'reported adjustment not found' using errcode = 'P0002';
  end if;
  expected := 'adjustments/' || p_adjustment_id::text || '/' ||
    (context->>'snapshot_sha256') || '-pdfa3.pdf';
  if p_object_path is distinct from expected
     or p_content_sha256 !~ '^[0-9a-f]{64}$'
     or p_content_length not between 1 and 10485760 then
    raise exception 'invalid invoice adjustment document metadata'
      using errcode = '22023';
  end if;
  update orders.invoice_adjustment_documents set status = 'ready',
    object_path = expected, content_sha256 = p_content_sha256,
    content_length = p_content_length, generated_at = now(),
    updated_at = now(), last_error_code = null
   where adjustment_id = p_adjustment_id and status = 'generating';
  if not found then
    raise exception 'document generation was not claimed' using errcode = '55000';
  end if;
end;
$fn$;
revoke all on function public.complete_invoice_adjustment_document_generation(uuid,text,text,bigint)
  from public, anon, authenticated;
grant execute on function public.complete_invoice_adjustment_document_generation(uuid,text,text,bigint)
  to service_role;

commit;
