-- Apply only in the selected environment. No existing invoice is queued.
-- Apply only in the selected environment. No existing invoice is queued.

create schema einvoice;
revoke all on schema einvoice from public, anon, authenticated;
create role zatca_worker nologin;
create table einvoice.units(
 id uuid primary key default extensions.gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 environment text not null check(environment in ('sandbox','simulation','production')),
 common_name text not null,
 serial_number text not null,
 organization_unit text not null,
 invoice_type text not null default '1100' check(invoice_type ~ '^[01]{4}$'),
 business_activity text not null,
 is_active boolean not null default false,
 is_default boolean not null default false,
 onboarding_status text not null default 'not_started' check(onboarding_status in ('not_started','configuration_ready','compliance_pending','compliance_failed','onboarded','renewal_due','revoked')),
 compliance_status text not null default 'not_checked' check(compliance_status in ('not_checked','passed','warnings','failed')),
 certificate_expires_at timestamptz,
 last_communication_at timestamptz,
 credential_ciphertext text,
 credential_nonce text,
 credential_tag text,
 counter bigint not null default 0,
 previous_hash text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(environment,serial_number),unique(id,branch_id,environment),
 check ((counter=0)=(previous_hash is null)),
 check ((credential_ciphertext is null and credential_nonce is null and credential_tag is null) or
 (credential_ciphertext is not null and credential_nonce is not null and credential_tag is not null))
);
create unique index einvoice_one_default_unit_per_branch_environment
 on einvoice.units(branch_id,environment) where is_default;
create table einvoice.pos_device_bindings(
 id uuid primary key default extensions.gen_random_uuid(),
 unit_id uuid not null references einvoice.units(id) on delete restrict,
 branch_id uuid not null,
 environment text not null,
 device_reference text not null check(length(btrim(device_reference)) between 1 and 120),
 label text not null check(length(btrim(label)) between 1 and 120),
 created_at timestamptz not null default now(),
 foreign key(unit_id,branch_id,environment) references einvoice.units(id,branch_id,environment) on delete restrict,
 unique(branch_id,environment,device_reference)
);
create table einvoice.jobs(
 seq bigint generated always as identity unique,
 id uuid primary key,
 branch_id uuid not null references core.branches(id) on delete restrict,
 unit_id uuid not null references einvoice.units(id) on delete restrict,
 invoice_id uuid not null references orders.invoices,
 adjustment_id uuid unique references orders.invoice_adjustments,
 issued_at timestamptz not null,
 state text not null default 'pending' check(state in ('pending','sending','review','reported','cleared','rejected')),
 due timestamptz not null default now(),
 attempts int not null default 0,
 counter bigint, signed_xml text, hash text, qr text, cleared_xml text,
 response jsonb,
 unique(unit_id,counter),
 check(id=coalesce(adjustment_id,invoice_id))
);
create table einvoice.audit_events(
 id bigint generated always as identity primary key,
 branch_id uuid not null references core.branches(id) on delete restrict,
 unit_id uuid references einvoice.units(id) on delete restrict,
 job_id uuid references einvoice.jobs(id) on delete restrict,
 event_type text not null,
 prior_state text,
 next_state text,
 event_data jsonb not null default '{}'::jsonb,
 actor_id uuid,
 created_at timestamptz not null default now()
);
create table einvoice.sale_context(
 xid bigint primary key,
 branch_id uuid not null references core.branches(id) on delete restrict,
 buyer jsonb,
 device_reference text,
 check(buyer is null or jsonb_typeof(buyer)='object'),
 check(device_reference is null or length(btrim(device_reference)) between 1 and 120)
);
revoke all on einvoice.sale_context from public,anon,authenticated,service_role,zatca_worker;
create table einvoice.worker_principals(
 login_role name primary key,
 unit_id uuid not null unique references einvoice.units(id) on delete restrict,
 branch_id uuid not null references core.branches(id) on delete restrict,
 is_active boolean not null default true,
 created_at timestamptz not null default now()
);
revoke all on einvoice.worker_principals from public,anon,authenticated,service_role,zatca_worker;
create function einvoice.worker_unit_id() returns uuid language sql stable security definer set search_path='' as $$
 select p.unit_id from einvoice.worker_principals p where p.login_role=session_user::name and p.is_active
$$;
create function public.admin_zatca_bind_worker_login(p_unit_id uuid,p_login_role text)
returns void language plpgsql security definer set search_path='' as $$
declare b uuid;
begin
 select branch_id into b from einvoice.units where id=p_unit_id;
 if b is null or auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
  or not identity.can_manage_branch(b) or not einvoice.is_current_owner() then
  raise exception 'owner_settings_permission_required' using errcode='42501'; end if;
 if not exists(select 1 from pg_catalog.pg_roles r where r.rolname=p_login_role and r.rolcanlogin
   and pg_catalog.pg_has_role(r.rolname,'zatca_worker','member')) then
  raise exception 'worker_login_must_be_a_zatca_worker_member' using errcode='22023'; end if;
 insert into einvoice.worker_principals(login_role,unit_id,branch_id) values(p_login_role::name,p_unit_id,b)
 on conflict(login_role) do update set unit_id=excluded.unit_id,branch_id=excluded.branch_id,is_active=true;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data,actor_id)
 values(b,p_unit_id,'worker_login_bound','active',jsonb_build_object('database_role',p_login_role),auth.uid());
