begin;

alter table einvoice.units
  add column if not exists credential_key_version integer not null default 1;
do $block$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'einvoice_units_credential_key_version_range'
      and conrelid = 'einvoice.units'::regclass
  ) then
    alter table einvoice.units add constraint
      einvoice_units_credential_key_version_range
      check (credential_key_version between 1 and 99);
  end if;
end;
$block$;

drop function einvoice.worker_unit_context(uuid,uuid,text);
create function einvoice.worker_unit_context(
  p_unit_id uuid,p_branch_id uuid,p_environment text
)
returns table(
  environment text,credential_ciphertext text,credential_nonce text,
  credential_tag text,credential_key_version integer,legal_name text,
  vat_number text,commercial_registration_number text,national_address jsonb
)
language sql stable security definer set search_path = '' as $fn$
  select u.environment,u.credential_ciphertext,u.credential_nonce,
    u.credential_tag,u.credential_key_version,b.legal_name,b.vat_number,
    b.commercial_registration_number,b.national_address
  from einvoice.units u join core.branches b on b.id = u.branch_id
  where u.id = p_unit_id and u.branch_id = p_branch_id
    and u.environment = p_environment and u.is_active
    and u.id = einvoice.worker_unit_id()
$fn$;
revoke all on function einvoice.worker_unit_context(uuid,uuid,text)
  from public,anon,authenticated,service_role;
grant execute on function einvoice.worker_unit_context(uuid,uuid,text)
  to zatca_worker;

create function einvoice.worker_rotation_context(p_unit_id uuid,p_environment text)
returns table(
  credential_ciphertext text,credential_nonce text,credential_tag text,
  credential_key_version integer
)
language sql stable security definer set search_path = '' as $fn$
  select u.credential_ciphertext,u.credential_nonce,u.credential_tag,
    u.credential_key_version
  from einvoice.units u
  where u.id = p_unit_id and u.environment = p_environment
    and u.is_active and u.id = einvoice.worker_unit_id()
$fn$;
revoke all on function einvoice.worker_rotation_context(uuid,text)
  from public,anon,authenticated,service_role;
grant execute on function einvoice.worker_rotation_context(uuid,text)
  to zatca_worker;

create function einvoice.worker_rotate_credentials(
  p_unit_id uuid,p_expected_version integer,p_target_version integer,
  p_ciphertext text,p_nonce text,p_tag text
)
returns integer language plpgsql security definer set search_path = '' as $fn$
declare v_unit einvoice.units%rowtype;
begin
  if p_unit_id is distinct from einvoice.worker_unit_id() then
    raise exception 'worker_unit_scope_required' using errcode = '42501';
  end if;
  if p_target_version is null or p_expected_version is null
     or p_target_version not between 1 and 99
     or p_expected_version not between 1 and 99
     or p_target_version <= p_expected_version
     or p_ciphertext is null or p_ciphertext !~ '^[A-Za-z0-9+/]+={0,2}$'
     or p_nonce is null or p_nonce !~ '^[A-Za-z0-9+/]{16}$'
     or p_tag is null or p_tag !~ '^[A-Za-z0-9+/]{22}==$' then
    raise exception 'invalid_credential_rotation' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_unit_id::text,0));
  select * into v_unit from einvoice.units
    where id = p_unit_id and id = einvoice.worker_unit_id() for update;
  if not found or v_unit.credential_ciphertext is null then
    raise exception 'credentials_unavailable' using errcode = 'P0002';
  end if;
  if v_unit.credential_key_version = p_target_version then
    return v_unit.credential_key_version;
  end if;
  if v_unit.credential_key_version <> p_expected_version then
    raise exception 'rotation_state_changed' using errcode = '40001';
  end if;
  update einvoice.units set credential_ciphertext = p_ciphertext,
    credential_nonce = p_nonce,credential_tag = p_tag,
    credential_key_version = p_target_version,updated_at = now()
  where id = p_unit_id;
  insert into einvoice.audit_events(
    branch_id,unit_id,event_type,next_state,event_data
  ) values (
    v_unit.branch_id,p_unit_id,'credential_key_rotated','onboarded',
    jsonb_build_object('from_version',p_expected_version,
      'to_version',p_target_version)
  );
  return p_target_version;
end;
$fn$;
revoke all on function einvoice.worker_rotate_credentials(uuid,integer,integer,text,text,text)
  from public,anon,authenticated,service_role;
