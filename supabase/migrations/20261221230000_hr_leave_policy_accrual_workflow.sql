-- Versioned leave rules use company/legal references supplied by HR. Nothing is
-- seeded or activated by this migration. Each balance accrual is an explicit,
-- idempotent action under an independently approved rule version.
begin;

create table if not exists hr.leave_policy_versions (
  id uuid primary key default extensions.gen_random_uuid(),
  leave_type_id uuid not null references hr.leave_types(id) on delete restrict,
  version integer not null check (version > 0),
  effective_from date not null,
  effective_to date,
  annual_entitlement_days numeric(6,2) not null check (
    annual_entitlement_days between 0 and 3650
  ),
  accrual_method text not null check (
    accrual_method in ('annual_upfront', 'service_day_prorated', 'manual')
  ),
  carryover_cap_days numeric(6,2) not null check (
    carryover_cap_days between 0 and 3650
  ),
  day_count_basis text not null check (
    day_count_basis in ('calendar_days', 'published_workdays')
  ),
  source_reference text not null check (btrim(source_reference) <> ''),
  note text not null default '',
  status text not null default 'draft' check (status in ('draft', 'approved')),
  prepared_by uuid not null references identity.staff_members(id) on delete restrict,
  prepared_at timestamptz not null default now(),
  approved_by uuid references identity.staff_members(id) on delete restrict,
  approved_at timestamptz,
  unique (leave_type_id, version),
  constraint ck_hr_leave_policy_dates check (
    effective_to is null or effective_to >= effective_from
  ),
  constraint ck_hr_leave_policy_approval check (
    (status = 'draft' and approved_by is null and approved_at is null)
    or (status = 'approved' and approved_by is not null
      and approved_at is not null and approved_by <> prepared_by)
  )
);

create index if not exists ix_hr_leave_policy_effective
  on hr.leave_policy_versions (leave_type_id, effective_from desc)
  where status = 'approved';