end $$;
create function einvoice.protect_job_integrity() returns trigger language plpgsql set search_path='' as $$
begin
 if new.id is distinct from old.id or new.branch_id is distinct from old.branch_id or
  new.unit_id is distinct from old.unit_id or new.invoice_id is distinct from old.invoice_id or
  new.adjustment_id is distinct from old.adjustment_id or new.issued_at is distinct from old.issued_at then
  raise exception 'issued_fiscal_document_identity_is_immutable' using errcode='23514';
 end if;
 if old.counter is not null and (new.counter is distinct from old.counter or new.signed_xml is distinct from old.signed_xml or
  new.hash is distinct from old.hash or
  (new.qr is distinct from old.qr and not (old.qr is null and new.qr is not null
   and old.cleared_xml is null and new.cleared_xml is not null))) then
  raise exception 'issued_fiscal_document_content_is_immutable' using errcode='23514';
 end if;
 if old.cleared_xml is not null and new.cleared_xml is distinct from old.cleared_xml then
  raise exception 'cleared_fiscal_document_is_immutable' using errcode='23514';
 end if;
 return new;
end $$;
create trigger protect_job_integrity before update on einvoice.jobs for each row execute function einvoice.protect_job_integrity();
create function einvoice.audit_job_state() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' then
  insert into einvoice.audit_events(branch_id,unit_id,job_id,event_type,next_state,event_data)
  values(new.branch_id,new.unit_id,new.id,'document_queued',new.state,jsonb_build_object('issued_at',new.issued_at));
 elsif new.state is distinct from old.state then
  insert into einvoice.audit_events(branch_id,unit_id,job_id,event_type,prior_state,next_state,event_data)
  values(new.branch_id,new.unit_id,new.id,'document_state_changed',old.state,new.state,
   jsonb_build_object('attempts',new.attempts,'counter',new.counter,'response',new.response));
 end if;
 return new;
end $$;
create trigger audit_job_insert after insert on einvoice.jobs for each row execute function einvoice.audit_job_state();
create trigger audit_job_state_change after update of state on einvoice.jobs for each row execute function einvoice.audit_job_state();
create function einvoice.audit_chain_advance() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.counter is distinct from old.counter or new.previous_hash is distinct from old.previous_hash then
  insert into einvoice.audit_events(branch_id,unit_id,event_type,event_data)
  values(new.branch_id,new.id,'invoice_chain_advanced',jsonb_build_object('counter',new.counter,'previous_hash',new.previous_hash));
 end if;
 return new;
end $$;
create trigger audit_unit_chain after update of counter,previous_hash on einvoice.units for each row execute function einvoice.audit_chain_advance();
alter table einvoice.units enable row level security;
alter table einvoice.jobs enable row level security;
create policy zatca_worker_unit_scope on einvoice.units for all to zatca_worker
 using(id=einvoice.worker_unit_id()) with check(id=einvoice.worker_unit_id());
create policy zatca_worker_job_scope on einvoice.jobs for all to zatca_worker
 using(unit_id=einvoice.worker_unit_id()) with check(unit_id=einvoice.worker_unit_id());
create policy zatca_worker_invoice_read on orders.invoices for select to zatca_worker
 using(exists(select 1 from einvoice.jobs j where j.invoice_id=orders.invoices.id
  and j.unit_id=einvoice.worker_unit_id()));
create policy zatca_worker_invoice_status_update on orders.invoices for update to zatca_worker
 using(exists(select 1 from einvoice.jobs j where j.invoice_id=orders.invoices.id
  and j.unit_id=einvoice.worker_unit_id()))
 with check(exists(select 1 from einvoice.jobs j where j.invoice_id=orders.invoices.id
  and j.unit_id=einvoice.worker_unit_id()));
create policy zatca_worker_adjustment_read on orders.invoice_adjustments for select to zatca_worker
 using(exists(select 1 from einvoice.jobs j where j.adjustment_id=orders.invoice_adjustments.id
  and j.unit_id=einvoice.worker_unit_id()));
create index jobs_due on einvoice.jobs(branch_id,seq) where state in ('pending','sending');
create function einvoice.enqueue() returns trigger language plpgsql security definer set search_path='' as $$
declare v orders.invoices%rowtype;
 v_unit einvoice.units%rowtype;
 v_device_reference text;
 v_active_count integer;
 adj uuid;
