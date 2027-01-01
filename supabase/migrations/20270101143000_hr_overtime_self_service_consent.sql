-- Record the employee's own authenticated consent (and later withdrawal) to
-- overtime beyond the annual default. This is an append-only event history.
create table if not exists hr.overtime_worker_consent_events (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  calendar_year integer not null check (calendar_year between 2000 and 2200),
  action text not null check (action in ('accepted','revoked')),
  actor_staff_id uuid not null references identity.staff_members(id) on delete restrict,
  event_at timestamptz not null default now(),
  source text not null default 'employee_self_service'
    check (source = 'employee_self_service')
);
create index if not exists ix_hr_overtime_worker_consent_latest
  on hr.overtime_worker_consent_events(staff_id, calendar_year, event_at desc, id desc);
alter table hr.overtime_worker_consent_events enable row level security;
revoke all on hr.overtime_worker_consent_events from public, anon, authenticated;
grant all on hr.overtime_worker_consent_events to service_role;

create or replace function hr.reject_overtime_worker_consent_mutation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  raise exception 'worker overtime consent history is append-only'
    using errcode = '55000';
end;
$fn$;
drop trigger if exists tr_hr_overtime_worker_consent_append_only
  on hr.overtime_worker_consent_events;
create trigger tr_hr_overtime_worker_consent_append_only
before update or delete on hr.overtime_worker_consent_events
for each row execute function hr.reject_overtime_worker_consent_mutation();
revoke all on function hr.reject_overtime_worker_consent_mutation()
  from public, anon, authenticated;

alter table hr.adjustments
  add column if not exists overtime_worker_consent_event_id uuid
    references hr.overtime_worker_consent_events(id) on delete restrict;

create or replace function hr.guard_annual_overtime_hours()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_year_start date;
  v_year_end date;
  v_reserved numeric(12,2);
  v_has_document_consent boolean;
  v_has_worker_consent boolean;
begin
  if new.kind <> 'overtime' or new.status not in ('pending','approved') then
    return new;
  end if;
  if new.quantity is null or new.quantity <= 0 then
    raise exception 'overtime adjustment must include positive hours'
      using errcode = '23514';
  end if;
  perform 1 from identity.staff_members s where s.id = new.staff_id for update;
  if not found then
    raise exception 'overtime worker was not found' using errcode = '23503';
  end if;

  v_year_start := make_date(extract(year from new.effective_date)::integer, 1, 1);
  v_year_end := (v_year_start + interval '1 year')::date;
  select coalesce(sum(a.quantity), 0) into v_reserved
    from hr.adjustments a
   where a.staff_id = new.staff_id and a.kind = 'overtime'
     and a.status in ('pending','approved')
     and a.effective_date >= v_year_start and a.effective_date < v_year_end
     and a.id is distinct from new.id;

  select exists (
    select 1 from hr.employee_documents d
     where d.id = new.written_consent_document_id and d.staff_id = new.staff_id
       and d.document_key = 'overtime_consent' and d.status = 'active'
       and (d.expires_on is null or d.expires_on >= new.effective_date)
  ) into v_has_document_consent;
  select exists (
    select 1 from hr.overtime_worker_consent_events c
     where c.id = new.overtime_worker_consent_event_id
       and c.staff_id = new.staff_id
       and c.calendar_year = extract(year from new.effective_date)::integer
       and c.action = 'accepted'
       and c.id = (select latest.id
         from hr.overtime_worker_consent_events latest
        where latest.staff_id = new.staff_id
          and latest.calendar_year = c.calendar_year
        order by latest.event_at desc, latest.id desc limit 1)
  ) into v_has_worker_consent;

  if v_reserved + new.quantity > 720
     and not v_has_document_consent and not v_has_worker_consent then
    raise exception 'annual overtime above 720 hours requires current worker consent'
      using errcode = '23514';
  end if;
  if new.written_consent_document_id is not null and not v_has_document_consent then
    raise exception 'overtime consent document must be active, worker-specific and valid on the overtime date'
      using errcode = '23514';
  end if;
  if new.overtime_worker_consent_event_id is not null and not v_has_worker_consent then
    raise exception 'overtime worker consent is not the latest accepted consent for this worker and year'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;
drop trigger if exists tr_hr_annual_overtime_hours on hr.adjustments;
create trigger tr_hr_annual_overtime_hours
before insert or update of staff_id, kind, quantity, effective_date, status,
  written_consent_document_id, overtime_worker_consent_event_id
on hr.adjustments
for each row execute function hr.guard_annual_overtime_hours();
revoke all on function hr.guard_annual_overtime_hours()
  from public, anon, authenticated;

