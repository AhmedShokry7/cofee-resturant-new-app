-- Apply only in the selected environment. No existing invoice is queued.
begin;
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
commit;

