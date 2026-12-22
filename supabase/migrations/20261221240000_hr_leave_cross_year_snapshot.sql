-- Preserve the charged leave days by calendar year so cross-year requests are
-- validated, approved, listed and refunded against the same immutable ledger.
begin;

alter table hr.leave_requests
  add column if not exists charged_days_by_year jsonb;

-- Keep the historical balance behavior: before this migration every charged
-- request was checked against and debited from its start year.
update hr.leave_requests
   set charged_days_by_year = jsonb_build_object(
     extract(year from starts_on)::integer::text, charged_days)
 where charged_days_by_year is null;

alter table hr.leave_requests
  alter column charged_days_by_year set default '{}'::jsonb,
  alter column charged_days_by_year set not null;
alter table hr.leave_requests
  drop constraint if exists ck_hr_leave_days_by_year_object;
alter table hr.leave_requests
  add constraint ck_hr_leave_days_by_year_object
  check (jsonb_typeof(charged_days_by_year) = 'object');

create or replace function hr.leave_request_days_by_year(
  p_staff_id uuid,
  p_leave_type_id uuid,
  p_starts_on date,
  p_ends_on date
)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(jsonb_object_agg(year_on::text, charged_days), '{}'::jsonb)
    from (
      select year_on,
        hr.leave_days_for_request(
          p_staff_id, p_leave_type_id,
          greatest(p_starts_on, make_date(year_on, 1, 1)),
          least(p_ends_on, make_date(year_on, 12, 31))
        ) as charged_days
        from generate_series(
          extract(year from p_starts_on)::integer,
          extract(year from p_ends_on)::integer
        ) as year_on
    ) yearly
   where charged_days > 0;
$fn$;
revoke all on function hr.leave_request_days_by_year(uuid, uuid, date, date)
  from public, anon, authenticated;

create or replace function hr.fill_leave_request_charge_days()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_days_by_year jsonb;
begin
  v_days_by_year := hr.leave_request_days_by_year(
    new.staff_id, new.leave_type_id, new.starts_on, new.ends_on);
  select coalesce(sum(value::integer), 0)::integer into new.charged_days
    from jsonb_each_text(v_days_by_year);
  new.charged_days_by_year := v_days_by_year;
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
  before insert or update of staff_id, leave_type_id, starts_on, ends_on
  on hr.leave_requests
  for each row execute function hr.fill_leave_request_charge_days();

-- Replace the policy draft writer only to reject NULL enum arguments as well
-- as unsupported values. The existing maker/checker and audit rules remain.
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
  if p_accrual_method is null
     or p_accrual_method not in ('annual_upfront', 'service_day_prorated', 'manual')
     or p_day_count_basis is null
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
  select * into v_type from hr.leave_types t where t.id = p_leave_type_id;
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
  v_days_by_year jsonb;
  v_days integer;
  v_balance hr.leave_balances%rowtype;
  v_year record;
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
  v_days_by_year := hr.leave_request_days_by_year(
    v_me, p_leave_type_id, p_starts_on, p_ends_on);
  select coalesce(sum(value::integer), 0)::integer into v_days
    from jsonb_each_text(v_days_by_year);
  if v_days <= 0 then
    raise exception 'leave interval contains no chargeable days' using errcode = '22023';
  end if;
  if v_type.tracks_balance then
    for v_year in
      select key::integer as year_on, value::integer as days_on
        from jsonb_each_text(v_days_by_year) order by key::integer
    loop
      select * into v_balance from hr.leave_balances b
       where b.staff_id = v_me and b.leave_type_id = p_leave_type_id
         and b.year = v_year.year_on for update;
      if not found then
        raise exception 'leave balance is not configured for year %', v_year.year_on
          using errcode = '22023';
      end if;
      if v_balance.used_days + v_year.days_on > v_balance.entitled_days then
        raise exception 'insufficient leave balance for year %', v_year.year_on
          using errcode = '22023';
      end if;
    end loop;
  end if;
  insert into hr.leave_requests (
    staff_id, leave_type_id, starts_on, ends_on, charged_days,
    charged_days_by_year, reason, supporting_document, requested_by
  ) values (
    v_me, p_leave_type_id, p_starts_on, p_ends_on, v_days,
    v_days_by_year, left(btrim(coalesce(p_reason, '')), 1000),
    left(btrim(coalesce(p_supporting_document, '')), 500), v_me
  ) returning id into v_id;
  perform identity.audit('hr.leave.request', 'leave_request', v_id, null,
    jsonb_build_object('leave_type_id', p_leave_type_id,
      'starts_on', p_starts_on, 'ends_on', p_ends_on, 'days', v_days,
      'days_by_year', v_days_by_year), null);
  return jsonb_build_object('id', v_id, 'status', 'pending',
    'days', v_days, 'days_by_year', v_days_by_year,
    'leave_type_id', p_leave_type_id);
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
      'ends_on', l.ends_on, 'days', l.charged_days,
      'days_by_year', l.charged_days_by_year,
      'reason', l.reason, 'supporting_document', l.supporting_document,
      'status', l.status, 'requested_by_name', rb.full_name,
      'reviewed_by_name', rv.full_name, 'reviewed_at', l.reviewed_at,
      'reviewed_at_local', hr.fmt_ts(l.reviewed_at),
      'review_note', l.review_note, 'created_at', l.created_at,
      'created_at_local', hr.fmt_ts(l.created_at),
      'balance', (
        select jsonb_build_object('year', b.year,
          'entitled_days', b.entitled_days, 'used_days', b.used_days,
          'remaining_days', b.entitled_days - b.used_days)
          from hr.leave_balances b where b.staff_id = l.staff_id
            and b.leave_type_id = l.leave_type_id
            and b.year = extract(year from l.starts_on)::integer
      ),
      'balances_by_year', coalesce((
        select jsonb_object_agg(b.year::text, jsonb_build_object(
          'year', b.year, 'entitled_days', b.entitled_days,
          'used_days', b.used_days,
          'remaining_days', b.entitled_days - b.used_days))
          from hr.leave_balances b
          join jsonb_each_text(l.charged_days_by_year) dy
            on b.year = dy.key::integer
         where b.staff_id = l.staff_id and b.leave_type_id = l.leave_type_id
      ), '{}'::jsonb)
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
  v_year record;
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
    for v_year in
      select key::integer as year_on, value::integer as days_on
        from jsonb_each_text(v_req.charged_days_by_year) order by key::integer
    loop
      select * into v_balance from hr.leave_balances b
       where b.staff_id = v_req.staff_id and b.leave_type_id = v_req.leave_type_id
         and b.year = v_year.year_on for update;
      if not found then
        raise exception 'leave balance is not configured for year %', v_year.year_on
          using errcode = '22023';
      end if;
      if v_balance.used_days + v_year.days_on > v_balance.entitled_days then
        raise exception 'insufficient leave balance for year %', v_year.year_on
          using errcode = '22023';
      end if;
      update hr.leave_balances set used_days = used_days + v_year.days_on
       where staff_id = v_req.staff_id and leave_type_id = v_req.leave_type_id
         and year = v_year.year_on;
    end loop;
  end if;
  update hr.leave_requests set status = 'approved', reviewed_by = v_me,
    reviewed_at = now(), review_note = v_note where id = v_req.id;
  perform identity.audit('hr.leave.approve', 'leave_request', v_req.id,
    jsonb_build_object('status', 'pending'),
    jsonb_build_object('status', 'approved', 'days', v_days,
      'days_by_year', v_req.charged_days_by_year,
      'tracked_balance', v_type.tracks_balance, 'note', v_note), null);
  return jsonb_build_object('id', v_req.id, 'status', 'approved',
    'days', v_days, 'days_by_year', v_req.charged_days_by_year);
