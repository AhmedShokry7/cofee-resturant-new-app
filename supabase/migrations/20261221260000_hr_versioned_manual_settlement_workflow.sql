-- Versioned, source-backed settlement rules and itemized human-prepared
-- statements. No statutory formula is seeded or executed by this workflow.
begin;

create table if not exists hr.settlement_policy_versions (
  id uuid primary key default extensions.gen_random_uuid(),
  version integer not null check (version > 0),
  effective_from date not null,
  effective_to date,
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  rule_description text not null check (btrim(rule_description) <> '' and char_length(rule_description) <= 4000),
  source_reference text not null check (btrim(source_reference) <> '' and char_length(source_reference) <= 500),
  status text not null default 'draft' check (status in ('draft', 'approved')),
  prepared_by uuid not null references identity.staff_members(id) on delete restrict,
  prepared_at timestamptz not null default now(),
  approved_by uuid references identity.staff_members(id) on delete restrict,
  approved_at timestamptz,
  constraint ck_hr_settlement_policy_dates check (effective_to is null or effective_to >= effective_from),
  constraint ck_hr_settlement_policy_approval check (
    (status = 'draft' and approved_by is null and approved_at is null)
    or (status = 'approved' and approved_by is not null and approved_at is not null and approved_by <> prepared_by)
  ),
  unique (version)
);
create index if not exists ix_hr_settlement_policy_effective
  on hr.settlement_policy_versions (effective_from desc) where status = 'approved';

create table if not exists hr.employee_settlements (
  id uuid primary key default extensions.gen_random_uuid(),
  case_id uuid not null references hr.offboarding_cases(id) on delete restrict,
  version integer not null check (version > 0),
  policy_version_id uuid not null references hr.settlement_policy_versions(id) on delete restrict,
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  items jsonb not null check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) between 1 and 100),
  total_credits numeric(12,2) not null check (total_credits >= 0),
  total_deductions numeric(12,2) not null check (total_deductions >= 0),
  net_amount numeric(12,2) not null,
  note text not null default '' check (char_length(note) <= 1000),
  status text not null default 'draft' check (status in ('draft','approved','rejected','paid')),
  prepared_by uuid not null references identity.staff_members(id) on delete restrict,
  prepared_at timestamptz not null default now(),
  reviewed_by uuid references identity.staff_members(id) on delete restrict,
  reviewed_at timestamptz,
  review_note text not null default '' check (char_length(review_note) <= 1000),
  paid_by uuid references identity.staff_members(id) on delete restrict,
  paid_at timestamptz,
  paid_on date,
  payment_reference text not null default '' check (char_length(payment_reference) <= 200),
  constraint ck_hr_employee_settlement_totals check (net_amount = total_credits - total_deductions),
  constraint ck_hr_employee_settlement_review check (
    (status in ('draft','paid') and reviewed_by is not null and reviewed_at is not null
      and reviewed_by <> prepared_by and status = 'paid'
      and paid_by is not null and paid_at is not null and paid_on is not null
      and payment_reference <> '' and paid_by not in (prepared_by, reviewed_by))
    or (status = 'approved' and reviewed_by is not null and reviewed_at is not null
      and reviewed_by <> prepared_by and paid_by is null and paid_at is null)
    or (status = 'rejected' and reviewed_by is not null and reviewed_at is not null
      and reviewed_by <> prepared_by and paid_by is null and paid_at is null)
    or (status = 'draft' and reviewed_by is null and reviewed_at is null
      and paid_by is null and paid_at is null)
  ),
  unique (case_id, version)
);
create unique index if not exists uq_hr_employee_settlement_nonrejected
  on hr.employee_settlements(case_id) where status in ('draft','approved','paid');
alter table hr.settlement_policy_versions enable row level security;
alter table hr.employee_settlements enable row level security;
revoke all on table hr.settlement_policy_versions, hr.employee_settlements
  from public, anon, authenticated;