create table if not exists hr.leave_accrual_runs (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  leave_type_id uuid not null references hr.leave_types(id) on delete restrict,
  year integer not null check (year between 2000 and 2100),
  policy_version_id uuid not null references hr.leave_policy_versions(id) on delete restrict,
  earned_days numeric(6,2) not null check (earned_days >= 0),
  carried_days numeric(6,2) not null check (carried_days >= 0),
  created_by uuid not null references identity.staff_members(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (staff_id, leave_type_id, year)
);

alter table hr.leave_policy_versions enable row level security;
alter table hr.leave_accrual_runs enable row level security;
revoke all on table hr.leave_policy_versions, hr.leave_accrual_runs
  from public, anon, authenticated;

alter table hr.leave_requests add column if not exists charged_days integer;
update hr.leave_requests
   set charged_days = (ends_on - starts_on + 1)
 where charged_days is null;

create or replace function hr.leave_days_for_request(
  p_staff_id uuid,
  p_leave_type_id uuid,
  p_starts_on date,
  p_ends_on date
)
returns integer
language sql
stable
security definer
set search_path = ''
as $fn$
  with requested_days as (
    select p_starts_on + day_offset as day_on
      from generate_series(0, p_ends_on - p_starts_on) day_offset
  )
  select coalesce(sum(case
    when coalesce(policy.day_count_basis, 'calendar_days') = 'calendar_days' then 1
    when exists (
      select 1
        from hr.work_schedules s
       where s.staff_id = p_staff_id
         and s.status = 'published'
         and (s.scheduled_start at time zone hr.business_time_zone())::date = d.day_on
    ) then 1
    else 0
  end), 0)::integer
    from requested_days d
    left join lateral (
      select p.day_count_basis
        from hr.leave_policy_versions p
       where p.leave_type_id = p_leave_type_id
         and p.status = 'approved'
         and p.effective_from <= d.day_on
         and (p.effective_to is null or p.effective_to >= d.day_on)
       order by p.effective_from desc, p.version desc
       limit 1
    ) policy on true;
$fn$;
revoke all on function hr.leave_days_for_request(uuid, uuid, date, date)
  from public, anon, authenticated;

create or replace function hr.fill_leave_request_charge_days()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.charged_days is null then
    new.charged_days := hr.leave_days_for_request(
      new.staff_id, new.leave_type_id, new.starts_on, new.ends_on);
  end if;
  if new.charged_days <= 0 then
    raise exception 'leave interval contains no chargeable days'
      using errcode = '22023';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.fill_leave_request_charge_days()
  from public, anon, authenticated;
drop trigger if exists tr_hr_leave_request_charge_days on hr.leave_requests;
create trigger tr_hr_leave_request_charge_days
  before insert on hr.leave_requests
  for each row execute function hr.fill_leave_request_charge_days();
alter table hr.leave_requests alter column charged_days set not null;
alter table hr.leave_requests add constraint ck_hr_leave_charged_days_positive
  check (charged_days > 0);

create or replace function public.admin_hr_leave_policy_history()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policies jsonb;
  v_types jsonb;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'leave policy history needs all-branch scope'
      using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', t.id, 'code', t.code, 'name_ar', t.name_ar, 'name_en', t.name_en,
    'tracks_balance', t.tracks_balance, 'is_active', t.is_active
  ) order by t.name_en), '[]'::jsonb)
    into v_types from hr.leave_types t;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id, 'leave_type_id', p.leave_type_id,
    'leave_type_name_ar', t.name_ar, 'leave_type_name_en', t.name_en,
    'version', p.version, 'effective_from', p.effective_from,
    'effective_to', p.effective_to,
    'annual_entitlement_days', p.annual_entitlement_days,
    'accrual_method', p.accrual_method,
    'carryover_cap_days', p.carryover_cap_days,
    'day_count_basis', p.day_count_basis,
    'source_reference', p.source_reference, 'note', p.note,
    'status', p.status, 'prepared_by', p.prepared_by,
    'prepared_by_name', maker.full_name, 'prepared_at', p.prepared_at,
    'approved_by', p.approved_by, 'approved_by_name', checker.full_name,
    'approved_at', p.approved_at
  ) order by t.name_en, p.version desc), '[]'::jsonb)
    into v_policies
    from hr.leave_policy_versions p
    join hr.leave_types t on t.id = p.leave_type_id
    join identity.staff_members maker on maker.id = p.prepared_by
    left join identity.staff_members checker on checker.id = p.approved_by;
  return jsonb_build_object(
    'leave_types', v_types, 'policies', v_policies, 'requested_by', v_me);
end;
$fn$;

