create table orders.invoice_adjustment_documents (
 adjustment_id uuid primary key references orders.invoice_adjustments(id) on delete restrict,
 status text not null default 'pending' check(status in ('pending','generating','ready','failed')),
 object_path text,
 content_sha256 text check(content_sha256 is null or content_sha256 ~ '^[0-9a-f]{64}$'),
 content_length bigint check(content_length is null or content_length between 1 and 10485760),
 generation_attempts integer not null default 0 check(generation_attempts>=0),
 generation_started_at timestamptz,
 generated_at timestamptz,
 last_error_code text,
 updated_at timestamptz not null default now(),
 constraint invoice_adjustment_document_ready_fields check(status<>'ready' or
  (object_path is not null and content_sha256 is not null and content_length is not null and generated_at is not null))
);
alter table orders.invoice_adjustment_documents enable row level security;
revoke all on orders.invoice_adjustment_documents from public,anon,authenticated;
grant all on orders.invoice_adjustment_documents to service_role;
insert into orders.invoice_adjustment_documents(adjustment_id)
 select id from orders.invoice_adjustments on conflict(adjustment_id) do nothing;
create function orders.ensure_invoice_adjustment_document_row()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into orders.invoice_adjustment_documents(adjustment_id) values(new.id)
 on conflict(adjustment_id) do nothing;
 return new;
end $$;
revoke all on function orders.ensure_invoice_adjustment_document_row() from public,anon,authenticated;
grant execute on function orders.ensure_invoice_adjustment_document_row() to service_role;
drop trigger if exists tr_invoice_adjustment_document_row on orders.invoice_adjustments;
create trigger tr_invoice_adjustment_document_row after insert on orders.invoice_adjustments
 for each row execute function orders.ensure_invoice_adjustment_document_row();

create function einvoice.adjustment_document_context(p_adjustment_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'document_id',a.id,'adjustment_id',a.id,'document_type',a.adjustment_type,
  'invoice_id',i.id,'invoice_number',a.adjustment_number,'original_invoice_number',i.invoice_number,
  'invoice_type',i.invoice_type,'issued_at',a.issued_at,'snapshot_sha256',a.snapshot_sha256,
  'phase2_required',true,'phase2_test',u.environment<>'production','phase2_qr',j.qr,
  'document_status',coalesce(d.status,'pending'),
  'snapshot',jsonb_build_object(
   'seller',i.snapshot->'seller','buyer',i.snapshot->'buyer',
   'issued_at',a.issued_at,'currency_code',a.currency_code,
   'adjustment_type',a.adjustment_type,'adjustment_number',a.adjustment_number,
   'original_invoice_id',i.id,'original_invoice_number',i.invoice_number,
   'reason',a.reason,'subtotal',a.amount-a.vat_amount,'discount_total',0,
   'delivery_fee',0,'taxable_base',a.amount-a.vat_amount,
   'tax_rate',i.snapshot->'tax_rate','vat_amount',a.vat_amount,'grand_total',a.amount,
   'payments',i.snapshot->'payments',
   'lines',jsonb_build_array(jsonb_build_object(
    'name_ar',a.reason,'name_en',a.reason,'quantity',1,
    'unit_price',a.amount-a.vat_amount,'line_total',a.amount-a.vat_amount,'discount',0
   ))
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

create function public.invoice_adjustment_document_access(p_adjustment_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null then raise exception 'authentication required' using errcode='42501'; end if;
 select einvoice.adjustment_document_context(a.id) into result
 from orders.invoice_adjustments a join orders.invoices i on i.id=a.invoice_id
 join orders.orders o on o.id=i.order_id
 where a.id=p_adjustment_id and (o.user_id=auth.uid() or
  (identity.is_staff() and identity.has_permission('orders.read') and identity.can_manage_branch(i.branch_id)));
 if result is null then raise exception 'invoice adjustment not found' using errcode='P0002'; end if;
 return result;
end $$;
revoke all on function public.invoice_adjustment_document_access(uuid) from public,anon;
grant execute on function public.invoice_adjustment_document_access(uuid) to authenticated;

create function public.claim_invoice_adjustment_document_generation(p_adjustment_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare context jsonb; document orders.invoice_adjustment_documents%rowtype; path text;
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
  raise exception 'server only' using errcode='42501'; end if;
 context:=einvoice.adjustment_document_context(p_adjustment_id);
 if context is null then raise exception 'reported adjustment not found' using errcode='P0002'; end if;
 insert into orders.invoice_adjustment_documents(adjustment_id) values(p_adjustment_id)
 on conflict(adjustment_id) do nothing;
 select * into document from orders.invoice_adjustment_documents where adjustment_id=p_adjustment_id for update;
 path:='adjustments/'||p_adjustment_id::text||'/'||(context->>'snapshot_sha256')||'.pdf';
 if document.status='ready' and document.object_path=path then
  return jsonb_build_object('status','ready','object_path',path,
   'content_sha256',document.content_sha256,'content_length',document.content_length);
 end if;
 if document.status='generating' and document.generation_started_at>now()-interval '10 minutes' then
  return jsonb_build_object('status','generating'); end if;
 update orders.invoice_adjustment_documents set status='generating',object_path=path,
  content_sha256=null,content_length=null,generated_at=null,generation_started_at=now(),
  generation_attempts=generation_attempts+1,last_error_code=null,updated_at=now()
 where adjustment_id=p_adjustment_id;
 return jsonb_build_object('status','claimed','object_path',path)||context;
end $$;
revoke all on function public.claim_invoice_adjustment_document_generation(uuid) from public,anon,authenticated;
grant execute on function public.claim_invoice_adjustment_document_generation(uuid) to service_role;

create function public.complete_invoice_adjustment_document_generation(
 p_adjustment_id uuid,p_object_path text,p_content_sha256 text,p_content_length bigint)
returns void language plpgsql security definer set search_path='' as $$
declare context jsonb; expected text;
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
  raise exception 'server only' using errcode='42501'; end if;
 context:=einvoice.adjustment_document_context(p_adjustment_id);
 if context is null then raise exception 'reported adjustment not found' using errcode='P0002'; end if;
 expected:='adjustments/'||p_adjustment_id::text||'/'||(context->>'snapshot_sha256')||'.pdf';
 if p_object_path is distinct from expected or p_content_sha256 !~ '^[0-9a-f]{64}$'
  or p_content_length not between 1 and 10485760 then
  raise exception 'invalid invoice adjustment document metadata' using errcode='22023'; end if;
 update orders.invoice_adjustment_documents set status='ready',object_path=expected,
  content_sha256=p_content_sha256,content_length=p_content_length,generated_at=now(),
  updated_at=now(),last_error_code=null where adjustment_id=p_adjustment_id and status='generating';
 if not found then raise exception 'document generation was not claimed' using errcode='55000'; end if;
end $$;
revoke all on function public.complete_invoice_adjustment_document_generation(uuid,text,text,bigint) from public,anon,authenticated;
grant execute on function public.complete_invoice_adjustment_document_generation(uuid,text,text,bigint) to service_role;

create function public.fail_invoice_adjustment_document_generation(p_adjustment_id uuid,p_error_code text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
  raise exception 'server only' using errcode='42501'; end if;
 update orders.invoice_adjustment_documents set status='failed',
  last_error_code=left(coalesce(nullif(p_error_code,''),'generation_failed'),64),updated_at=now()
 where adjustment_id=p_adjustment_id and status='generating';
end $$;
revoke all on function public.fail_invoice_adjustment_document_generation(uuid,text) from public,anon,authenticated;
grant execute on function public.fail_invoice_adjustment_document_generation(uuid,text) to service_role;
