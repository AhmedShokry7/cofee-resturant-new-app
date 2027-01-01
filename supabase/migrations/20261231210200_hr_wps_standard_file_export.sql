begin;

alter table hr.wps_establishment_profile
  drop constraint if exists wps_establishment_profile_bank_destination_code_check;
alter table hr.wps_establishment_profile
  add constraint ck_wps_establishment_sarie_code check (bank_destination_code ~ '^[A-Z]{4}$');
alter table hr.wps_employee_payment_profiles
  drop constraint if exists wps_employee_payment_profiles_worker_bank_code_check;
alter table hr.wps_employee_payment_profiles
  add constraint ck_wps_employee_sarie_code check (worker_bank_code ~ '^[A-Z]{4}$');

-- Establishment-to-bank WPS input only. The bank must process, certify and
-- return the file before it can be submitted to Mudad.
create table if not exists hr.wps_exports (
  id uuid primary key default extensions.gen_random_uuid(),
  run_id uuid not null unique references hr.payroll_runs(id) on delete restrict,
  file_reference text not null unique check (file_reference ~ '^[A-Za-z0-9]{1,16}$'),
  value_date date not null,
  worker_count integer not null check (worker_count > 0),
  total_net numeric(14,2) not null check (total_net > 0),
  file_sha256 text not null check (file_sha256 ~ '^[0-9a-f]{64}$'),
  content_cipher bytea not null,
  exported_by uuid not null references identity.staff_members(id),
  exported_at timestamptz not null default now()
);
alter table hr.wps_exports enable row level security;
revoke all on hr.wps_exports from public,anon,authenticated;
grant all on hr.wps_exports to service_role;

create or replace function public.admin_hr_wps_readiness(p_run_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare
  v_run hr.payroll_runs%rowtype;
  v_total integer;
  v_missing integer;
  v_non_sar integer;
  v_all_branches boolean;
begin
  perform hr.require_permission('hr.payroll.wps.export');
  perform hr.require_permission('hr.payroll.read');
  select * into v_run from hr.payroll_runs r where r.id=p_run_id;
  if not found then raise exception 'payroll run not found' using errcode='P0002'; end if;
  v_all_branches := identity.manages_all_branches();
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
    'all_branch_scope',v_all_branches,
    'staff_count',v_total,'missing_staff_profile_count',v_missing,
    'non_sar_statement_count',v_non_sar,
    'ready',v_all_branches and exists(select 1 from hr.wps_establishment_profile e where e.id is true)
      and v_total>0 and v_missing=0 and v_non_sar=0
  );
end;
$fn$;
revoke all on function public.admin_hr_wps_readiness(uuid) from public,anon;
grant execute on function public.admin_hr_wps_readiness(uuid) to authenticated;

create or replace function public.admin_hr_wps_generate_file(
  p_run_id uuid,
  p_file_reference text,
  p_value_date date
) returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_me uuid;
  v_run hr.payroll_runs%rowtype;
  v_est hr.wps_establishment_profile%rowtype;
  v_key text;
  v_count integer;
  v_total numeric(14,2);
  v_lines text;
  v_file text;
  v_hash text;
  v_previous hr.wps_exports%rowtype;