begin
 if tg_table_name='invoices' then
   v:=new;
 else
   adj:=new.id;
   select * into strict v from orders.invoices where id=new.invoice_id;
   select unit_id into v_unit.id from einvoice.jobs where id=v.id;
   if not found then return new; end if;
 end if;
 if v.invoice_type not in ('standard','simplified') then return new; end if;
 if exists(select 1 from einvoice.units where branch_id=v.branch_id and is_active and environment='simulation')
  and not v.test_only then
  raise exception 'simulation_environment_rejects_live_fiscal_documents' using errcode='23514';
 end if;
 if adj is not null then
  select u.* into v_unit from einvoice.units u where u.id=v_unit.id and u.is_active for update;
  if not found then raise exception 'invoice_egs_unit_inactive' using errcode='23514'; end if;
 elsif v.test_only and exists(select 1 from einvoice.units where branch_id=v.branch_id and is_active and environment='production') then
  return new;
 end if;
 if adj is null then
  select device_reference into v_device_reference from einvoice.sale_context
   where xid=txid_current() and branch_id=v.branch_id;
  if v_device_reference is not null then
   select u.* into v_unit from einvoice.pos_device_bindings d
    join einvoice.units u on u.id=d.unit_id and u.branch_id=d.branch_id and u.environment=d.environment
    where d.branch_id=v.branch_id and d.device_reference=v_device_reference and u.is_active for update of u;
   if not found then raise exception 'pos_device_not_assigned_to_active_egs_unit' using errcode='23514'; end if;
  else
   select u.* into v_unit from einvoice.units u
    where u.branch_id=v.branch_id and u.is_active and u.is_default for update;
   if not found then
    select count(*) into v_active_count from einvoice.units where branch_id=v.branch_id and is_active;
    if v_active_count=1 then
     select u.* into v_unit from einvoice.units u where u.branch_id=v.branch_id and u.is_active for update;
    elsif v_active_count>1 then
     raise exception 'egs_unit_selection_required_for_branch' using errcode='23514';
    end if;
   end if;
  end if;
 end if;
 if v_unit.id is not null then
  insert into einvoice.jobs(id,branch_id,unit_id,invoice_id,adjustment_id,issued_at)
   values(new.id,v.branch_id,v_unit.id,v.id,adj,new.issued_at);
 end if;
 return new;
end $$;
revoke all on function einvoice.enqueue() from public,anon,authenticated;
create trigger phase2_issue after insert on orders.invoices for each row execute function einvoice.enqueue();
create trigger phase2_adjust after insert on orders.invoice_adjustments for each row execute function einvoice.enqueue();
create view einvoice.alerts as
 select j.id,j.branch_id,j.unit_id,j.state as alert_type,j.attempts,j.issued_at,
  j.issued_at+interval '24 hours' as reporting_deadline
 from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id
 where j.state in ('review','rejected') or
  (j.state in ('pending','sending') and j.issued_at<now()-interval '20 hours') or
  (i.invoice_type='simplified' and j.state not in ('reported','cleared') and j.issued_at<now()-interval '20 hours')
 union all
 select u.id,u.branch_id,u.id,case when u.certificate_expires_at<=now()
  then 'certificate_expired' else 'certificate_expiring' end,0,now(),u.certificate_expires_at
 from einvoice.units u where u.certificate_expires_at is not null
  and u.certificate_expires_at<=now()+interval '30 days';
create function einvoice.worker_alert_count() returns bigint language sql stable security definer set search_path='' as $$
 select count(*) from einvoice.alerts where unit_id=einvoice.worker_unit_id()
$$;
revoke all on all tables in schema einvoice from public,anon,authenticated;
revoke all on all sequences in schema einvoice from public,anon,authenticated;
revoke all on einvoice.audit_events from service_role;
revoke all on function einvoice.audit_job_state() from public,anon,authenticated;
revoke all on function einvoice.audit_chain_advance() from public,anon,authenticated;
revoke all on function einvoice.protect_job_integrity() from public,anon,authenticated;
revoke all on function einvoice.worker_unit_id() from public,anon,authenticated,service_role;
revoke all on function einvoice.worker_alert_count() from public,anon,authenticated,service_role;
revoke all on function public.admin_zatca_bind_worker_login(uuid,text) from public,anon;
grant execute on function public.admin_zatca_bind_worker_login(uuid,text) to authenticated;
grant usage on schema core,orders,einvoice to zatca_worker;
grant execute on function einvoice.worker_unit_id() to zatca_worker;
grant execute on function einvoice.worker_alert_count() to zatca_worker;
grant select on einvoice.units,einvoice.jobs to zatca_worker;
grant update(counter,previous_hash,last_communication_at) on einvoice.units to zatca_worker;
grant update(state,due,attempts,counter,signed_xml,hash,qr,cleared_xml,response) on einvoice.jobs to zatca_worker;
grant select(snapshot,invoice_number,invoice_type,test_only,branch_id,id) on orders.invoices to zatca_worker;
grant update(zatca_status) on orders.invoices to zatca_worker;
grant select on orders.invoice_adjustments to zatca_worker;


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

alter table core.branches
 add column if not exists national_address jsonb,
 add column if not exists commercial_registration_number text,
 add column if not exists business_activity text;
create function einvoice.worker_unit_context(p_unit_id uuid,p_branch_id uuid,p_environment text)
returns table(environment text,credential_ciphertext text,credential_nonce text,credential_tag text,
 legal_name text,vat_number text,commercial_registration_number text,national_address jsonb)
language sql stable security definer set search_path='' as $$
 select u.environment,u.credential_ciphertext,u.credential_nonce,u.credential_tag,
  b.legal_name,b.vat_number,b.commercial_registration_number,b.national_address
 from einvoice.units u join core.branches b on b.id=u.branch_id
 where u.id=p_unit_id and u.branch_id=p_branch_id and u.environment=p_environment and u.is_active
  and u.id=einvoice.worker_unit_id()