create or replace function public.admin_hr_settlement_policy_history()
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_me uuid; v_rows jsonb;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'settlement policy history needs all-branch scope' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id, 'version', p.version, 'effective_from', p.effective_from,
    'effective_to', p.effective_to, 'currency_code', p.currency_code,
    'rule_description', p.rule_description, 'source_reference', p.source_reference,
    'status', p.status, 'prepared_by', p.prepared_by, 'prepared_by_name', maker.full_name,
    'approved_by', p.approved_by, 'approved_by_name', checker.full_name
  ) order by p.version desc), '[]'::jsonb)
    into v_rows from hr.settlement_policy_versions p
    join identity.staff_members maker on maker.id = p.prepared_by
    left join identity.staff_members checker on checker.id = p.approved_by;
  return jsonb_build_object('requested_by', v_me, 'policies', v_rows);
end;
$fn$;

create or replace function public.admin_hr_save_settlement_policy_draft(
  p_policy_id uuid default null, p_effective_from date default null,
  p_effective_to date default null, p_currency_code text default null,
  p_rule_description text default null, p_source_reference text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_policy hr.settlement_policy_versions%rowtype; v_version integer;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'settlement policy changes need all-branch scope' using errcode = '42501';
  end if;
  if p_effective_from is null or (p_effective_to is not null and p_effective_to < p_effective_from)
     or p_currency_code is null or p_currency_code !~ '^[A-Z]{3}$'
     or nullif(btrim(coalesce(p_rule_description,'')), '') is null
     or char_length(p_rule_description) > 4000
     or nullif(btrim(coalesce(p_source_reference,'')), '') is null
     or char_length(p_source_reference) > 500 then
    raise exception 'settlement policy dates, currency, rule and source are required' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('hr.settlement.policy.version', 0));
  if p_policy_id is null then
    select coalesce(max(version),0)+1 into v_version from hr.settlement_policy_versions;
    insert into hr.settlement_policy_versions(version,effective_from,effective_to,currency_code,
      rule_description,source_reference,prepared_by)
    values(v_version,p_effective_from,p_effective_to,p_currency_code,
      btrim(p_rule_description),btrim(p_source_reference),v_me) returning * into v_policy;
  else
    select * into v_policy from hr.settlement_policy_versions p where p.id=p_policy_id for update;
    if not found or v_policy.status <> 'draft' or v_policy.prepared_by <> v_me then
      raise exception 'only the preparer may update their own settlement draft' using errcode='42501';
    end if;
    update hr.settlement_policy_versions p set effective_from=p_effective_from,
      effective_to=p_effective_to,currency_code=p_currency_code,
      rule_description=btrim(p_rule_description),source_reference=btrim(p_source_reference)
    where p.id=p_policy_id returning * into v_policy;
  end if;
  perform identity.audit('hr.settlement.policy.draft','settlement_policy',v_policy.id,null,
    jsonb_build_object('version',v_policy.version,'effective_from',v_policy.effective_from,
      'effective_to',v_policy.effective_to,'currency_code',v_policy.currency_code,
      'source_reference',v_policy.source_reference),null);
  return jsonb_build_object('id',v_policy.id,'version',v_policy.version,'status',v_policy.status);
end;
$fn$;

create or replace function public.admin_hr_approve_settlement_policy(p_policy_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_policy hr.settlement_policy_versions%rowtype;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'settlement policy approval needs all-branch scope' using errcode='42501';
  end if;
  select * into v_policy from hr.settlement_policy_versions p where p.id=p_policy_id for update;
  if not found or v_policy.status <> 'draft' then
    raise exception 'only a draft settlement policy can be approved' using errcode='23514';
  end if;
  if v_policy.prepared_by = v_me then
    raise exception 'the policy preparer cannot approve it' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('hr.settlement.policy.approval', 0));
  update hr.settlement_policy_versions p set effective_to=v_policy.effective_from-1
    where p.status='approved' and p.effective_from < v_policy.effective_from
      and p.effective_to is null;
  if exists(select 1 from hr.settlement_policy_versions p where p.status='approved'
    and daterange(p.effective_from,coalesce(p.effective_to,'infinity'::date),'[]')
      && daterange(v_policy.effective_from,coalesce(v_policy.effective_to,'infinity'::date),'[]')) then
    raise exception 'settlement policy overlaps an approved version' using errcode='23P01';
  end if;
  update hr.settlement_policy_versions p set status='approved',approved_by=v_me,approved_at=now()
    where p.id=v_policy.id returning * into v_policy;
  perform identity.audit('hr.settlement.policy.approve','settlement_policy',v_policy.id,
    jsonb_build_object('status','draft'),jsonb_build_object('status','approved','version',v_policy.version),null);
  return jsonb_build_object('id',v_policy.id,'status',v_policy.status,'approved_by',v_policy.approved_by);
