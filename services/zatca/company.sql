begin;
-- Only the scoped RPC can create a transaction-bound buyer. Never trust a caller-set GUC.
create function einvoice.apply_buyer() returns trigger language plpgsql security definer set search_path='' as $$
declare b jsonb;
begin
 select buyer into b from einvoice.sale_context where xid=txid_current() and branch_id=new.branch_id;
 if not found or b is null then return new; end if;
 if new.invoice_type<>'simplified' or new.test_only or new.currency_code<>'SAR'
    or new.snapshot->>'tax_treatment' is distinct from 'standard'
    or (new.snapshot->>'tax_rate')::numeric is distinct from 15
    or new.snapshot->'seller'->>'vat_number'=b->>'vatNumber' then
   raise exception 'unsupported_company_invoice' using errcode='23514';
 end if;
 new.invoice_type:='standard';
 new.snapshot:=new.snapshot||jsonb_build_object('invoice_type','standard','buyer',b);
 new.snapshot_sha256:=encode(extensions.digest(convert_to(new.snapshot::text,'UTF8'),'sha256'),'hex');
 return new;
end $$;
revoke all on function einvoice.apply_buyer() from public,anon,authenticated;
create trigger zz_company_snapshot before insert on orders.invoices for each row execute function einvoice.apply_buyer();

create function public.pos_company_sale(
 p_branch_id uuid,p_lines jsonb,p_fulfillment_type text,p_payment_method_id uuid,
 p_idempotency_key text,p_table_id uuid,p_buyer jsonb,p_note text default null,
 p_customer_id uuid default null,p_payments jsonb default null,p_pos_device_reference text default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v jsonb;
 b jsonb;
 a jsonb:=p_buyer->'address';
 item jsonb;
begin
 if auth.uid() is null or (identity.is_staff() and identity.has_permission('pos.manage')
   and identity.can_manage_branch(p_branch_id)) is not true then
   raise exception 'permission denied' using errcode='42501';
 end if;
 if not exists(select 1 from einvoice.units where branch_id=p_branch_id and is_active and environment='production') then
   raise exception 'phase2_unit_missing' using errcode='23514';
 end if;
 if p_pos_device_reference is not null and
   (length(btrim(p_pos_device_reference)) not between 1 and 120 or p_pos_device_reference ~ '[[:cntrl:]]') then
  raise exception 'invalid_pos_device_reference' using errcode='22023';
 end if;
 foreach item in array array[p_buyer->'name',p_buyer->'vatNumber',a->'street',a->'district',a->'city',a->'buildingNumber',a->'postalCode',a->'additionalNumber'] loop
  if jsonb_typeof(item) is distinct from 'string' or length(btrim(item#>>'{}')) not between 1 and 127
    or item#>>'{}' ~ '[[:cntrl:]]' then raise exception 'invalid_company_buyer' using errcode='22023'; end if;
 end loop;
 if p_buyer->>'vatNumber' !~ '^3[0-9]{13}3$' or a->>'country' is distinct from 'SA'
    or a->>'buildingNumber' !~ '^[0-9]{4}$' or a->>'additionalNumber' !~ '^[0-9]{4}$'
    or a->>'postalCode' !~ '^[0-9]{5}$' then raise exception 'invalid_company_buyer' using errcode='22023'; end if;
 b:=jsonb_build_object('name',btrim(p_buyer->>'name'),'vatNumber',p_buyer->>'vatNumber',
 'address',jsonb_build_object('street',btrim(a->>'street'),'district',btrim(a->>'district'),
 'city',btrim(a->>'city'),'buildingNumber',a->>'buildingNumber','additionalNumber',a->>'additionalNumber',
 'postalCode',a->>'postalCode','country','SA'));
 insert into einvoice.sale_context(xid,branch_id,buyer,device_reference)
 values(txid_current(),p_branch_id,b,nullif(btrim(p_pos_device_reference),''))
 on conflict(xid) do update set buyer=excluded.buyer,
  device_reference=coalesce(excluded.device_reference,einvoice.sale_context.device_reference);
 v:=public.admin_pos_place_table_order(p_branch_id,p_lines,p_fulfillment_type,p_payment_method_id,
    p_idempotency_key,p_table_id,p_note,p_customer_id,p_payments);
 delete from einvoice.sale_context where xid=txid_current();
 if not exists(select 1 from orders.invoices i join einvoice.jobs j on j.id=i.id
   where i.branch_id=p_branch_id and i.id=(v->>'phase2_invoice_id')::uuid and i.order_id=(v->>'order_id')::uuid
   and i.invoice_type='standard' and i.snapshot->'buyer'=b) then
   raise exception 'company_invoice_conflict' using errcode='23514';
 end if;
 return v||jsonb_build_object('company_buyer',b);
end $$;
revoke all on function public.pos_company_sale(uuid,jsonb,text,uuid,text,uuid,jsonb,text,uuid,jsonb,text) from public,anon;
grant execute on function public.pos_company_sale(uuid,jsonb,text,uuid,text,uuid,jsonb,text,uuid,jsonb,text) to authenticated;
create or replace function public.my_order_invoice(p_order_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select jsonb_build_object(
    'invoice_id', i.id, 'invoice_number', i.invoice_number,
    'invoice_type', i.invoice_type, 'status', i.status,
    'test_only', i.test_only, 'test_run_id', i.test_run_id,
    'issued_at', i.issued_at, 'currency_code', i.currency_code,
    'snapshot', i.snapshot, 'document_status', coalesce(d.status,'pending'),
    'document_url', null
  ) into v_result
    from orders.invoices i join orders.orders o on o.id=i.order_id
    left join orders.invoice_documents d on d.invoice_id=i.id
   where o.id=p_order_id and o.user_id=auth.uid()
     and (i.invoice_type<>'standard' or exists(select 1 from einvoice.jobs j
       where j.id=i.id and j.state='cleared' and j.cleared_xml is not null and j.qr is not null));
  return v_result;
end;
$fn$;
revoke all on function public.my_order_invoice(uuid) from public,anon;
grant execute on function public.my_order_invoice(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
