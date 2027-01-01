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