end;
$fn$;

create or replace function public.admin_hr_settlement_policies_for_case(p_case_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_me uuid; v_case hr.offboarding_cases%rowtype; v_date date;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_case from hr.offboarding_cases c where c.id=p_case_id;
  if not found then raise exception 'offboarding case not found' using errcode='P0002'; end if;
  perform hr.assert_staff_access(v_case.staff_id);
  v_date := coalesce(v_case.last_working_on,current_date);
  return jsonb_build_object('requested_by',v_me,'policies',coalesce((
    select jsonb_agg(jsonb_build_object('id',p.id,'version',p.version,
      'currency_code',p.currency_code,'source_reference',p.source_reference,
      'rule_description',p.rule_description,'effective_from',p.effective_from,
      'effective_to',p.effective_to) order by p.version desc)
    from hr.settlement_policy_versions p where p.status='approved'
      and p.effective_from <= v_date and (p.effective_to is null or p.effective_to >= v_date)
  ),'[]'::jsonb));
end;
$fn$;

create or replace function public.admin_hr_prepare_employee_settlement(
  p_case_id uuid, p_policy_id uuid, p_items jsonb, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_me uuid; v_case hr.offboarding_cases%rowtype; v_policy hr.settlement_policy_versions%rowtype;
  v_row jsonb; v_items jsonb := '[]'::jsonb; v_kind text; v_description text;
  v_amount numeric; v_credits numeric(12,2):=0; v_deductions numeric(12,2):=0;
  v_total integer; v_version integer; v_id uuid;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_case from hr.offboarding_cases c where c.id=p_case_id for update;
  if not found or v_case.status <> 'open' then
    raise exception 'an open offboarding case is required' using errcode='23514';
  end if;
  perform hr.assert_staff_access(v_case.staff_id);
  select * into v_policy from hr.settlement_policy_versions p
    where p.id=p_policy_id and p.status='approved';
  if not found or p_policy_id is null or not (coalesce(v_case.last_working_on,current_date)
    between v_policy.effective_from and coalesce(v_policy.effective_to,'infinity'::date)) then
    raise exception 'an approved, effective settlement policy is required' using errcode='22023';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) not between 1 and 100
     or char_length(coalesce(p_note,'')) > 1000 then
    raise exception 'settlement items or note are invalid' using errcode='22023';
  end if;
  for v_row in select value from jsonb_array_elements(p_items) loop
    v_kind := v_row->>'kind';
    v_description := btrim(coalesce(v_row->>'description',''));
    begin v_amount := (v_row->>'amount')::numeric; exception when others then
      raise exception 'settlement amount must be numeric' using errcode='22023'; end;
    if v_kind not in ('credit','deduction') or v_description = '' or char_length(v_description)>160
       or v_amount is null or v_amount <= 0 or v_amount > 9999999999.99
       or v_amount <> round(v_amount,2) then
      raise exception 'settlement line is invalid' using errcode='22023';
    end if;
    if v_kind='credit' then v_credits := v_credits+v_amount; else v_deductions := v_deductions+v_amount; end if;
    v_items := v_items || jsonb_build_array(jsonb_build_object(
      'kind',v_kind,'description',v_description,'amount',v_amount));
  end loop;
  if exists(select 1 from hr.employee_settlements s where s.case_id=p_case_id
    and s.status in ('draft','approved','paid')) then
    raise exception 'a settlement statement already exists for this case' using errcode='23505';
  end if;
  select coalesce(max(s.version),0)+1 into v_version from hr.employee_settlements s where s.case_id=p_case_id;
  insert into hr.employee_settlements(case_id,version,policy_version_id,currency_code,items,
    total_credits,total_deductions,net_amount,note,prepared_by)
  values(p_case_id,v_version,v_policy.id,v_policy.currency_code,v_items,
    v_credits,v_deductions,v_credits-v_deductions,left(btrim(coalesce(p_note,'')),1000),v_me)
  returning id into v_id;
  perform identity.audit('hr.settlement.prepare','employee_settlement',v_id,null,
    jsonb_build_object('case_id',p_case_id,'version',v_version,'currency_code',v_policy.currency_code,
      'total_credits',v_credits,'total_deductions',v_deductions,'net_amount',v_credits-v_deductions),null);
  return jsonb_build_object('id',v_id,'version',v_version,'status','draft',
    'total_credits',v_credits,'total_deductions',v_deductions,'net_amount',v_credits-v_deductions);
end;
$fn$;

create or replace function public.admin_hr_review_employee_settlement(
  p_settlement_id uuid, p_approve boolean, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_statement hr.employee_settlements%rowtype; v_case hr.offboarding_cases%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_statement from hr.employee_settlements s where s.id=p_settlement_id for update;
  if not found then raise exception 'settlement statement not found' using errcode='P0002'; end if;
  select * into v_case from hr.offboarding_cases c where c.id=v_statement.case_id;
  perform hr.assert_staff_access(v_case.staff_id);
  if v_case.status <> 'open' then raise exception 'only an open offboarding settlement can be reviewed' using errcode='23514'; end if;
  if v_statement.status <> 'draft' then raise exception 'only a draft statement can be reviewed' using errcode='23514'; end if;
  if v_statement.prepared_by=v_me then raise exception 'the settlement preparer cannot review it' using errcode='42501'; end if;
  if not p_approve and nullif(btrim(coalesce(p_note,'')),'') is null then
    raise exception 'a rejection explanation is required' using errcode='22023'; end if;
  update hr.employee_settlements s set status=case when p_approve then 'approved' else 'rejected' end,
    reviewed_by=v_me,reviewed_at=now(),review_note=left(btrim(coalesce(p_note,'')),1000)
  where s.id=p_settlement_id returning * into v_statement;
  perform identity.audit('hr.settlement.review','employee_settlement',v_statement.id,
    jsonb_build_object('status','draft'),jsonb_build_object('status',v_statement.status,'case_id',v_statement.case_id),null);
  return jsonb_build_object('id',v_statement.id,'status',v_statement.status,'reviewed_by',v_me);
end;
$fn$;

create or replace function public.admin_hr_pay_employee_settlement(
  p_settlement_id uuid, p_paid_on date, p_payment_reference text
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_statement hr.employee_settlements%rowtype; v_case hr.offboarding_cases%rowtype;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  select * into v_statement from hr.employee_settlements s where s.id=p_settlement_id for update;
  if not found then raise exception 'settlement statement not found' using errcode='P0002'; end if;
  select * into v_case from hr.offboarding_cases c where c.id=v_statement.case_id;
  perform hr.assert_staff_access(v_case.staff_id);
  if v_statement.status <> 'approved' then raise exception 'only an approved settlement can be marked paid' using errcode='23514'; end if;
  if v_me in (v_statement.prepared_by,v_statement.reviewed_by)
     or p_paid_on is null or nullif(btrim(coalesce(p_payment_reference,'')),'') is null
     or char_length(p_payment_reference)>200 then
    raise exception 'payment needs an independent finance user, date and reference' using errcode='42501';
  end if;
  update hr.employee_settlements s set status='paid',paid_by=v_me,paid_at=now(),
    paid_on=p_paid_on,payment_reference=btrim(p_payment_reference)
  where s.id=p_settlement_id returning * into v_statement;
  perform identity.audit('hr.settlement.payment.record','employee_settlement',v_statement.id,
    jsonb_build_object('status','approved'),jsonb_build_object('status','paid','paid_on',p_paid_on),null);
  return jsonb_build_object('id',v_statement.id,'status',v_statement.status,'paid_by',v_me);
end;
$fn$;

-- Extend the established case JSON without replacing its checklist behavior.
alter function hr.offboarding_case_json(uuid) rename to offboarding_case_json_legacy_settlement;
revoke all on function hr.offboarding_case_json_legacy_settlement(uuid) from public,anon,authenticated;
create or replace function hr.offboarding_case_json(p_case_id uuid)
returns jsonb language sql stable security definer set search_path='' as $fn$
  select hr.offboarding_case_json_legacy_settlement(p_case_id) || jsonb_build_object(
    'settlements',coalesce((select jsonb_agg(jsonb_build_object(
      'id',s.id,'version',s.version,'policy_version_id',s.policy_version_id,
      'currency_code',s.currency_code,'items',s.items,
      'total_credits',s.total_credits,'total_deductions',s.total_deductions,
      'net_amount',s.net_amount,'note',s.note,'status',s.status,
      'prepared_by',s.prepared_by,'prepared_by_name',maker.full_name,
      'reviewed_by',s.reviewed_by,'reviewed_by_name',reviewer.full_name,
      'review_note',s.review_note,'paid_by',s.paid_by,'paid_by_name',payer.full_name,
      'paid_on',s.paid_on,'payment_reference',s.payment_reference)
      order by s.version desc) from hr.employee_settlements s
      join identity.staff_members maker on maker.id=s.prepared_by
      left join identity.staff_members reviewer on reviewer.id=s.reviewed_by
      left join identity.staff_members payer on payer.id=s.paid_by
      where s.case_id=p_case_id),'[]'::jsonb));
$fn$;
revoke all on function hr.offboarding_case_json(uuid) from public,anon,authenticated;

-- Require a reviewed, source-backed statement before an offboarding case can
-- finalize. The checklist row is closed by this gate, not by a note alone.
alter function public.admin_hr_finalize_offboarding(uuid,date,text)
  rename to admin_hr_finalize_offboarding_legacy_settlement;
revoke all on function public.admin_hr_finalize_offboarding_legacy_settlement(uuid,date,text)
  from public,anon,authenticated;
create or replace function public.admin_hr_finalize_offboarding(
  p_case_id uuid, p_terminated_on date default null, p_note text default null
)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v_me uuid; v_case hr.offboarding_cases%rowtype; v_statement hr.employee_settlements%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_case from hr.offboarding_cases c where c.id=p_case_id for update;
  if not found then raise exception 'offboarding case not found' using errcode='P0002'; end if;
  perform hr.assert_staff_access(v_case.staff_id);
  if v_case.status <> 'open' then raise exception 'only an open offboarding case can be finalized' using errcode='23514'; end if;
  select * into v_statement from hr.employee_settlements s where s.case_id=p_case_id
    and s.status in ('approved','paid') order by s.version desc limit 1;
  if not found then raise exception 'an independently approved settlement statement is required' using errcode='23514'; end if;
  if exists(select 1 from hr.offboarding_steps s where s.case_id=p_case_id
    and s.code in ('manager_review','hr_review','finance_review','obligations') and s.status='pending') then
    raise exception 'the offboarding checklist still has pending steps' using errcode='23514';
  end if;
  perform public.admin_hr_set_offboarding_step(p_case_id,'final_settlement','done',
    'Settlement statement v'||v_statement.version||' approved.');
  return public.admin_hr_finalize_offboarding_legacy_settlement(p_case_id,p_terminated_on,p_note);
end;
$fn$;

revoke all on function public.admin_hr_settlement_policy_history() from public,anon;
grant execute on function public.admin_hr_settlement_policy_history() to authenticated;
revoke all on function public.admin_hr_save_settlement_policy_draft(uuid,date,date,text,text,text) from public,anon;
grant execute on function public.admin_hr_save_settlement_policy_draft(uuid,date,date,text,text,text) to authenticated;
revoke all on function public.admin_hr_approve_settlement_policy(uuid) from public,anon;
grant execute on function public.admin_hr_approve_settlement_policy(uuid) to authenticated;
revoke all on function public.admin_hr_settlement_policies_for_case(uuid) from public,anon;
grant execute on function public.admin_hr_settlement_policies_for_case(uuid) to authenticated;
revoke all on function public.admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text) from public,anon;
grant execute on function public.admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text) to authenticated;
revoke all on function public.admin_hr_review_employee_settlement(uuid,boolean,text) from public,anon;
grant execute on function public.admin_hr_review_employee_settlement(uuid,boolean,text) to authenticated;
revoke all on function public.admin_hr_pay_employee_settlement(uuid,date,text) from public,anon;
grant execute on function public.admin_hr_pay_employee_settlement(uuid,date,text) to authenticated;
revoke all on function public.admin_hr_finalize_offboarding(uuid,date,text) from public,anon;
grant execute on function public.admin_hr_finalize_offboarding(uuid,date,text) to authenticated;
comment on table hr.settlement_policy_versions is
  'Versioned company settlement instructions with source references; no automatic statutory or company formula is activated.';
comment on table hr.employee_settlements is
  'Itemized manually prepared settlement with independent review and separately recorded payment evidence.';
notify pgrst,'reload schema';
commit;