end;
$fn$;

create or replace function public.hr_cancel_leave_request(
  p_request_id uuid,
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
  v_year record;
begin
  v_me := hr.require_staff();
  select * into v_req from hr.leave_requests r
   where r.id = p_request_id for update;
  if not found then raise exception 'leave request not found' using errcode = 'P0002'; end if;
  if v_req.requested_by <> v_me
     and not identity.has_permission('hr.leave.review') then
    raise exception 'leave request out of scope' using errcode = '42501';
  end if;
  if v_req.status not in ('pending','approved') then
    raise exception 'leave request cannot be cancelled in its current state'
      using errcode = '23514';
  end if;
  perform hr.assert_staff_access(v_req.staff_id);
  select * into v_type from hr.leave_types t where t.id = v_req.leave_type_id;
  if v_req.status = 'approved' and v_type.tracks_balance then
    for v_year in
      select key::integer as year_on, value::integer as days_on
        from jsonb_each_text(v_req.charged_days_by_year) order by key::integer
    loop
      perform 1 from hr.leave_balances b
       where b.staff_id = v_req.staff_id and b.leave_type_id = v_req.leave_type_id
         and b.year = v_year.year_on for update;
      if not found then
        raise exception 'leave balance is not configured for year %', v_year.year_on
          using errcode = '22023';
      end if;
      update hr.leave_balances set used_days = greatest(0, used_days - v_year.days_on)
       where staff_id = v_req.staff_id and leave_type_id = v_req.leave_type_id
         and year = v_year.year_on;
    end loop;
  end if;
  update hr.leave_requests set status = 'cancelled',
    review_note = left(btrim(coalesce(p_note, review_note)), 500)
   where id = v_req.id;
  perform identity.audit('hr.leave.cancel', 'leave_request', v_req.id,
    jsonb_build_object('status', v_req.status),
    jsonb_build_object('status', 'cancelled', 'note', p_note,
      'days_by_year', v_req.charged_days_by_year), null);
  return jsonb_build_object('id', v_req.id, 'status', 'cancelled');
end;
$fn$;

revoke all on function public.admin_hr_save_leave_policy_draft(
  uuid, uuid, date, date, numeric, text, numeric, text, text, text)
  from public, anon;
grant execute on function public.admin_hr_save_leave_policy_draft(
  uuid, uuid, date, date, numeric, text, numeric, text, text, text)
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
revoke all on function public.hr_cancel_leave_request(uuid, text)
  from public, anon;
grant execute on function public.hr_cancel_leave_request(uuid, text)
  to authenticated;

comment on column hr.leave_requests.charged_days_by_year is
  'Immutable per-year debit snapshot used consistently for balance validation, approval and cancellation.';
notify pgrst, 'reload schema';
commit;