create or replace function public.hr_my_overtime_consent(p_year integer default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_year integer := coalesce(p_year, extract(year from (now() at time zone hr.business_time_zone()))::integer);
  v_latest hr.overtime_worker_consent_events%rowtype;
  v_used numeric(12,2);
begin
  v_me := hr.require_staff();
  if v_year <> extract(year from (now() at time zone hr.business_time_zone()))::integer then
    raise exception 'overtime consent is available only for the current business year'
      using errcode = '22023';
  end if;
  select * into v_latest from hr.overtime_worker_consent_events c
   where c.staff_id = v_me and c.calendar_year = v_year
   order by c.event_at desc, c.id desc limit 1;
  select coalesce(sum(a.quantity), 0) into v_used from hr.adjustments a
   where a.staff_id = v_me and a.kind = 'overtime'
     and a.status in ('pending','approved')
     and a.effective_date >= make_date(v_year, 1, 1)
     and a.effective_date < make_date(v_year + 1, 1, 1);
  return jsonb_build_object(
    'calendar_year', v_year, 'used_hours', v_used,
    'annual_default_hours', 720,
    'remaining_hours', greatest(0, 720 - v_used),
    'consented', coalesce(v_latest.action = 'accepted', false),
    'consent_event_id', case when v_latest.action = 'accepted' then v_latest.id end,
    'consented_at', case when v_latest.action = 'accepted' then v_latest.event_at end,
    'revoked_at', case when v_latest.action = 'revoked' then v_latest.event_at end
  );
end;
$fn$;
revoke all on function public.hr_my_overtime_consent(integer) from public, anon;
grant execute on function public.hr_my_overtime_consent(integer) to authenticated;

create or replace function public.hr_accept_overtime_above_720(p_year integer default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_year integer := coalesce(p_year, extract(year from (now() at time zone hr.business_time_zone()))::integer);
  v_id uuid;
  v_at timestamptz;
begin
  v_me := hr.require_staff();
  if v_year <> extract(year from (now() at time zone hr.business_time_zone()))::integer then
    raise exception 'overtime consent is available only for the current business year'
      using errcode = '22023';
  end if;
  insert into hr.overtime_worker_consent_events(staff_id, calendar_year, action, actor_staff_id)
  values (v_me, v_year, 'accepted', v_me) returning id, event_at into v_id, v_at;
  perform identity.audit('hr.overtime_consent.accept', 'overtime_consent', v_id,
    null, jsonb_build_object('staff_id', v_me, 'calendar_year', v_year), null);
  return jsonb_build_object('calendar_year', v_year, 'consented', true,
    'consent_event_id', v_id, 'consented_at', v_at);
end;
$fn$;
revoke all on function public.hr_accept_overtime_above_720(integer) from public, anon;
grant execute on function public.hr_accept_overtime_above_720(integer) to authenticated;

create or replace function public.hr_revoke_overtime_above_720_consent(p_year integer default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_year integer := coalesce(p_year, extract(year from (now() at time zone hr.business_time_zone()))::integer);
  v_latest hr.overtime_worker_consent_events%rowtype;
  v_id uuid;
  v_at timestamptz;
begin
  v_me := hr.require_staff();
  if v_year <> extract(year from (now() at time zone hr.business_time_zone()))::integer then
    raise exception 'overtime consent is available only for the current business year'
      using errcode = '22023';
  end if;
  select * into v_latest from hr.overtime_worker_consent_events c
   where c.staff_id = v_me and c.calendar_year = v_year
   order by c.event_at desc, c.id desc limit 1;
  if v_latest.id is null or v_latest.action <> 'accepted' then
    raise exception 'no active overtime consent can be withdrawn' using errcode = '23514';
  end if;
  insert into hr.overtime_worker_consent_events(staff_id, calendar_year, action, actor_staff_id)
  values (v_me, v_year, 'revoked', v_me) returning id, event_at into v_id, v_at;
  perform identity.audit('hr.overtime_consent.revoke', 'overtime_consent', v_id,
    null, jsonb_build_object('staff_id', v_me, 'calendar_year', v_year,
      'previous_consent_event_id', v_latest.id), null);
  return jsonb_build_object('calendar_year', v_year, 'consented', false,
    'revoked_event_id', v_id, 'revoked_at', v_at);
end;
$fn$;
revoke all on function public.hr_revoke_overtime_above_720_consent(integer) from public, anon;
grant execute on function public.hr_revoke_overtime_above_720_consent(integer) to authenticated;

create or replace function public.admin_hr_overtime_annual_usage(
  p_staff_id uuid, p_year integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_used numeric(12,2);
  v_consent hr.overtime_worker_consent_events%rowtype;
begin
  perform hr.require_permission('hr.finance.adjust');
  if p_staff_id is null or p_year is null or p_year not between 2000 and 2200 then
    raise exception 'worker and valid year are required' using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  select coalesce(sum(a.quantity), 0) into v_used from hr.adjustments a
   where a.staff_id = p_staff_id and a.kind = 'overtime'
     and a.status in ('pending','approved')
     and a.effective_date >= make_date(p_year, 1, 1)
     and a.effective_date < make_date(p_year + 1, 1, 1);
  select * into v_consent from hr.overtime_worker_consent_events c
   where c.staff_id = p_staff_id and c.calendar_year = p_year
   order by c.event_at desc, c.id desc limit 1;
  return jsonb_build_object(
    'staff_id', p_staff_id, 'year', p_year, 'used_hours', v_used,
    'annual_limit_hours', 720, 'remaining_hours', greatest(0, 720 - v_used),
    'worker_consented', coalesce(v_consent.action = 'accepted', false),
    'overtime_worker_consent_event_id', case when v_consent.action = 'accepted' then v_consent.id end
  );
end;
$fn$;
revoke all on function public.admin_hr_overtime_annual_usage(uuid,integer) from public, anon;
grant execute on function public.admin_hr_overtime_annual_usage(uuid,integer) to authenticated;

drop function if exists public.admin_hr_create_overtime_adjustment(
  uuid,numeric,text,date,numeric,uuid
);
create or replace function public.admin_hr_create_overtime_adjustment(
  p_staff_id uuid,
  p_amount numeric,
  p_reason text,
  p_effective_date date,
  p_hours numeric,
  p_consent_document_id uuid default null,
  p_overtime_worker_consent_event_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_amount numeric(12,2) := round(coalesce(p_amount, 0), 2);
  v_id uuid;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  if p_staff_id is null or p_effective_date is null
     or p_hours is null or p_hours <= 0 or v_amount <= 0
     or nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'worker, date, positive hours, positive amount and reason are required'
      using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  if p_consent_document_id is not null and not exists (
    select 1 from hr.employee_documents d
     where d.id = p_consent_document_id and d.staff_id = p_staff_id
       and d.document_key = 'overtime_consent' and d.status = 'active'
       and (d.expires_on is null or d.expires_on >= p_effective_date)
  ) then
    raise exception 'overtime consent document must be active, worker-specific and valid on the overtime date'
      using errcode = '23514';
  end if;
  if p_overtime_worker_consent_event_id is not null and not exists (
    select 1 from hr.overtime_worker_consent_events c
     where c.id = p_overtime_worker_consent_event_id and c.staff_id = p_staff_id
       and c.calendar_year = extract(year from p_effective_date)::integer
       and c.action = 'accepted'
       and c.id = (select latest.id from hr.overtime_worker_consent_events latest
         where latest.staff_id = p_staff_id and latest.calendar_year = c.calendar_year
         order by latest.event_at desc, latest.id desc limit 1)
  ) then
    raise exception 'latest worker overtime consent is not active for this worker and year'
      using errcode = '23514';
  end if;
  insert into hr.adjustments (
    staff_id, kind, amount, quantity, effective_date, reason,
    status, source_type, requested_by, written_consent_document_id,
    overtime_worker_consent_event_id
  ) values (
    p_staff_id, 'overtime', v_amount, p_hours, p_effective_date,
    left(btrim(p_reason), 500), 'pending', 'manual', v_me,
    p_consent_document_id, p_overtime_worker_consent_event_id
  ) returning id into v_id;
  perform identity.audit('hr.adjustment.create', 'adjustment', v_id, null,
    jsonb_build_object(
      'staff_id', p_staff_id, 'kind', 'overtime', 'amount', v_amount,
      'quantity', p_hours, 'effective_date', p_effective_date,
      'consent_document_id', p_consent_document_id,
      'overtime_worker_consent_event_id', p_overtime_worker_consent_event_id
    ), null);
  return jsonb_build_object('id', v_id, 'staff_id', p_staff_id,
    'kind', 'overtime', 'amount', v_amount, 'quantity', p_hours,
    'status', 'pending', 'effective_date', p_effective_date,
    'written_consent_document_id', p_consent_document_id,
    'overtime_worker_consent_event_id', p_overtime_worker_consent_event_id);
end;
$fn$;
revoke all on function public.admin_hr_create_overtime_adjustment(
  uuid,numeric,text,date,numeric,uuid,uuid) from public, anon;
grant execute on function public.admin_hr_create_overtime_adjustment(
  uuid,numeric,text,date,numeric,uuid,uuid) to authenticated;

do $migration$
declare
  v_definition text;
  v_old text := E'''review_note'', a.review_note,';
  v_new text := E'''overtime_worker_consent_event_id'', a.overtime_worker_consent_event_id,\n          ''overtime_worker_consent_event_at'', (select c.event_at from hr.overtime_worker_consent_events c where c.id = a.overtime_worker_consent_event_id and c.staff_id = a.staff_id),\n          ''review_note'', a.review_note,';
begin
  v_definition := pg_get_functiondef(
    'public.admin_hr_adjustments(text,uuid,text,integer)'::regprocedure);
  if length(v_definition) - length(replace(v_definition, v_old, '')) <> length(v_old) then
    raise exception 'self-service overtime consent: adjustment projection changed';
  end if;
  execute replace(v_definition, v_old, v_new);
end;
$migration$;