grant execute on function einvoice.worker_rotate_credentials(uuid,integer,integer,text,text,text)
  to zatca_worker;

create or replace function public.admin_zatca_onboarding_context(p_unit_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
  if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
    raise exception 'server only' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object(
      'unit',jsonb_build_object(
        'id',u.id,'branch_id',u.branch_id,'environment',u.environment,
        'common_name',u.common_name,'serial_number',u.serial_number,
        'organization_unit',u.organization_unit,'invoice_type',u.invoice_type,
        'business_activity',u.business_activity,
        'credential_ciphertext',u.credential_ciphertext,
        'credential_nonce',u.credential_nonce,'credential_tag',u.credential_tag,
        'credential_key_version',u.credential_key_version
      ),
      'seller',jsonb_build_object('name',b.legal_name,'vatNumber',b.vat_number,
        'crNumber',b.commercial_registration_number,'address',b.national_address)
    )
    from einvoice.units u join core.branches b on b.id = u.branch_id
    where u.id = p_unit_id
  );
end;
$fn$;
revoke all on function public.admin_zatca_onboarding_context(uuid)
  from public,anon,authenticated;
grant execute on function public.admin_zatca_onboarding_context(uuid)
  to service_role;

create function public.admin_zatca_finish_onboarding_v2(
  p_unit_id uuid,p_ciphertext text,p_nonce text,p_tag text,
  p_certificate_expires_at timestamptz,p_compliance_status text,
  p_compliance_results jsonb,p_environment text,p_key_version integer
)
returns void language plpgsql security definer set search_path = '' as $fn$
declare b uuid;
begin
  if current_setting('request.jwt.claim.role',true) is distinct from 'service_role' then
    raise exception 'server only' using errcode = '42501';
  end if;
  select branch_id into strict b from einvoice.units
    where id = p_unit_id and environment = p_environment for update;
  if p_environment = 'production' then
    raise exception 'production_activation_blocked' using errcode = '55000';
  end if;
  if p_environment is null or p_environment not in ('sandbox','simulation')
     or p_key_version is null or p_key_version not between 1 and 99
     or p_ciphertext is null or p_nonce is null
     or p_nonce !~ '^[A-Za-z0-9+/]{16}$' or p_tag is null
     or p_tag !~ '^[A-Za-z0-9+/]{22}==$'
     or jsonb_typeof(p_compliance_results) is distinct from 'array'
     or p_compliance_status is null
     or p_compliance_status not in ('passed','warnings')
     or p_certificate_expires_at is null
     or p_certificate_expires_at <= now() then
    raise exception 'onboarding_validation_failed' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text,0));
  if p_environment <> 'sandbox' and exists(
    select 1 from einvoice.units
    where branch_id = b and environment <> p_environment and is_active
  ) then
    raise exception 'environment_isolation_conflict' using errcode = '23514';
  end if;
  update einvoice.units set is_default = false
    where branch_id = b and environment = p_environment
      and is_default and not is_active and id <> p_unit_id;
  if p_environment <> 'sandbox' and not exists(
    select 1 from einvoice.units where branch_id = b
      and environment = p_environment and is_active and is_default
  ) then
    update einvoice.units set is_default = true where id = p_unit_id;
  end if;
  update einvoice.units set credential_ciphertext = p_ciphertext,
    credential_nonce = p_nonce,credential_tag = p_tag,
    credential_key_version = p_key_version,
    certificate_expires_at = p_certificate_expires_at,
    compliance_status = p_compliance_status,onboarding_status = 'onboarded',
    is_active = (p_environment <> 'sandbox'),last_communication_at = now()
  where id = p_unit_id;
  insert into einvoice.audit_events(
    branch_id,unit_id,event_type,next_state,event_data
  ) values (
    b,p_unit_id,'onboarding_completed','onboarded',
    jsonb_build_object('environment',p_environment,
      'compliance',p_compliance_results,'credential_key_version',p_key_version)
  );
end;
$fn$;
revoke all on function public.admin_zatca_finish_onboarding_v2(
  uuid,text,text,text,timestamptz,text,jsonb,text,integer
) from public,anon,authenticated;
grant execute on function public.admin_zatca_finish_onboarding_v2(
  uuid,text,text,text,timestamptz,text,jsonb,text,integer
) to service_role;
revoke execute on function public.admin_zatca_finish_onboarding(
  uuid,text,text,text,timestamptz,text,jsonb,text
) from service_role;

commit;