$$;
create function einvoice.is_current_owner() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from identity.staff_members sm join identity.staff_roles sr on sr.staff_id=sm.id
  join identity.roles r on r.id=sr.role_id where sm.user_id=auth.uid() and sm.status='active' and r.code='owner')
$$;
create function public.admin_zatca_save_branch_profile(p_branch_id uuid,p_commercial_registration text,p_national_address jsonb,p_business_activity text)
returns void language plpgsql security definer set search_path='' as $$
declare v_field text;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write') or not identity.can_manage_branch(p_branch_id) then
  raise exception 'missing permission: settings.write' using errcode='42501';
 end if;
 if jsonb_typeof(p_national_address)<>'object' or p_national_address->>'country'<>'SA'
  or p_commercial_registration !~ '^[0-9]{10}$' or length(btrim(p_business_activity))<1
  or length(btrim(p_business_activity))>120 then raise exception 'invalid_establishment_configuration' using errcode='22023'; end if;
 foreach v_field in array array['street','district','city','buildingNumber','additionalNumber','postalCode'] loop
  if nullif(btrim(p_national_address->>v_field),'') is null then raise exception 'incomplete_national_address' using errcode='22023'; end if;
 end loop;
 if (p_national_address->>'buildingNumber') !~ '^[0-9]{4}$' or (p_national_address->>'additionalNumber') !~ '^[0-9]{4}$'
  or (p_national_address->>'postalCode') !~ '^[0-9]{5}$' then raise exception 'invalid_national_address' using errcode='22023'; end if;
 update core.branches set commercial_registration_number=btrim(p_commercial_registration),national_address=p_national_address,
  address=concat_ws(', ',btrim(p_national_address->>'street'),btrim(p_national_address->>'buildingNumber'),
   btrim(p_national_address->>'district'),btrim(p_national_address->>'city'),btrim(p_national_address->>'postalCode'),'SA'),
  business_activity=btrim(p_business_activity),updated_at=now() where id=p_branch_id;
 if not found then raise exception 'branch not found' using errcode='P0002'; end if;
 insert into einvoice.audit_events(branch_id,event_type,next_state,event_data,actor_id)
 values(p_branch_id,'branch_profile_updated','ready',jsonb_build_object('commercial_registration_number',btrim(p_commercial_registration),
  'national_address',p_national_address,'business_activity',btrim(p_business_activity)),auth.uid());
end $$;
create function public.admin_zatca_authorize_onboarding(p_unit_id uuid,p_environment text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare u einvoice.units%rowtype;
begin
 select * into u from einvoice.units where id=p_unit_id;
 if not found or auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write') or not identity.can_manage_branch(u.branch_id) then raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 if p_environment='production' then raise exception 'production_activation_blocked' using errcode='55000'; end if;
 if p_environment is distinct from u.environment or (p_environment in ('simulation','production') and not einvoice.is_current_owner()) then raise exception 'owner_authorization_required' using errcode='42501'; end if;
 if p_environment not in ('sandbox','simulation','production') then raise exception 'invalid_environment' using errcode='22023'; end if;
 return jsonb_build_object('allowed',true,'owner_authorized',einvoice.is_current_owner());
end $$;
create function public.admin_zatca_finish_onboarding(p_unit_id uuid,p_ciphertext text,p_nonce text,p_tag text,
 p_certificate_expires_at timestamptz,p_compliance_status text,p_compliance_results jsonb,p_environment text)
returns void language plpgsql security definer set search_path='' as $$
declare b uuid;
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then raise exception 'server only' using errcode='42501'; end if;
 select branch_id into strict b from einvoice.units where id=p_unit_id and environment=p_environment for update;
 if p_environment='production' then raise exception 'production_activation_blocked' using errcode='55000'; end if;
 perform pg_advisory_xact_lock(hashtextextended(b::text,0));
 if p_environment<>'sandbox' and exists(select 1 from einvoice.units where branch_id=b and environment<>p_environment and is_active) then
  raise exception 'environment_isolation_conflict' using errcode='23514'; end if;
 if p_compliance_status not in ('passed','warnings') or p_certificate_expires_at<=now()
  or jsonb_typeof(p_compliance_results)<>'array' then raise exception 'onboarding_validation_failed' using errcode='22023'; end if;
 update einvoice.units set is_default=false where branch_id=b and environment=p_environment
  and is_default and not is_active and id<>p_unit_id;
 if p_environment<>'sandbox' and not exists(select 1 from einvoice.units where branch_id=b
  and environment=p_environment and is_active and is_default) then
  update einvoice.units set is_default=true where id=p_unit_id;
 end if;
 update einvoice.units set credential_ciphertext=p_ciphertext,credential_nonce=p_nonce,credential_tag=p_tag,
 certificate_expires_at=p_certificate_expires_at,compliance_status=p_compliance_status,
 onboarding_status='onboarded',is_active=(p_environment<>'sandbox'),last_communication_at=now()
 where id=p_unit_id;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data)
 values(b,p_unit_id,'onboarding_completed','onboarded',jsonb_build_object('environment',p_environment,'compliance',p_compliance_results));
