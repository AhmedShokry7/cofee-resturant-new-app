alter table core.branches
  add column if not exists commercial_registration_number text,
  add column if not exists business_activity text;
create table if not exists einvoice.audit_events(
 id bigint generated always as identity primary key,
 branch_id uuid not null references core.branches(id) on delete restrict,
 unit_id uuid references einvoice.units(id) on delete restrict,
 document_id uuid,
 event_type text not null,
 prior_state text,
 next_state text,
 event_data jsonb not null default '{}'::jsonb check(jsonb_typeof(event_data)='object'),
 actor_id uuid,
 created_at timestamptz not null default now()
);
create function einvoice.audit_job_change() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' then
  insert into einvoice.audit_events(branch_id,unit_id,document_id,event_type,next_state,actor_id)
  values(new.branch_id,new.unit_id,new.id,'queued',new.state,auth.uid());
 elsif old.state is distinct from new.state or old.attempts is distinct from new.attempts then
  insert into einvoice.audit_events(branch_id,unit_id,document_id,event_type,prior_state,next_state,event_data,actor_id)
  values(new.branch_id,new.unit_id,new.id,case when old.attempts is distinct from new.attempts then 'submission_attempt' else 'status_changed' end,
    old.state,new.state,coalesce(new.response,'{}'::jsonb),auth.uid());
 end if;
 return new;
end $$;
create trigger einvoice_job_audit after insert or update on einvoice.jobs
for each row execute function einvoice.audit_job_change();
create function einvoice.guard_audit_immutability() returns trigger language plpgsql as $$
begin raise exception 'ZATCA audit records are immutable' using errcode='55000'; end $$;
create trigger einvoice_audit_immutable before update or delete on einvoice.audit_events
for each row execute function einvoice.guard_audit_immutability();
revoke all on all tables in schema einvoice from public,anon,authenticated;
grant select,insert,update on einvoice.units,einvoice.jobs,einvoice.pos_device_bindings to service_role;
grant usage,select on all sequences in schema einvoice to service_role;
grant insert,select on einvoice.audit_events to service_role;
create function public.admin_zatca_workspace(p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read') then
   raise exception 'missing permission: payments.read' using errcode='42501';
 end if;
 select jsonb_build_object('branches',coalesce(jsonb_agg(x.doc order by x.name), '[]'::jsonb))
 into result from (
  select b.name_en as name,b.id,
   jsonb_build_object('id',b.id,'name_ar',b.name_ar,'name_en',b.name_en,'code',b.code,'active',b.is_active,
   'legal_name',b.legal_name,'vat_number',b.vat_number,'commercial_registration_number',b.commercial_registration_number,
   'address',b.address,'address_ar',b.address_ar,'address_en',b.address_en,'business_activity',b.business_activity,
   'tax_status',br.tax_registration_status,'tax_rate',br.tax_rate,
   'unit',case when u.id is null then null else jsonb_build_object(
     'id',u.id,'environment',u.environment,'common_name',u.common_name,'serial_number',u.serial_number,
     'organization_unit',u.organization_unit,'invoice_type',u.invoice_type,'business_activity',u.business_activity,
     'onboarding_status',u.onboarding_status,'compliance_status',u.compliance_status,
     'certificate_expires_at',u.certificate_expires_at,'last_communication_at',u.last_communication_at,
     'counter',u.counter,'active',u.is_active,
     'device_bindings',coalesce((select jsonb_agg(jsonb_build_object('reference',d.device_reference,'label',d.label)
       order by d.label) from einvoice.pos_device_bindings d where d.unit_id=u.id),'[]'::jsonb)) end,
   'invoice_counts',jsonb_build_object(
     'pending',(select count(*) from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id where i.branch_id=b.id and j.state in ('pending','sending')),
     'reported',(select count(*) from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id where i.branch_id=b.id and j.state='reported'),
     'cleared',(select count(*) from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id where i.branch_id=b.id and j.state='cleared'),
     'rejected',(select count(*) from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id where i.branch_id=b.id and j.state='rejected'),
     'review',(select count(*) from einvoice.jobs j join orders.invoices i on i.id=j.invoice_id where i.branch_id=b.id and j.state='review')),
   'invoices',coalesce((select jsonb_agg(jsonb_build_object('id',i.id,'number',i.invoice_number,'type',i.invoice_type,'amount',i.snapshot->'grand_total',
      'issued_at',i.issued_at,'status',coalesce(j.state,'not_submitted'),'attempts',coalesce(j.attempts,0),
      'warnings',coalesce(j.response->'warnings','[]'::jsonb),'errors',coalesce(j.response->'errors','[]'::jsonb),
      'unit',u2.common_name) order by i.issued_at desc)
     from orders.invoices i left join einvoice.jobs j on j.invoice_id=i.id left join einvoice.units u2 on u2.id=j.unit_id
     where i.branch_id=b.id and i.invoice_type in ('standard','simplified') limit 50),'[]'::jsonb),
   'alerts',(select count(*) from einvoice.alerts a where a.branch_id=b.id)) as doc
   from core.branches b cross join core.brands br left join einvoice.units u on u.branch_id=b.id and u.is_active
  where (p_branch_id is null or b.id=p_branch_id) and identity.can_manage_branch(b.id)
  order by b.name_en limit 100
 ) x;
 return coalesce(result,jsonb_build_object('branches','[]'::jsonb));
end $$;
revoke all on function public.admin_zatca_workspace(uuid) from public,anon;
grant execute on function public.admin_zatca_workspace(uuid) to authenticated;
create function public.admin_zatca_register_unit(
 p_branch_id uuid,p_environment text,p_common_name text,p_serial_number text,
 p_organization_unit text,p_business_activity text,p_invoice_type text default '1100'
) returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid; branch core.branches%rowtype;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
   or not identity.can_manage_branch(p_branch_id) then raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 if p_environment not in ('developer','simulation') then raise exception 'production onboarding requires owner authorization' using errcode='42501'; end if;
 select * into strict branch from core.branches where id=p_branch_id and is_active;
 if nullif(btrim(branch.legal_name),'') is null or branch.vat_number !~ '^3[0-9]{13}3$'
   or nullif(btrim(branch.address),'') is null or nullif(btrim(branch.commercial_registration_number),'') is null
   or nullif(btrim(p_common_name),'') is null or nullif(btrim(p_serial_number),'') is null
   or nullif(btrim(p_organization_unit),'') is null or nullif(btrim(p_business_activity),'') is null
   or p_invoice_type !~ '^[01]{4}$' then raise exception 'establishment_configuration_incomplete' using errcode='22023'; end if;
 insert into einvoice.units(branch_id,environment,common_name,serial_number,organization_unit,invoice_type,business_activity,onboarding_status)
 values(p_branch_id,case when p_environment='developer' then 'sandbox' else 'simulation' end,btrim(p_common_name),btrim(p_serial_number),btrim(p_organization_unit),p_invoice_type,btrim(p_business_activity),'configuration_ready')
 on conflict(branch_id,environment) do update set common_name=excluded.common_name,serial_number=excluded.serial_number,
 organization_unit=excluded.organization_unit,invoice_type=excluded.invoice_type,business_activity=excluded.business_activity,
 onboarding_status=case when einvoice.units.credential_ciphertext is null then 'configuration_ready' else einvoice.units.onboarding_status end
 returning id into result;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data,actor_id)
 values(p_branch_id,result,'unit_configuration_saved','configuration_ready',jsonb_build_object('environment',p_environment),auth.uid());
 return result;