create or replace function public.admin_hr_save_leave_policy_draft(
  p_policy_id uuid default null,
  p_leave_type_id uuid default null,
  p_effective_from date default null,
  p_effective_to date default null,
  p_annual_entitlement_days numeric default null,
  p_accrual_method text default null,
  p_carryover_cap_days numeric default null,
  p_day_count_basis text default null,
  p_source_reference text default null,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policy hr.leave_policy_versions%rowtype;
  v_type hr.leave_types%rowtype;
  v_version integer;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'leave policy changes need all-branch scope'
      using errcode = '42501';
  end if;
  if p_effective_from is null or (p_effective_to is not null
      and p_effective_to < p_effective_from) then
    raise exception 'invalid leave policy effective dates' using errcode = '22023';
  end if;
  if p_annual_entitlement_days is null
     or p_annual_entitlement_days not between 0 and 3650
     or p_carryover_cap_days is null
     or p_carryover_cap_days not between 0 and 3650 then
    raise exception 'leave entitlement and carryover cap are required'
      using errcode = '22023';
  end if;
  if p_accrual_method not in ('annual_upfront', 'service_day_prorated', 'manual')
     or p_day_count_basis not in ('calendar_days', 'published_workdays') then
    raise exception 'unsupported leave accrual or day-count method'
      using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_source_reference, '')), '') is null
     or char_length(p_source_reference) > 500 then
    raise exception 'a leave policy source reference is required'
      using errcode = '22023';
  end if;
  if char_length(coalesce(p_note, '')) > 1000 then
    raise exception 'leave policy note is too long' using errcode = '22023';
  end if;
  select * into v_type from hr.leave_types t
   where t.id = p_leave_type_id;
  if not found then
    raise exception 'leave type not found' using errcode = 'P0002';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(
    'hr.leave.policy.version:' || p_leave_type_id::text, 0));
  if p_policy_id is null then
    select coalesce(max(p.version), 0) + 1 into v_version
      from hr.leave_policy_versions p where p.leave_type_id = p_leave_type_id;
    insert into hr.leave_policy_versions (
      leave_type_id, version, effective_from, effective_to,
      annual_entitlement_days, accrual_method, carryover_cap_days,
      day_count_basis, source_reference, note, prepared_by
    ) values (
      p_leave_type_id, v_version, p_effective_from, p_effective_to,
      p_annual_entitlement_days, p_accrual_method, p_carryover_cap_days,
      p_day_count_basis, btrim(p_source_reference),
      left(btrim(coalesce(p_note, '')), 1000), v_me
    ) returning * into v_policy;
  else
    select * into v_policy from hr.leave_policy_versions p
     where p.id = p_policy_id for update;
    if not found or v_policy.status <> 'draft' or v_policy.prepared_by <> v_me
       or v_policy.leave_type_id <> p_leave_type_id then
      raise exception 'only the policy preparer may update their own draft'
        using errcode = '42501';
    end if;
    update hr.leave_policy_versions p
       set effective_from = p_effective_from,
           effective_to = p_effective_to,
           annual_entitlement_days = p_annual_entitlement_days,
           accrual_method = p_accrual_method,
           carryover_cap_days = p_carryover_cap_days,
           day_count_basis = p_day_count_basis,
           source_reference = btrim(p_source_reference),
           note = left(btrim(coalesce(p_note, '')), 1000)
     where p.id = p_policy_id returning * into v_policy;
  end if;

  perform identity.audit(
    'hr.leave.policy.draft', 'leave_policy', v_policy.id, null,
    jsonb_build_object('leave_type_id', v_policy.leave_type_id,
      'version', v_policy.version, 'effective_from', v_policy.effective_from,
      'effective_to', v_policy.effective_to,
      'annual_entitlement_days', v_policy.annual_entitlement_days,
      'accrual_method', v_policy.accrual_method,
      'carryover_cap_days', v_policy.carryover_cap_days,
      'day_count_basis', v_policy.day_count_basis,
      'source_reference', v_policy.source_reference), null);
  return jsonb_build_object('id', v_policy.id, 'version', v_policy.version,
    'status', v_policy.status);
end;
$fn$;

create or replace function public.admin_hr_approve_leave_policy(p_policy_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policy hr.leave_policy_versions%rowtype;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'leave policy approval needs all-branch scope'
      using errcode = '42501';
  end if;
  select * into v_policy from hr.leave_policy_versions p
   where p.id = p_policy_id for update;
  if not found or v_policy.status <> 'draft' then
    raise exception 'only a draft leave policy can be approved'
      using errcode = '23514';
  end if;
  if v_policy.prepared_by = v_me then
    raise exception 'the policy preparer cannot approve it' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(
    'hr.leave.policy.approval:' || v_policy.leave_type_id::text, 0));

  update hr.leave_policy_versions p
     set effective_to = v_policy.effective_from - 1
   where p.leave_type_id = v_policy.leave_type_id
     and p.status = 'approved'
     and p.effective_from < v_policy.effective_from
     and p.effective_to is null;
  if exists (
    select 1 from hr.leave_policy_versions p
     where p.leave_type_id = v_policy.leave_type_id
       and p.status = 'approved'
       and daterange(p.effective_from,
             coalesce(p.effective_to, 'infinity'::date), '[]')
           && daterange(v_policy.effective_from,
             coalesce(v_policy.effective_to, 'infinity'::date), '[]')
  ) then
    raise exception 'leave policy overlaps an approved version'
      using errcode = '23P01';
  end if;

  update hr.leave_policy_versions p
     set status = 'approved', approved_by = v_me, approved_at = now()
   where p.id = v_policy.id returning * into v_policy;
  perform identity.audit(
    'hr.leave.policy.approve', 'leave_policy', v_policy.id,
    jsonb_build_object('status', 'draft'),
    jsonb_build_object('status', 'approved', 'version', v_policy.version,
      'leave_type_id', v_policy.leave_type_id,
      'source_reference', v_policy.source_reference), null);
  return jsonb_build_object('id', v_policy.id, 'version', v_policy.version,
    'status', v_policy.status, 'approved_by', v_policy.approved_by,
    'approved_at', v_policy.approved_at);