end $$;
revoke all on function einvoice.is_current_owner() from public,anon,authenticated;
revoke all on function public.admin_zatca_save_branch_profile(uuid,text,jsonb,text) from public,anon;
revoke all on function public.admin_zatca_authorize_onboarding(uuid,text) from public,anon;
revoke all on function public.admin_zatca_finish_onboarding(uuid,text,text,text,timestamptz,text,jsonb,text) from public,anon,authenticated;
grant execute on function public.admin_zatca_save_branch_profile(uuid,text,jsonb,text) to authenticated;
grant execute on function public.admin_zatca_authorize_onboarding(uuid,text) to authenticated;
grant execute on function public.admin_zatca_finish_onboarding(uuid,text,text,text,timestamptz,text,jsonb,text) to service_role;

create function public.admin_zatca_workspace(p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read') then
  raise exception 'missing permission: payments.read' using errcode='42501';
 end if;
 select jsonb_build_object('branches',coalesce(jsonb_agg(x.document order by x.name),'[]'::jsonb)) into result
 from(select b.name_en name,jsonb_build_object('id',b.id,'code',b.code,'name_ar',b.name_ar,'name_en',b.name_en,
  'active',b.is_active,'legal_name',b.legal_name,'vat_number',b.vat_number,
  'commercial_registration_number',b.commercial_registration_number,'national_address',b.national_address,
  'address',b.address,'business_activity',b.business_activity,'tax_status',br.tax_registration_status,
  'tax_rate',br.tax_rate,'units',coalesce((select jsonb_agg(jsonb_build_object('id',q.id,
   'environment',q.environment,'common_name',q.common_name,'serial_number',q.serial_number,
   'organization_unit',q.organization_unit,'invoice_type',q.invoice_type,'business_activity',q.business_activity,
   'onboarding_status',q.onboarding_status,'compliance_status',q.compliance_status,
   'certificate_expires_at',q.certificate_expires_at,'last_communication_at',q.last_communication_at,
   'counter',q.counter,'active',q.is_active,'is_default',q.is_default,
   'certificate_status',case when q.onboarding_status='revoked' then 'revoked'
    when q.certificate_expires_at is null then 'missing' when q.certificate_expires_at<=now() then 'expired'
    when q.certificate_expires_at<=now()+interval '30 days' then 'expiring' else 'valid' end,
   'device_bindings',coalesce((select jsonb_agg(jsonb_build_object('reference',d.device_reference,'label',d.label)
    order by d.label) from einvoice.pos_device_bindings d where d.unit_id=q.id),'[]'::jsonb))
   order by q.is_active desc,q.is_default desc,q.created_at desc) from einvoice.units q where q.branch_id=b.id),'[]'::jsonb),
  'unit',case when u.id is null then null else jsonb_build_object('id',u.id,
   'environment',u.environment,'common_name',u.common_name,'serial_number',u.serial_number,
   'organization_unit',u.organization_unit,'invoice_type',u.invoice_type,'business_activity',u.business_activity,
   'onboarding_status',u.onboarding_status,'compliance_status',u.compliance_status,
   'certificate_expires_at',u.certificate_expires_at,'last_communication_at',u.last_communication_at,
 'counter',u.counter,'active',u.is_active,'is_default',u.is_default,'certificate_status',case when u.onboarding_status='revoked' then 'revoked' when u.certificate_expires_at is null then 'missing'
   when u.certificate_expires_at<=now() then 'expired' when u.certificate_expires_at<=now()+interval '30 days' then 'expiring' else 'valid' end,
 'device_bindings',coalesce((select jsonb_agg(jsonb_build_object(
    'reference',d.device_reference,'label',d.label) order by d.label) from einvoice.pos_device_bindings d where d.unit_id=u.id),'[]'::jsonb)) end,
  'invoice_counts',jsonb_build_object(
   'pending',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.state in ('pending','sending')),
   'reported',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.state='reported'),
   'cleared',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.state='cleared'),
   'rejected',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.state='rejected'),
   'review',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.state='review')),
  'invoices',coalesce((select jsonb_agg(q.document order by q.issued_at desc) from (
   select jsonb_build_object('id',j.id,'number',coalesce(a.adjustment_number,i.invoice_number),
    'type',case when a.id is not null then a.adjustment_type else i.invoice_type end,
    'invoice_id',i.id,'document_id',coalesce(a.id,i.id),'document_kind',case when a.id is null then 'invoice' else 'adjustment' end,
    'adjustment_id',a.id,'job_id',j.id,'unit_id',j.unit_id,'unit_name',eu.common_name,'environment',eu.environment,
    'amount',coalesce(to_jsonb(a.amount),i.snapshot->'grand_total'),'issued_at',j.issued_at,
    'status',j.state,'attempts',j.attempts,'warnings',coalesce(j.response->'warnings','[]'::jsonb),
    'errors',coalesce(j.response->'errors','[]'::jsonb),
    'document_status',case when a.id is null then coalesce(d.status,'pending') else coalesce(ad.status,'pending') end,
    'has_signed_xml',j.signed_xml is not null,'has_cleared_xml',j.cleared_xml is not null,
    'safe_retry',j.state='review' and j.signed_xml is not null and
     (coalesce((j.response->>'httpStatus')::integer,-1) in (0,408,429) or
      coalesce((j.response->>'httpStatus')::integer,-1) between 500 and 599)) document,
    j.issued_at from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id
    left join orders.invoice_adjustments a on a.id=j.adjustment_id
    left join orders.invoice_documents d on d.invoice_id=i.id
    left join orders.invoice_adjustment_documents ad on ad.adjustment_id=a.id
    join einvoice.units eu on eu.id=j.unit_id
    where j.branch_id=b.id order by j.issued_at desc limit 50
  )q),'[]'::jsonb),
  'audit',coalesce((select jsonb_agg(jsonb_build_object('event',e.event_type,'prior',e.prior_state,
    'next',e.next_state,'at',e.created_at,'data',e.event_data) order by e.id desc)
    from(select id,event_type,prior_state,next_state,created_at,event_data from einvoice.audit_events
     where branch_id=b.id order by id desc limit 25)e),'[]'::jsonb),
  'alerts',(select count(*) from einvoice.alerts al where al.branch_id=b.id),
  'alert_details',coalesce((select jsonb_agg(jsonb_build_object('type',al.alert_type,'deadline',al.reporting_deadline,
    'job_id',al.id) order by al.reporting_deadline) from einvoice.alerts al where al.branch_id=b.id),'[]'::jsonb)) document
 from core.branches b cross join core.brands br
 left join lateral(select q.* from einvoice.units q where q.branch_id=b.id order by q.is_default desc,q.is_active desc,q.created_at desc limit 1)u on true
 where (p_branch_id is null or b.id=p_branch_id) and identity.can_manage_branch(b.id) order by b.name_en limit 100)x;
 return coalesce(result,jsonb_build_object('branches','[]'::jsonb));