end $$;
create function public.admin_zatca_bind_device(p_unit_id uuid,p_reference text,p_label text)
returns uuid language plpgsql security definer set search_path='' as $$
declare branch uuid; result uuid;
begin
 select branch_id into branch from einvoice.units where id=p_unit_id;
 if branch is null or auth.uid() is null or not identity.has_permission('settings.write') or not identity.can_manage_branch(branch) then raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 insert into einvoice.pos_device_bindings(unit_id,device_reference,label) values(p_unit_id,btrim(p_reference),btrim(p_label))
 on conflict(unit_id,device_reference) do update set label=excluded.label returning id into result;
 return result;
end $$;
create function public.admin_zatca_retry(p_job_id uuid)
returns boolean language plpgsql security definer set search_path='' as $$
declare j einvoice.jobs%rowtype;
begin
 select * into j from einvoice.jobs where id=p_job_id for update;
 if not found or auth.uid() is null or not identity.has_permission('payments.read') or not identity.can_manage_branch(j.branch_id) then raise exception 'missing permission: payments.read' using errcode='42501'; end if;
 if j.state<>'review' or j.attempts>=30 or j.signed_xml is null then raise exception 'document is not eligible for safe retry' using errcode='23514'; end if;
 update einvoice.jobs set state='pending',due=now() where id=p_job_id;
 insert into einvoice.audit_events(branch_id,unit_id,document_id,event_type,prior_state,next_state,actor_id)
 values(j.branch_id,j.unit_id,j.id,'manual_safe_retry','review','pending',auth.uid());
 return true;