begin
  v_me := hr.require_permission('hr.payroll.wps.export');
  perform hr.require_permission('hr.payroll.read');
  if not identity.manages_all_branches() then
    raise exception 'WPS export requires all-branch scope' using errcode='42501';
  end if;
  if coalesce(p_file_reference,'') !~ '^[A-Za-z0-9]{1,16}$'
     or p_value_date is null or p_value_date < current_date then
    raise exception 'invalid WPS file reference or value date' using errcode='22023';
  end if;
  select * into v_run from hr.payroll_runs where id=p_run_id for update;
  if not found then raise exception 'payroll run not found' using errcode='P0002'; end if;
  if v_run.status <> 'approved' then
    raise exception 'WPS payment file requires an approved, unpaid payroll run' using errcode='55000';
  end if;
  v_key := hr.wps_encryption_key();
  select * into v_previous from hr.wps_exports where run_id=p_run_id;
  if found then
    if v_previous.file_reference<>p_file_reference or v_previous.value_date<>p_value_date then
      raise exception 'WPS run already has a different payment file reference or date' using errcode='23505';
    end if;
    v_file := extensions.pgp_sym_decrypt(v_previous.content_cipher,v_key);
    perform identity.audit('hr.wps.file.redownload','payroll_run',p_run_id,null,
      jsonb_build_object('file_reference',p_file_reference,'sha256',v_previous.file_sha256),null);
    return jsonb_build_object('run_id',p_run_id,'file_reference',p_file_reference,
      'file_name','wps-'||p_file_reference||'.txt','worker_count',v_previous.worker_count,
      'total_net',v_previous.total_net,'sha256',v_previous.file_sha256,'content',v_file);
  end if;
  if exists(select 1 from hr.wps_exports where file_reference=p_file_reference and run_id<>p_run_id) then
    raise exception 'WPS file reference was already used' using errcode='23505';
  end if;
  select * into v_est from hr.wps_establishment_profile where id is true;
  if not found then raise exception 'establishment WPS profile is missing' using errcode='55000'; end if;
  if exists(select 1 from hr.payroll_statements s where s.run_id=p_run_id and s.currency_code <> 'SAR')
     or exists(select 1 from hr.payroll_statements s left join hr.wps_employee_payment_profiles p on p.staff_id=s.staff_id where s.run_id=p_run_id and p.staff_id is null)
     or exists(select 1 from hr.payroll_statements s where s.run_id=p_run_id and not hr.can_access_staff(s.staff_id)) then
    raise exception 'WPS profiles, SAR currency, and complete branch scope are required' using errcode='55000';
  end if;
  select count(*)::integer, round(coalesce(sum(s.net),0),2)
    into v_count,v_total from hr.payroll_statements s where s.run_id=p_run_id;
  if v_count=0 or v_total<=0 then
    raise exception 'WPS file requires positive approved wages' using errcode='55000';
  end if;
  select string_agg(
      '[32B-AMT]'||replace(to_char(s.net,'FM999999999999990D00'),'.',',')||E'\t'||
      '[59-ACC]'||extensions.pgp_sym_decrypt(p.worker_iban_cipher,v_key)||E'\t'||
      '[59-NAME]'||extensions.pgp_sym_decrypt(p.worker_legal_name_cipher,v_key)||E'\t'||
      '[57-BANK]'||p.worker_bank_code||E'\t'||
      '[70-DET]Salary '||v_run.period_year::text||'-'||lpad(v_run.period_month::text,2,'0')||E'\t'||
      '[MOL-BAS]'||replace(to_char(s.basic_salary,'FM999999999999990D00'),'.',',')||E'\t'||
      '[MOL-HAL]'||replace(to_char(coalesce(h.amount,0),'FM999999999999990D00'),'.',',')||E'\t'||
      '[MOL-OEA]'||replace(to_char(s.gross-s.basic_salary-coalesce(h.amount,0),'FM999999999999990D00'),'.',',')||E'\t'||
      '[MOL-DED]'||replace(to_char(s.deductions_total,'FM999999999999990D00'),'.',',')||E'\t'||
      '[MOL-ID]'||extensions.pgp_sym_decrypt(p.worker_id_cipher,v_key),E'\r\n' order by sm.full_name,s.staff_id)
    into v_lines
    from hr.payroll_statements s
    join identity.staff_members sm on sm.id=s.staff_id
    join hr.wps_employee_payment_profiles p on p.staff_id=s.staff_id
    left join lateral (
      select sum(l.amount) amount from hr.payroll_line_items l
      where l.statement_id=s.id and l.source_type='compensation' and l.label='@housing_allowance'
    ) h on true
   where s.run_id=p_run_id;
  if v_lines is null or position(E'\t' in v_lines)=0 then
    raise exception 'WPS detail generation failed' using errcode='55000';
  end if;
  if exists (
    select 1 from hr.payroll_statements s join hr.wps_employee_payment_profiles p on p.staff_id=s.staff_id
    where s.run_id=p_run_id and (
      extensions.pgp_sym_decrypt(p.worker_legal_name_cipher,v_key) ~ E'[\t\r\n\[\]]'
      or extensions.pgp_sym_decrypt(p.worker_iban_cipher,v_key) ~ E'[\t\r\n\[\]]'
      or extensions.pgp_sym_decrypt(p.worker_id_cipher,v_key) ~ E'[\t\r\n\[\]]'
    )
  ) then raise exception 'WPS fields contain reserved characters' using errcode='22023'; end if;
  v_file := '[DEST-ID]'||v_est.bank_destination_code||E'\t'||
    '[ESTB-ID]'||v_est.establishment_bank_id||E'\t'||
    '[BANK-ACC]'||extensions.pgp_sym_decrypt(v_est.bank_iban_cipher,v_key)||E'\t'||
    '[32A-CCY]SAR'||E'\t'||'[32A-VAL]'||to_char(p_value_date,'YYYYMMDD')||E'\t'||
    '[32A-AMT]'||replace(to_char(v_total,'FM999999999999990D00'),'.',',')||E'\t'||
    '[FILE-REF]'||p_file_reference||E'\t'||'[MOL-ESTBID]'||v_est.mol_establishment_id||
    E'\r\n'||v_lines;
  v_hash := encode(extensions.digest(v_file,'sha256'),'hex');
  insert into hr.wps_exports(run_id,file_reference,value_date,worker_count,total_net,file_sha256,content_cipher,exported_by)
  values(p_run_id,p_file_reference,p_value_date,v_count,v_total,v_hash,
    extensions.pgp_sym_encrypt(v_file,v_key),v_me);
  perform identity.audit('hr.wps.file.export','payroll_run',p_run_id,null,
    jsonb_build_object('file_reference',p_file_reference,'worker_count',v_count,'total_net',v_total,'sha256',v_hash),null);
  return jsonb_build_object('run_id',p_run_id,'file_reference',p_file_reference,
    'file_name','wps-'||p_file_reference||'.txt','worker_count',v_count,
    'total_net',v_total,'sha256',v_hash,'content',v_file);
end;
$fn$;
revoke all on function public.admin_hr_wps_generate_file(uuid,text,date) from public,anon;
grant execute on function public.admin_hr_wps_generate_file(uuid,text,date) to authenticated;
notify pgrst,'reload schema';
commit;