end $$;

create function public.admin_zatca_register_unit(p_branch_id uuid,p_environment text,p_common_name text,
 p_serial_number text,p_organization_unit text,p_business_activity text,p_invoice_type text default '1100')
returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid; branch core.branches%rowtype; env text; make_default boolean;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
  or not identity.can_manage_branch(p_branch_id) then raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 if p_environment not in ('developer','simulation','production') then raise exception 'invalid_environment' using errcode='22023'; end if;
 if p_environment='production' then raise exception 'production_activation_blocked' using errcode='55000'; end if;
 if p_environment in ('simulation','production') and not einvoice.is_current_owner() then raise exception 'owner_authorization_required' using errcode='42501'; end if;
 select * into strict branch from core.branches where id=p_branch_id and is_active;
 if (p_environment<>'developer' and (nullif(btrim(branch.legal_name),'') is null or branch.vat_number is null or branch.vat_number !~ '^3[0-9]{13}3$'
   or branch.national_address is null or nullif(btrim(branch.commercial_registration_number),'') is null))
  or nullif(btrim(p_common_name),'') is null or nullif(btrim(p_organization_unit),'') is null
  or nullif(btrim(p_business_activity),'') is null or p_invoice_type !~ '^[01]{4}$'
  or p_serial_number !~ '^1-[^|[:cntrl:]]+\|2-[^|[:cntrl:]]+\|3-[^|[:cntrl:]]+$' then
  raise exception 'establishment_configuration_incomplete' using errcode='22023'; end if;
 env:=case when p_environment='developer' then 'sandbox' else p_environment end;
 perform pg_advisory_xact_lock(hashtextextended(p_branch_id::text,0));
 make_default:=not exists(select 1 from einvoice.units where branch_id=p_branch_id and environment=env and is_default);
 insert into einvoice.units(branch_id,environment,common_name,serial_number,organization_unit,invoice_type,business_activity,onboarding_status,is_default)
 values(p_branch_id,env,btrim(p_common_name),btrim(p_serial_number),btrim(p_organization_unit),p_invoice_type,btrim(p_business_activity),'configuration_ready',make_default)
 on conflict(environment,serial_number) do update set common_name=excluded.common_name,
  organization_unit=excluded.organization_unit,invoice_type=excluded.invoice_type,business_activity=excluded.business_activity,
  onboarding_status=case when einvoice.units.credential_ciphertext is null then 'configuration_ready' else einvoice.units.onboarding_status end
 where einvoice.units.branch_id=excluded.branch_id and (einvoice.units.credential_ciphertext is null or
  (einvoice.units.common_name=excluded.common_name and
   einvoice.units.organization_unit=excluded.organization_unit and einvoice.units.invoice_type=excluded.invoice_type and
   einvoice.units.business_activity=excluded.business_activity))
 returning id into result;
 if result is null then raise exception 'onboarded_unit_configuration_locked' using errcode='23514'; end if;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data,actor_id)
 values(p_branch_id,result,'unit_configuration_saved','configuration_ready',jsonb_build_object('environment',p_environment),auth.uid());
 return result;
end $$;