end $$;
revoke all on function public.admin_zatca_register_unit(uuid,text,text,text,text,text,text) from public,anon;
revoke all on function public.admin_zatca_bind_device(uuid,text,text) from public,anon;
revoke all on function public.admin_zatca_retry(uuid) from public,anon;
grant execute on function public.admin_zatca_register_unit(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.admin_zatca_bind_device(uuid,text,text) to authenticated;
grant execute on function public.admin_zatca_retry(uuid) to authenticated;
create function public.admin_zatca_workspace(p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read') then
  raise exception 'missing permission: payments.read' using errcode='42501';
 end if;
 select jsonb_build_object('branches',coalesce(jsonb_agg(x.document order by x.name),'[]'::jsonb))
 into result from (
  select b.name_en as name,jsonb_build_object(
   'id',b.id,'code',b.code,'name_ar',b.name_ar,'name_en',b.name_en,'active',b.is_active,
   'legal_name',b.legal_name,'vat_number',b.vat_number,
   'commercial_registration_number',b.commercial_registration_number,
   'national_address',b.national_address,'address',b.address,'business_activity',b.business_activity,
   'tax_status',br.tax_registration_status,'tax_rate',br.tax_rate,
   'unit',case when u.id is null then null else jsonb_build_object(
    'id',u.id,'environment',u.environment,'common_name',u.common_name,'serial_number',u.serial_number,
    'organization_unit',u.organization_unit,'invoice_type',u.invoice_type,
    'business_activity',u.business_activity,'onboarding_status',u.onboarding_status,
    'compliance_status',u.compliance_status,'certificate_expires_at',u.certificate_expires_at,
    'last_communication_at',u.last_communication_at,'counter',u.counter,'active',u.is_active,
    'device_bindings',coalesce((select jsonb_agg(jsonb_build_object('reference',d.device_reference,'label',d.label) order by d.label)
      from einvoice.pos_device_bindings d where d.unit_id=u.id),'[]'::jsonb)) end,
   'invoice_counts',jsonb_build_object(
    'pending',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.unit_id=u.id and j.state in ('pending','sending')),
    'reported',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.unit_id=u.id and j.state='reported'),
    'cleared',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.unit_id=u.id and j.state='cleared'),
    'rejected',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.unit_id=u.id and j.state='rejected'),
    'review',(select count(*) from einvoice.jobs j where j.branch_id=b.id and j.unit_id=u.id and j.state='review')),
   'invoices',coalesce((select jsonb_agg(i.document order by i.issued_at desc) from (
    select jsonb_build_object('id',f.id,'number',f.invoice_number,'type',f.invoice_type,
     'amount',f.snapshot->'grand_total','issued_at',f.issued_at,'status',j.state,
     'attempts',j.attempts,'warnings',coalesce(j.response->'warnings','[]'::jsonb),
     'errors',coalesce(j.response->'errors','[]'::jsonb),'adjustment_type',a.adjustment_type) as document,
     f.issued_at from einvoice.jobs j join orders.invoices f on f.id=j.invoice_id
     left join orders.invoice_adjustments a on a.id=j.adjustment_id
     where f.branch_id=b.id and j.unit_id=u.id order by f.issued_at desc limit 50
   ) i),'[]'::jsonb),
   'audit',coalesce((select jsonb_agg(jsonb_build_object('event',e.event_type,'prior',e.prior_state,'next',e.next_state,
     'at',e.created_at,'data',e.event_data) order by e.id desc) from
     (select id,event_type,prior_state,next_state,created_at,event_data from einvoice.audit_events
      where branch_id=b.id order by id desc limit 25) e),'[]'::jsonb),
   'alerts',(select count(*) from einvoice.alerts a where a.branch_id=b.id)
  ) document
  from core.branches b cross join core.brands br
  left join lateral(select q.* from einvoice.units q where q.branch_id=b.id
    order by q.is_active desc,q.created_at desc limit 1) u on true
  where (p_branch_id is null or b.id=p_branch_id) and identity.can_manage_branch(b.id)
  order by b.name_en limit 100
 ) x;
 return coalesce(result,jsonb_build_object('branches','[]'::jsonb));
end $$;

