begin;

insert into identity.permissions(code,name_ar,name_en,description) values
 ('hr.payroll.wps.manage','إدارة بيانات حماية الأجور','Manage wage protection data',
  'Maintain encrypted establishment and employee banking and identity data for WPS preparation.'),
 ('hr.payroll.wps.export','تجهيز حماية الأجور','Prepare wage protection exports',
  'Read the minimum encrypted payroll and banking data required for WPS preparation in scope.')
on conflict (code) do nothing;

-- One project-scoped key is generated server-side and stored by Supabase Vault.
-- Private payroll fields below are stored only as pgcrypto ciphertext.
do $seed_wps_key$
begin
  if not exists (
    select 1 from vault.decrypted_secrets
    where name = 'hr_wps_pii_encryption_key'
  ) then
    perform vault.create_secret(
      encode(extensions.gen_random_bytes(32),'hex'),
      'hr_wps_pii_encryption_key',
      'Key used by HR WPS RPCs to encrypt establishment and employee payment identifiers'
    );
  end if;
end;
$seed_wps_key$;

create table if not exists hr.wps_establishment_profile (
  id boolean primary key default true check (id),
  bank_destination_code text not null check (bank_destination_code ~ '^[A-Z0-9]{2,11}$'),
  establishment_bank_id text not null check (length(btrim(establishment_bank_id)) between 1 and 80),
  mol_establishment_id text not null check (mol_establishment_id ~ '^[0-9]+(-[0-9]+){1,5}$'),
  bank_iban_cipher bytea not null,
  updated_by uuid not null references identity.staff_members(id),
  updated_at timestamptz not null default now()
);

create table if not exists hr.wps_employee_payment_profiles (
  staff_id uuid primary key references identity.staff_members(id) on delete restrict,
  worker_bank_code text not null check (worker_bank_code ~ '^[A-Z0-9]{2,11}$'),
  worker_bank_name_cipher bytea not null,
  worker_iban_cipher bytea not null,
  worker_legal_name_cipher bytea not null,
  worker_id_kind text not null check (worker_id_kind in ('national_id','iqama')),
  worker_id_cipher bytea not null,
  updated_by uuid not null references identity.staff_members(id),
  updated_at timestamptz not null default now()
);

alter table hr.wps_establishment_profile enable row level security;
alter table hr.wps_employee_payment_profiles enable row level security;
revoke all on hr.wps_establishment_profile,hr.wps_employee_payment_profiles
  from public,anon,authenticated;
grant all on hr.wps_establishment_profile,hr.wps_employee_payment_profiles
  to service_role;

create or replace function hr.wps_encryption_key()
returns text language plpgsql stable security definer set search_path = '' as $fn$
declare v_key text;
begin
  select d.decrypted_secret into v_key
    from vault.decrypted_secrets d
   where d.name = 'hr_wps_pii_encryption_key'
   order by d.created_at desc limit 1;
  if nullif(v_key,'') is null then
    raise exception 'WPS encryption key is unavailable' using errcode='55000';
  end if;
  return v_key;
end;
$fn$;
revoke all on function hr.wps_encryption_key() from public,anon,authenticated;