create function public.admin_zatca_bind_device(p_unit_id uuid,p_reference text,p_label text)
returns uuid language plpgsql security definer set search_path='' as $$
declare branch uuid; env text; result uuid;
begin
 select branch_id,environment into branch,env from einvoice.units where id=p_unit_id;
 if branch is null or auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write') or not identity.can_manage_branch(branch)
  or nullif(btrim(p_reference),'') is null or nullif(btrim(p_label),'') is null
  or length(p_reference)>120 or length(p_label)>120 then
  raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 insert into einvoice.pos_device_bindings(unit_id,branch_id,environment,device_reference,label)
 values(p_unit_id,branch,env,btrim(p_reference),btrim(p_label))
 on conflict(branch_id,environment,device_reference) do update set unit_id=excluded.unit_id,label=excluded.label returning id into result;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data,actor_id)
 values(branch,p_unit_id,'pos_device_bound','bound',jsonb_build_object('reference',btrim(p_reference),'label',btrim(p_label)),auth.uid());
 return result;
end $$;

create function public.admin_pos_place_table_order_for_egs(
 p_branch_id uuid,p_lines jsonb,p_fulfillment_type text,p_payment_method_id uuid,
 p_idempotency_key text,p_table_id uuid,p_note text default null,
 p_customer_id uuid default null,p_payments jsonb default null,
 p_pos_device_reference text default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null then raise exception 'authentication required' using errcode='42501'; end if;
 if p_pos_device_reference is not null and
  (length(btrim(p_pos_device_reference)) not between 1 and 120 or p_pos_device_reference ~ '[[:cntrl:]]') then
  raise exception 'invalid_pos_device_reference' using errcode='22023'; end if;
 if p_pos_device_reference is not null then
  insert into einvoice.sale_context(xid,branch_id,buyer,device_reference)
   values(txid_current(),p_branch_id,null,btrim(p_pos_device_reference))
   on conflict(xid) do update set device_reference=excluded.device_reference;
 end if;
 result:=public.admin_pos_place_table_order(p_branch_id,p_lines,p_fulfillment_type,p_payment_method_id,
  p_idempotency_key,p_table_id,p_note,p_customer_id,p_payments);
 delete from einvoice.sale_context where xid=txid_current();
 return result;
end $$;

create function public.admin_zatca_set_default_unit(p_unit_id uuid)
returns void language plpgsql security definer set search_path='' as $$
declare b uuid; env text; previous_unit uuid;
begin
 select branch_id,environment into b,env from einvoice.units where id=p_unit_id and is_active;
 if not found or auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
  or not identity.can_manage_branch(b) or not einvoice.is_current_owner() then
  raise exception 'owner_settings_permission_required' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(b::text,0));
 if not exists(select 1 from einvoice.units where id=p_unit_id and is_active) then
  raise exception 'egs_unit_inactive' using errcode='23514'; end if;
 select id into previous_unit from einvoice.units where branch_id=b and environment=env and is_default;
 update einvoice.units set is_default=(id=p_unit_id and is_active) where branch_id=b and environment=env;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data,actor_id)
 values(b,p_unit_id,'default_egs_unit_changed','default',jsonb_build_object('previous_unit_id',previous_unit),auth.uid());
end $$;

create function public.admin_zatca_deactivate_unit(p_unit_id uuid,p_reason text)
returns void language plpgsql security definer set search_path='' as $$
declare b uuid; env text;
begin
 select branch_id,environment into b,env from einvoice.units where id=p_unit_id for update;
 if not found or auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
  or not identity.can_manage_branch(b) or not einvoice.is_current_owner() then
  raise exception 'owner_settings_permission_required' using errcode='42501'; end if;
 if length(btrim(p_reason)) not between 3 and 500 then raise exception 'deactivation_reason_required' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(b::text,0));
 update einvoice.units set is_active=false,is_default=false where id=p_unit_id;
 if not exists(select 1 from einvoice.units where branch_id=b and environment=env and is_active and is_default) then
  update einvoice.units set is_default=true where id=(select id from einvoice.units
   where branch_id=b and environment=env and is_active order by created_at,id limit 1);
 end if;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,prior_state,next_state,event_data,actor_id)
 values(b,p_unit_id,'unit_deactivated','active','inactive',jsonb_build_object('reason',left(btrim(p_reason),500),'external_revocation_claimed',false),auth.uid());
end $$;

create function public.admin_zatca_mark_unit_revoked(p_unit_id uuid,p_confirmation text,p_reason text)
returns void language plpgsql security definer set search_path='' as $$
declare b uuid; env text;
begin
 select branch_id,environment into b,env from einvoice.units where id=p_unit_id for update;
 if not found or auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
  or not identity.can_manage_branch(b) or not einvoice.is_current_owner() then
  raise exception 'owner_settings_permission_required' using errcode='42501'; end if;
 if p_confirmation is distinct from 'REVOKED IN FATOORA' or length(btrim(p_reason)) not between 3 and 500 then
  raise exception 'external_revocation_confirmation_required' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(b::text,0));
 update einvoice.units set is_active=false,is_default=false,onboarding_status='revoked' where id=p_unit_id;
 if not exists(select 1 from einvoice.units where branch_id=b and environment=env and is_active and is_default) then
  update einvoice.units set is_default=true where id=(select id from einvoice.units
   where branch_id=b and environment=env and is_active order by created_at,id limit 1);
 end if;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,prior_state,next_state,event_data,actor_id)
 values(b,p_unit_id,'external_csid_revocation_recorded','onboarded','revoked',
  jsonb_build_object('environment',env,'reason',left(btrim(p_reason),500),'confirmed_in_fatoora',true),auth.uid());