create function public.admin_zatca_register_unit(
 p_branch_id uuid,p_environment text,p_common_name text,p_serial_number text,
 p_organization_unit text,p_business_activity text,p_invoice_type text default '1100'
) returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid; branch core.branches%rowtype;
begin
 if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
  or not identity.can_manage_branch(p_branch_id) then raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 if p_environment not in ('developer','simulation','production') then raise exception 'invalid_environment' using errcode='22023'; end if;
 if p_environment='production' and not einvoice.is_current_owner() then raise exception 'production onboarding requires owner authorization' using errcode='42501'; end if;
 select * into strict branch from core.branches where id=p_branch_id and is_active;
 if (p_environment<>'developer' and (nullif(btrim(branch.legal_name),'') is null
   or branch.vat_number !~ '^3[0-9]{13}3$' or branch.national_address is null
   or nullif(btrim(branch.commercial_registration_number),'') is null))
  or nullif(btrim(p_common_name),'') is null or nullif(btrim(p_serial_number),'') is null
  or nullif(btrim(p_organization_unit),'') is null or nullif(btrim(p_business_activity),'') is null
  or p_invoice_type !~ '^[01]{4}$' then raise exception 'establishment_configuration_incomplete' using errcode='22023'; end if;
 insert into einvoice.units(branch_id,environment,common_name,serial_number,organization_unit,invoice_type,business_activity,onboarding_status)
 values(p_branch_id,case when p_environment='developer' then 'sandbox' else p_environment end,
  btrim(p_common_name),btrim(p_serial_number),btrim(p_organization_unit),p_invoice_type,btrim(p_business_activity),'configuration_ready')
 on conflict(branch_id,environment) do update set common_name=excluded.common_name,serial_number=excluded.serial_number,
  organization_unit=excluded.organization_unit,invoice_type=excluded.invoice_type,business_activity=excluded.business_activity,
  onboarding_status=case when einvoice.units.credential_ciphertext is null then 'configuration_ready' else einvoice.units.onboarding_status end
 returning id into result;
 insert into einvoice.audit_events(branch_id,unit_id,event_type,next_state,event_data,actor_id)
 values(p_branch_id,result,'unit_configuration_saved','configuration_ready',jsonb_build_object('environment',p_environment),auth.uid());
 return result;
end $$;

create function public.admin_zatca_bind_device(p_unit_id uuid,p_reference text,p_label text)
returns uuid language plpgsql security definer set search_path='' as $$
declare branch uuid; result uuid;
begin
 select branch_id into branch from einvoice.units where id=p_unit_id;
 if branch is null or auth.uid() is null or not identity.has_permission('settings.write') or not identity.can_manage_branch(branch) then
  raise exception 'missing permission: settings.write' using errcode='42501'; end if;
 insert into einvoice.pos_device_bindings(unit_id,device_reference,label)
 values(p_unit_id,btrim(p_reference),btrim(p_label))
 on conflict(unit_id,device_reference) do update set label=excluded.label returning id into result;
 return result;
end $$;

create function public.admin_zatca_retry(p_job_id uuid)
returns boolean language plpgsql security definer set search_path='' as $$
declare j einvoice.jobs%rowtype;
begin
 select * into j from einvoice.jobs where id=p_job_id for update;
 if not found or auth.uid() is null or not identity.has_permission('payments.read')
  or not identity.can_manage_branch(j.branch_id) then raise exception 'missing permission: payments.read' using errcode='42501'; end if;
 if j.state<>'review' or j.attempts>=30 or j.signed_xml is null then
  raise exception 'document is not eligible for safe retry' using errcode='23514'; end if;
 update einvoice.jobs set state='pending',due=now() where id=p_job_id;
 return true;
end $$;

create function public.admin_zatca_onboarding_context(p_unit_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then raise exception 'server only' using errcode='42501'; end if;
 return (select jsonb_build_object('unit',jsonb_build_object(
   'id',u.id,'branch_id',u.branch_id,'environment',u.environment,'common_name',u.common_name,
   'serial_number',u.serial_number,'organization_unit',u.organization_unit,'invoice_type',u.invoice_type,
   'business_activity',u.business_activity,'credential_ciphertext',u.credential_ciphertext,
   'credential_nonce',u.credential_nonce,'credential_tag',u.credential_tag),
   'seller',jsonb_build_object('name',b.legal_name,'vatNumber',b.vat_number,
    'crNumber',b.commercial_registration_number,'address',b.national_address))
   from einvoice.units u join core.branches b on b.id=u.branch_id where u.id=p_unit_id);
end $$;

revoke all on function public.admin_zatca_workspace(uuid) from public,anon;
revoke all on function public.admin_zatca_register_unit(uuid,text,text,text,text,text,text) from public,anon;
revoke all on function public.admin_zatca_bind_device(uuid,text,text) from public,anon;
revoke all on function public.admin_zatca_retry(uuid) from public,anon;
revoke all on function public.admin_zatca_onboarding_context(uuid) from public,anon,authenticated;
grant execute on function public.admin_zatca_workspace(uuid) to authenticated;
grant execute on function public.admin_zatca_register_unit(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.admin_zatca_bind_device(uuid,text,text) to authenticated;
grant execute on function public.admin_zatca_retry(uuid) to authenticated;
grant execute on function public.admin_zatca_onboarding_context(uuid) to service_role;