end;
$fn$;

create or replace function public.admin_hr_apply_leave_accrual(
  p_leave_type_id uuid,
  p_year integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_year_start date;
  v_year_end date;
  v_year_days integer;
  v_policy hr.leave_policy_versions%rowtype;
  v_staff record;
  v_service_start date;
  v_service_end date;
  v_service_days integer;
  v_earned numeric(6,2);
  v_carried numeric(6,2);
  v_added integer := 0;
  v_skipped integer := 0;
  v_inserted uuid;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'leave accrual needs all-branch scope' using errcode = '42501';
  end if;
  if p_year is null or p_year < 2000 or p_year > extract(year from current_date)::integer then
    raise exception 'leave accrual year must be current or historical'
      using errcode = '22023';
  end if;
  v_year_start := make_date(p_year, 1, 1);
  v_year_end := make_date(p_year, 12, 31);
  v_year_days := v_year_end - v_year_start + 1;
  perform pg_advisory_xact_lock(hashtextextended(
    'hr.leave.accrual:' || p_leave_type_id::text || ':' || p_year::text, 0));

  select * into v_policy from hr.leave_policy_versions p
   where p.leave_type_id = p_leave_type_id and p.status = 'approved'
     and p.effective_from <= v_year_start
     and (p.effective_to is null or p.effective_to >= v_year_end)
   order by p.effective_from desc, p.version desc limit 1;
  if not found then
    raise exception 'no approved leave policy covers the complete year'
      using errcode = '22023';
  end if;
  if v_policy.accrual_method = 'manual' then
    raise exception 'the approved leave policy requires manual balance entry'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from hr.leave_types t
     where t.id = p_leave_type_id and t.tracks_balance
  ) then
    raise exception 'leave accrual requires a balance-tracked leave type'
      using errcode = '22023';
  end if;

  for v_staff in
    select e.staff_id, e.hired_on, e.terminated_on
      from hr.employment_records e
     where e.hired_on is not null
       and e.hired_on <= v_year_end
       and (e.terminated_on is null or e.terminated_on >= v_year_start)
     order by e.staff_id
  loop
    if exists (select 1 from hr.leave_balances b
      where b.staff_id = v_staff.staff_id
        and b.leave_type_id = p_leave_type_id and b.year = p_year) then
      v_skipped := v_skipped + 1;
      continue;
    end if;

    v_service_start := greatest(v_year_start, v_staff.hired_on);
    v_service_end := least(v_year_end, coalesce(v_staff.terminated_on, v_year_end));
    v_service_days := v_service_end - v_service_start + 1;
    v_earned := case v_policy.accrual_method
      when 'annual_upfront' then v_policy.annual_entitlement_days
      when 'service_day_prorated' then round(
        v_policy.annual_entitlement_days * v_service_days / v_year_days, 2)
      else 0
    end;
    select least(v_policy.carryover_cap_days,
      greatest(coalesce(b.entitled_days - b.used_days, 0), 0))
      into v_carried
      from (select 1) seed
      left join hr.leave_balances b on b.staff_id = v_staff.staff_id
       and b.leave_type_id = p_leave_type_id and b.year = p_year - 1;
    v_carried := coalesce(v_carried, 0);

    insert into hr.leave_balances (staff_id, leave_type_id, year, entitled_days)
    values (v_staff.staff_id, p_leave_type_id, p_year, round(v_earned + v_carried, 2))
    on conflict (staff_id, leave_type_id, year) do nothing
    returning staff_id into v_inserted;
    if v_inserted is null then
      v_skipped := v_skipped + 1;
      continue;
    end if;
    insert into hr.leave_accrual_runs (
      staff_id, leave_type_id, year, policy_version_id,
      earned_days, carried_days, created_by
    ) values (
      v_staff.staff_id, p_leave_type_id, p_year, v_policy.id,
      v_earned, v_carried, v_me
    );
    v_inserted := null;
    v_added := v_added + 1;
  end loop;

  perform identity.audit(
    'hr.leave.accrual.apply', 'leave_policy', v_policy.id, null,
    jsonb_build_object('leave_type_id', p_leave_type_id,
      'year', p_year, 'policy_version', v_policy.version,
      'applied_count', v_added, 'skipped_existing_balance_count', v_skipped), null);
  return jsonb_build_object('leave_type_id', p_leave_type_id,
    'year', p_year, 'policy_version', v_policy.version,
    'applied_count', v_added, 'skipped_existing_balance_count', v_skipped);