end $$;

create function public.admin_zatca_retry(p_job_id uuid)
returns boolean language plpgsql security definer set search_path='' as $$
declare j einvoice.jobs%rowtype;
begin
 select * into j from einvoice.jobs where id=p_job_id for update;
 if not found or auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read') or not identity.can_manage_branch(j.branch_id) then
  raise exception 'missing permission: payments.read' using errcode='42501'; end if;
 if j.state<>'review' or j.signed_xml is null or
  coalesce((j.response->>'httpStatus')::integer,-1) not in (0,408,429) and
  coalesce((j.response->>'httpStatus')::integer,-1) not between 500 and 599 then
  raise exception 'document is not eligible for safe retry' using errcode='23514'; end if;
 update einvoice.jobs set state='pending',attempts=0,due=now() where id=p_job_id;
 return true;
end $$;

create function public.admin_zatca_document(p_job_id uuid,p_variant text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare j einvoice.jobs%rowtype;
begin
 if p_variant not in ('signed','cleared') then raise exception 'invalid_document_variant' using errcode='22023'; end if;
 select * into j from einvoice.jobs where id=p_job_id;
 if not found or auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read')
  or not identity.can_manage_branch(j.branch_id) then raise exception 'missing permission: payments.read' using errcode='42501'; end if;
 if p_variant='cleared' and j.cleared_xml is null then raise exception 'cleared_xml_unavailable' using errcode='P0002'; end if;
 if p_variant='signed' and j.signed_xml is null then raise exception 'signed_xml_unavailable' using errcode='P0002'; end if;
 return jsonb_build_object('job_id',j.id,'invoice_id',j.invoice_id,'adjustment_id',j.adjustment_id,
  'variant',p_variant,'status',j.state,'hash',j.hash,'xml',case when p_variant='cleared' then j.cleared_xml else j.signed_xml end);
end $$;

create function public.admin_zatca_onboarding_context(p_unit_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then raise exception 'server only' using errcode='42501'; end if;
 return (select jsonb_build_object('unit',jsonb_build_object('id',u.id,'branch_id',u.branch_id,
  'environment',u.environment,'common_name',u.common_name,'serial_number',u.serial_number,
  'organization_unit',u.organization_unit,'invoice_type',u.invoice_type,'business_activity',u.business_activity,
  'credential_ciphertext',u.credential_ciphertext,'credential_nonce',u.credential_nonce,'credential_tag',u.credential_tag),
  'seller',jsonb_build_object('name',b.legal_name,'vatNumber',b.vat_number,
   'crNumber',b.commercial_registration_number,'address',b.national_address))
  from einvoice.units u join core.branches b on b.id=u.branch_id where u.id=p_unit_id);
end $$;

revoke all on function public.admin_zatca_workspace(uuid) from public,anon;
revoke all on function public.admin_zatca_register_unit(uuid,text,text,text,text,text,text) from public,anon;
revoke all on function public.admin_zatca_bind_device(uuid,text,text) from public,anon;
revoke all on function public.admin_pos_place_table_order_for_egs(uuid,jsonb,text,uuid,text,uuid,text,uuid,jsonb,text) from public,anon;
revoke all on function public.admin_zatca_set_default_unit(uuid) from public,anon;
revoke all on function public.admin_zatca_deactivate_unit(uuid,text) from public,anon;
revoke all on function public.admin_zatca_mark_unit_revoked(uuid,text,text) from public,anon;
revoke all on function public.admin_zatca_retry(uuid) from public,anon;
revoke all on function public.admin_zatca_document(uuid,text) from public,anon;
revoke all on function public.admin_zatca_onboarding_context(uuid) from public,anon,authenticated;
grant execute on function public.admin_zatca_workspace(uuid) to authenticated;
grant execute on function public.admin_zatca_register_unit(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.admin_zatca_bind_device(uuid,text,text) to authenticated;
grant execute on function public.admin_pos_place_table_order_for_egs(uuid,jsonb,text,uuid,text,uuid,text,uuid,jsonb,text) to authenticated;
grant execute on function public.admin_zatca_set_default_unit(uuid) to authenticated;
grant execute on function public.admin_zatca_deactivate_unit(uuid,text) to authenticated;
grant execute on function public.admin_zatca_mark_unit_revoked(uuid,text,text) to authenticated;
grant execute on function public.admin_zatca_retry(uuid) to authenticated;
grant execute on function public.admin_zatca_document(uuid,text) to authenticated;
grant execute on function public.admin_zatca_onboarding_context(uuid) to service_role;
revoke all on function einvoice.worker_unit_context(uuid,uuid,text) from public,anon,authenticated,service_role;
grant execute on function einvoice.worker_unit_context(uuid,uuid,text) to zatca_worker;

grant usage on schema einvoice to service_role;