create or replace function public.admin_hr_wps_save_establishment(
  p_bank_destination_code text,
  p_establishment_bank_id text,
  p_mol_establishment_id text,
  p_bank_iban text
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_id boolean; v_bank_iban text; v_key text;
begin
  v_me := hr.require_permission('hr.payroll.wps.manage');
  if not identity.manages_all_branches() then
    raise exception 'establishment WPS profile requires all-branch scope' using errcode='42501';
  end if;
  v_bank_iban := upper(regexp_replace(coalesce(p_bank_iban,''),'[[:space:]]','','g'));
  if upper(coalesce(p_bank_destination_code,'')) !~ '^[A-Z0-9]{2,11}$'
     or length(btrim(coalesce(p_establishment_bank_id,''))) not between 1 and 80
     or coalesce(p_mol_establishment_id,'') !~ '^[0-9]+(-[0-9]+){1,5}$'
     or v_bank_iban !~ '^SA[0-9]{22}$' then
    raise exception 'invalid establishment WPS profile' using errcode='22023';
  end if;
  v_key := hr.wps_encryption_key();
  insert into hr.wps_establishment_profile(
    id,bank_destination_code,establishment_bank_id,mol_establishment_id,
    bank_iban_cipher,updated_by,updated_at
  ) values (
    true,upper(p_bank_destination_code),btrim(p_establishment_bank_id),
    btrim(p_mol_establishment_id),extensions.pgp_sym_encrypt(v_bank_iban,v_key),v_me,now()
  ) on conflict (id) do update set
    bank_destination_code=excluded.bank_destination_code,
    establishment_bank_id=excluded.establishment_bank_id,
    mol_establishment_id=excluded.mol_establishment_id,
    bank_iban_cipher=excluded.bank_iban_cipher,
    updated_by=v_me,updated_at=now()
  returning id into v_id;
  perform identity.audit('hr.wps.establishment.save','wps_establishment_profile',null,
    null,jsonb_build_object('configured',true),null);
  return jsonb_build_object('configured',v_id,'updated_at',now());
end;
$fn$;

create or replace function public.admin_hr_wps_save_employee_profile(
  p_staff_id uuid,
  p_worker_bank_code text,
  p_worker_bank_name text,
  p_worker_iban text,
  p_worker_legal_name text,
  p_worker_id_kind text,
  p_worker_id text
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_key text; v_iban text; v_id text; v_updated timestamptz;
begin
  v_me := hr.require_permission('hr.payroll.wps.manage');
  perform hr.assert_staff_access(p_staff_id);
  v_iban := upper(regexp_replace(coalesce(p_worker_iban,''),'[[:space:]]','','g'));
  v_id := regexp_replace(coalesce(p_worker_id,''),'[[:space:]]','','g');
  if not exists (select 1 from identity.staff_members sm
    where sm.id=p_staff_id and sm.status='active') then
    raise exception 'employee not found or inactive' using errcode='P0002';
  end if;
  if upper(coalesce(p_worker_bank_code,'')) !~ '^[A-Z0-9]{2,11}$'
     or length(btrim(coalesce(p_worker_bank_name,''))) not between 1 and 120
     or length(btrim(coalesce(p_worker_legal_name,''))) not between 1 and 160
     or v_iban !~ '^SA[0-9]{22}$'
     or p_worker_id_kind is null
     or p_worker_id_kind not in ('national_id','iqama')
     or v_id !~ '^[0-9]{10}$'
     or (p_worker_id_kind='national_id' and left(v_id,1)<>'1')
     or (p_worker_id_kind='iqama' and left(v_id,1)<>'2') then
    raise exception 'invalid employee WPS profile' using errcode='22023';
  end if;
  v_key := hr.wps_encryption_key();
  insert into hr.wps_employee_payment_profiles(
    staff_id,worker_bank_code,worker_bank_name_cipher,worker_iban_cipher,
    worker_legal_name_cipher,worker_id_kind,worker_id_cipher,updated_by,updated_at
  ) values (
    p_staff_id,upper(p_worker_bank_code),
    extensions.pgp_sym_encrypt(btrim(p_worker_bank_name),v_key),
    extensions.pgp_sym_encrypt(v_iban,v_key),
    extensions.pgp_sym_encrypt(btrim(p_worker_legal_name),v_key),
    p_worker_id_kind,extensions.pgp_sym_encrypt(v_id,v_key),v_me,now()
  ) on conflict (staff_id) do update set
    worker_bank_code=excluded.worker_bank_code,
    worker_bank_name_cipher=excluded.worker_bank_name_cipher,
    worker_iban_cipher=excluded.worker_iban_cipher,
    worker_legal_name_cipher=excluded.worker_legal_name_cipher,
    worker_id_kind=excluded.worker_id_kind,
    worker_id_cipher=excluded.worker_id_cipher,
    updated_by=v_me,updated_at=now()
  returning updated_at into v_updated;
  perform identity.audit('hr.wps.employee_profile.save','staff_member',p_staff_id,
    null,jsonb_build_object('wps_payment_profile_configured',true),null);
  return jsonb_build_object('staff_id',p_staff_id,'configured',true,'updated_at',v_updated);
end;
$fn$;

create or replace function public.admin_hr_wps_employee_profile(p_staff_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_row hr.wps_employee_payment_profiles%rowtype; v_key text;
begin
  if not identity.has_permission('hr.payroll.wps.manage')
     and not identity.has_permission('hr.payroll.wps.export') then
    raise exception 'WPS profile read denied' using errcode='42501';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  select * into v_row from hr.wps_employee_payment_profiles where staff_id=p_staff_id;
  if not found then return null; end if;
  v_key := hr.wps_encryption_key();
  perform identity.audit('hr.wps.employee_profile.view','staff_member',p_staff_id,
    null,jsonb_build_object('wps_payment_profile_viewed',true),null);
  return jsonb_build_object(
    'staff_id',v_row.staff_id,
    'worker_bank_code',v_row.worker_bank_code,
    'worker_bank_name',extensions.pgp_sym_decrypt(v_row.worker_bank_name_cipher,v_key),
    'worker_iban',extensions.pgp_sym_decrypt(v_row.worker_iban_cipher,v_key),
    'worker_legal_name',extensions.pgp_sym_decrypt(v_row.worker_legal_name_cipher,v_key),
    'worker_id_kind',v_row.worker_id_kind,
    'worker_id',extensions.pgp_sym_decrypt(v_row.worker_id_cipher,v_key),
    'updated_at',v_row.updated_at
  );
end;
$fn$;

create or replace function public.admin_hr_wps_establishment_profile()
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_row hr.wps_establishment_profile%rowtype; v_key text;
begin
  if not identity.has_permission('hr.payroll.wps.manage')
     and not identity.has_permission('hr.payroll.wps.export') then
    raise exception 'WPS establishment profile read denied' using errcode='42501';
  end if;
  if not identity.manages_all_branches() then
    raise exception 'establishment WPS profile requires all-branch scope' using errcode='42501';
  end if;
  select * into v_row from hr.wps_establishment_profile where id is true;
  if not found then return null; end if;
  v_key := hr.wps_encryption_key();
  perform identity.audit('hr.wps.establishment.view','wps_establishment_profile',null,
    null,jsonb_build_object('wps_establishment_profile_viewed',true),null);
  return jsonb_build_object(
    'bank_destination_code',v_row.bank_destination_code,
    'establishment_bank_id',v_row.establishment_bank_id,
    'mol_establishment_id',v_row.mol_establishment_id,
    'bank_iban',extensions.pgp_sym_decrypt(v_row.bank_iban_cipher,v_key),
    'updated_at',v_row.updated_at
  );
end;
$fn$;

create or replace function public.admin_hr_wps_readiness(p_run_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_run hr.payroll_runs%rowtype; v_total integer; v_missing integer; v_non_sar integer;
begin
  perform hr.require_permission('hr.payroll.wps.export');
  perform hr.require_permission('hr.payroll.read');
  select * into v_run from hr.payroll_runs r where r.id=p_run_id;
  if not found then raise exception 'payroll run not found' using errcode='P0002'; end if;
  select count(*)::integer,
         count(*) filter (where p.staff_id is null)::integer,
         count(*) filter (where coalesce(s.currency_code,'')<>'SAR')::integer
    into v_total,v_missing,v_non_sar
    from hr.payroll_statements s
    left join hr.wps_employee_payment_profiles p on p.staff_id=s.staff_id
   where s.run_id=p_run_id and hr.can_access_staff(s.staff_id);
  return jsonb_build_object(
    'run_id',p_run_id,'period_year',v_run.period_year,'period_month',v_run.period_month,
    'status',v_run.status,'company_profile_ready',exists(
      select 1 from hr.wps_establishment_profile e where e.id is true),
    'staff_count',v_total,'missing_staff_profile_count',v_missing,
    'non_sar_statement_count',v_non_sar,
    'ready',exists(select 1 from hr.wps_establishment_profile e where e.id is true)
      and v_total>0 and v_missing=0 and v_non_sar=0
  );
end;
$fn$;

revoke all on function hr.wps_encryption_key() from public,anon,authenticated;
revoke all on function public.admin_hr_wps_save_establishment(text,text,text,text) from public,anon;
revoke all on function public.admin_hr_wps_save_employee_profile(uuid,text,text,text,text,text,text) from public,anon;
revoke all on function public.admin_hr_wps_employee_profile(uuid) from public,anon;
revoke all on function public.admin_hr_wps_establishment_profile() from public,anon;
revoke all on function public.admin_hr_wps_readiness(uuid) from public,anon;
grant execute on function public.admin_hr_wps_save_establishment(text,text,text,text) to authenticated;
grant execute on function public.admin_hr_wps_save_employee_profile(uuid,text,text,text,text,text,text) to authenticated;
grant execute on function public.admin_hr_wps_employee_profile(uuid) to authenticated;
grant execute on function public.admin_hr_wps_establishment_profile() to authenticated;
grant execute on function public.admin_hr_wps_readiness(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