end;
$fn$;

create or replace function public.hr_request_leave(
  p_leave_type_id uuid,
  p_starts_on date,
  p_ends_on date,
  p_reason text default null,
  p_supporting_document text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_type hr.leave_types%rowtype;
  v_days integer;
  v_year integer;
  v_balance hr.leave_balances%rowtype;
  v_id uuid;
begin
  v_me := hr.require_staff();
  if p_starts_on is null or p_ends_on is null or p_ends_on < p_starts_on then
    raise exception 'invalid leave dates' using errcode = '22023';
  end if;
  if p_ends_on - p_starts_on > 366 then
    raise exception 'leave request is too long' using errcode = '22023';
  end if;
  select * into v_type from hr.leave_types t
   where t.id = p_leave_type_id and t.is_active;
  if not found then raise exception 'leave type not found' using errcode = 'P0002'; end if;
  if v_type.requires_document
     and nullif(btrim(coalesce(p_supporting_document, '')), '') is null then
    raise exception 'this leave type requires a supporting document'
      using errcode = '22023';
  end if;
  v_days := hr.leave_days_for_request(v_me, p_leave_type_id, p_starts_on, p_ends_on);
  if v_days <= 0 then
    raise exception 'leave interval contains no chargeable days' using errcode = '22023';
  end if;
  v_year := extract(year from p_starts_on)::integer;
  if v_type.tracks_balance then
    select * into v_balance from hr.leave_balances b
     where b.staff_id = v_me and b.leave_type_id = p_leave_type_id
       and b.year = v_year for update;
    if not found then
      raise exception 'leave balance is not configured for this year' using errcode = '22023';
    end if;
    if v_balance.used_days + v_days > v_balance.entitled_days then
      raise exception 'insufficient leave balance' using errcode = '22023';
    end if;
  end if;
  insert into hr.leave_requests (
    staff_id, leave_type_id, starts_on, ends_on, charged_days,
    reason, supporting_document, requested_by
  ) values (
    v_me, p_leave_type_id, p_starts_on, p_ends_on, v_days,
    left(btrim(coalesce(p_reason, '')), 1000),
    left(btrim(coalesce(p_supporting_document, '')), 500), v_me
  ) returning id into v_id;
  perform identity.audit('hr.leave.request', 'leave_request', v_id, null,
    jsonb_build_object('leave_type_id', p_leave_type_id,
      'starts_on', p_starts_on, 'ends_on', p_ends_on, 'days', v_days), null);
  return jsonb_build_object('id', v_id, 'status', 'pending',
    'days', v_days, 'leave_type_id', p_leave_type_id);
end;
$fn$;

create or replace function public.admin_hr_leave_requests(
  p_status text default null,
  p_staff_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_self boolean;
  v_status text := nullif(btrim(coalesce(p_status, '')), '');
begin
  v_me := hr.require_staff();
  v_self := p_staff_id = v_me;
  if not v_self and not (identity.has_permission('hr.leave.review')
      or identity.has_permission('hr.employee.read')) then
    raise exception 'missing permission: hr.leave.review' using errcode = '42501';
  end if;
  if p_staff_id is not null then perform hr.assert_staff_access(p_staff_id); end if;
  if v_status is not null and v_status not in
     ('pending','approved','rejected','cancelled') then
    raise exception 'invalid leave status' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id, 'staff_id', l.staff_id, 'staff_name', sm.full_name,
      'leave_type_id', l.leave_type_id, 'type_name_ar', t.name_ar,
      'type_name_en', t.name_en, 'is_paid', t.is_paid,
      'tracks_balance', t.tracks_balance, 'starts_on', l.starts_on,
      'ends_on', l.ends_on, 'days', l.charged_days, 'reason', l.reason,
      'supporting_document', l.supporting_document, 'status', l.status,
      'requested_by_name', rb.full_name, 'reviewed_by_name', rv.full_name,
      'reviewed_at', l.reviewed_at, 'reviewed_at_local', hr.fmt_ts(l.reviewed_at),
      'review_note', l.review_note, 'created_at', l.created_at,
      'created_at_local', hr.fmt_ts(l.created_at),
      'balance', case when t.tracks_balance then (
        select jsonb_build_object('year', b.year,
          'entitled_days', b.entitled_days, 'used_days', b.used_days,
          'remaining_days', b.entitled_days - b.used_days)
          from hr.leave_balances b where b.staff_id = l.staff_id
            and b.leave_type_id = l.leave_type_id
            and b.year = extract(year from l.starts_on)::integer
      ) else null end
    ) order by l.created_at desc)
    from hr.leave_requests l
    join identity.staff_members sm on sm.id = l.staff_id
    join hr.leave_types t on t.id = l.leave_type_id
    left join identity.staff_members rb on rb.id = l.requested_by
    left join identity.staff_members rv on rv.id = l.reviewed_by
    where (v_status is null or l.status = v_status)
      and (p_staff_id is null or l.staff_id = p_staff_id)
      and (p_staff_id is not null or hr.can_access_staff(l.staff_id))
  ), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_review_leave(
  p_request_id uuid,
  p_approve boolean,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_req hr.leave_requests%rowtype;
  v_type hr.leave_types%rowtype;
  v_balance hr.leave_balances%rowtype;
  v_days integer;
  v_note text := left(btrim(coalesce(p_note, '')), 500);
begin
  v_me := hr.require_permission('hr.leave.review');
  select * into v_req from hr.leave_requests r
   where r.id = p_request_id for update;
  if not found then raise exception 'leave request not found' using errcode = 'P0002'; end if;
  if v_req.status <> 'pending' then
    raise exception 'leave request is already reviewed' using errcode = '23514';
  end if;
  perform hr.assert_staff_access(v_req.staff_id);
  if v_req.requested_by = v_me or v_req.staff_id = v_me then
    raise exception 'you cannot approve your own leave request' using errcode = '42501';
  end if;
  select * into v_type from hr.leave_types t where t.id = v_req.leave_type_id;
  v_days := v_req.charged_days;
  if not p_approve then
    update hr.leave_requests set status = 'rejected', reviewed_by = v_me,
      reviewed_at = now(), review_note = v_note where id = v_req.id;
    perform identity.audit('hr.leave.reject', 'leave_request', v_req.id,
      jsonb_build_object('status', 'pending'),
      jsonb_build_object('status', 'rejected', 'note', v_note), null);
    return jsonb_build_object('id', v_req.id, 'status', 'rejected');
  end if;
  if v_type.tracks_balance then
    select * into v_balance from hr.leave_balances b
     where b.staff_id = v_req.staff_id and b.leave_type_id = v_req.leave_type_id
       and b.year = extract(year from v_req.starts_on)::integer for update;
    if not found then
      raise exception 'leave balance is not configured for this year' using errcode = '22023';
    end if;
    if v_balance.used_days + v_days > v_balance.entitled_days then
      raise exception 'insufficient leave balance' using errcode = '22023';
    end if;
    update hr.leave_balances set used_days = used_days + v_days
     where staff_id = v_req.staff_id and leave_type_id = v_req.leave_type_id
       and year = v_balance.year;
  end if;
  update hr.leave_requests set status = 'approved', reviewed_by = v_me,
    reviewed_at = now(), review_note = v_note where id = v_req.id;
  perform identity.audit('hr.leave.approve', 'leave_request', v_req.id,
    jsonb_build_object('status', 'pending'),
    jsonb_build_object('status', 'approved', 'days', v_days,
      'tracked_balance', v_type.tracks_balance, 'note', v_note), null);
  return jsonb_build_object('id', v_req.id, 'status', 'approved', 'days', v_days);
end;
$fn$;

-- Keep employee-file branch and field permissions in the existing RPC, while
-- making its leave day display use the immutable charged-days snapshot.
alter function public.admin_hr_employee(uuid)
  rename to admin_hr_employee_legacy_leave_days;
revoke all on function public.admin_hr_employee_legacy_leave_days(uuid)
  from public, anon, authenticated;
create or replace function public.admin_hr_employee(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
  v_leave jsonb;
begin
  v_result := public.admin_hr_employee_legacy_leave_days(p_staff_id);
  if jsonb_typeof(v_result -> 'leave') = 'array' then
    select coalesce(jsonb_agg(
      row_value || jsonb_build_object('days', coalesce(lr.charged_days,
        lr.ends_on - lr.starts_on + 1)) order by lr.starts_on desc), '[]'::jsonb)
      into v_leave
      from jsonb_array_elements(v_result -> 'leave') row_value
      join hr.leave_requests lr on lr.id = (row_value ->> 'id')::uuid;
    v_result := jsonb_set(v_result, '{leave}', v_leave, true);
  end if;
  return v_result;
end;
$fn$;

revoke all on function public.admin_hr_leave_policy_history()
  from public, anon;
grant execute on function public.admin_hr_leave_policy_history()
  to authenticated;
revoke all on function public.admin_hr_save_leave_policy_draft(
  uuid, uuid, date, date, numeric, text, numeric, text, text, text)
  from public, anon;
grant execute on function public.admin_hr_save_leave_policy_draft(
  uuid, uuid, date, date, numeric, text, numeric, text, text, text)
  to authenticated;
revoke all on function public.admin_hr_approve_leave_policy(uuid)
  from public, anon;
grant execute on function public.admin_hr_approve_leave_policy(uuid)
  to authenticated;
revoke all on function public.admin_hr_apply_leave_accrual(uuid, integer)
  from public, anon;
grant execute on function public.admin_hr_apply_leave_accrual(uuid, integer)
  to authenticated;
revoke all on function public.hr_request_leave(uuid, date, date, text, text)
  from public, anon;
grant execute on function public.hr_request_leave(uuid, date, date, text, text)
  to authenticated;
revoke all on function public.admin_hr_leave_requests(text, uuid)
  from public, anon;
grant execute on function public.admin_hr_leave_requests(text, uuid)
  to authenticated;
revoke all on function public.admin_hr_review_leave(uuid, boolean, text)
  from public, anon;
grant execute on function public.admin_hr_review_leave(uuid, boolean, text)
  to authenticated;
revoke all on function public.admin_hr_employee(uuid) from public, anon;
grant execute on function public.admin_hr_employee(uuid) to authenticated;

comment on table hr.leave_policy_versions is
  'Sourced, independently approved leave entitlement/accrual/day-count/carryover versions; no policy is seeded.';
comment on table hr.leave_accrual_runs is
  'Idempotent leave balance accrual ledger by employee, leave type and year.';
comment on function public.admin_hr_apply_leave_accrual(uuid, integer) is
  'Explicitly applies one complete-year approved leave policy. Existing manual balances are preserved and skipped.';
commit;

