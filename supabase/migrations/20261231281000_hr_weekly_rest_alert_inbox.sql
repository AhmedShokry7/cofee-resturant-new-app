begin;

create table public.hr_staff_alerts (
  id uuid primary key default gen_random_uuid(),
  recipient_user_id uuid not null references auth.users(id) on delete cascade,
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  branch_id uuid,
  alert_type text not null check (alert_type = 'weekly_rest'),
  event_key text not null,
  week_start date not null check (extract(isodow from week_start) = 1),
  staff_name text not null,
  title_ar text not null,
  title_en text not null,
  body_ar text not null,
  body_en text not null,
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (recipient_user_id, event_key)
);

create index ix_hr_staff_alerts_inbox
  on public.hr_staff_alerts(recipient_user_id, created_at desc)
  where read_at is null;

alter table public.hr_staff_alerts enable row level security;
revoke all on table public.hr_staff_alerts from public, anon;
grant select on table public.hr_staff_alerts to authenticated;

drop policy if exists hr_staff_alerts_recipient_read on public.hr_staff_alerts;
create policy hr_staff_alerts_recipient_read on public.hr_staff_alerts
  for select to authenticated
  using (
    recipient_user_id = auth.uid()
    and identity.is_staff()
    and (
      identity.has_permission('hr.schedule.read')
      or identity.has_permission('hr.schedule.manage')
    )
    and (
      (branch_id is null and identity.manages_all_branches())
      or (branch_id is not null and identity.can_manage_branch(branch_id))
    )
  );

create or replace function public.admin_hr_staff_alerts(
  p_unread_only boolean default true,
  p_limit integer default 100
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
begin
  v_me := hr.require_staff();
  if not (
    identity.has_permission('hr.schedule.read')
    or identity.has_permission('hr.schedule.manage')
  ) then
    raise exception 'staff HR alert inbox requires schedule read permission'
      using errcode = '42501';
  end if;
  if p_limit is null or p_limit < 1 or p_limit > 100 then
    raise exception 'HR alert limit must be between 1 and 100'
      using errcode = '22023';
  end if;

  return coalesce((
    select jsonb_agg(to_jsonb(a) order by a.created_at desc, a.id)
      from (
        select id, alert_type, event_key, staff_id, staff_name, branch_id,
               week_start, title_ar, title_en, body_ar, body_en,
               created_at, read_at
          from public.hr_staff_alerts
         where recipient_user_id = auth.uid()
           and (not coalesce(p_unread_only, true) or read_at is null)
           and (
             (branch_id is null and identity.manages_all_branches())
             or (branch_id is not null and identity.can_manage_branch(branch_id))
           )
         order by created_at desc, id
         limit p_limit
      ) a
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_staff_alerts(boolean, integer)
  from public, anon;
grant execute on function public.admin_hr_staff_alerts(boolean, integer)
  to authenticated;

create or replace function public.admin_hr_mark_staff_alert_read(
  p_alert_id uuid,
  p_is_read boolean default true
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_changed integer;
begin
  v_me := hr.require_staff();
  if not (
    identity.has_permission('hr.schedule.read')
    or identity.has_permission('hr.schedule.manage')
  ) then
    raise exception 'staff HR alert inbox requires schedule read permission'
      using errcode = '42501';
  end if;
  update public.hr_staff_alerts a
     set read_at = case when coalesce(p_is_read, true) then now() else null end
   where a.id = p_alert_id
     and a.recipient_user_id = auth.uid()
     and (
       (a.branch_id is null and identity.manages_all_branches())
       or (a.branch_id is not null and identity.can_manage_branch(a.branch_id))
     );
  get diagnostics v_changed = row_count;
  return v_changed = 1;
end;
$fn$;
revoke all on function public.admin_hr_mark_staff_alert_read(uuid, boolean)
  from public, anon;
grant execute on function public.admin_hr_mark_staff_alert_read(uuid, boolean)
  to authenticated;

create or replace function hr.enqueue_weekly_rest_alerts()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_today date := (now() at time zone coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'))::date;
  v_inserted integer := 0;
begin
  with weeks as (
    select d::date as week_start
      from generate_series(
        date_trunc('week', v_today::timestamp) - interval '8 weeks',
        date_trunc('week', v_today::timestamp) - interval '1 week',
        interval '1 week'
      ) d
     where (d::date + 7) <= v_today
  ), intervals as (
    select a.staff_id, w.week_start, a.branch_id,
           greatest(a.clock_in, w.week_start::timestamp at time zone
             coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh')) as starts_at,
           least(coalesce(a.clock_out, now()), (w.week_start + 7)::timestamp at time zone
             coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh')) as ends_at
      from weeks w
      join hr.attendance_sessions a
        on a.clock_in < ((w.week_start + 7)::timestamp at time zone
             coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'))
       and coalesce(a.clock_out, now()) > (w.week_start::timestamp at time zone
             coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'))
      join identity.staff_members worker
        on worker.id = a.staff_id and worker.status = 'active'
  ), staff_weeks as (
    select staff_id, week_start, array_agg(distinct branch_id) as branch_ids
      from intervals
     group by staff_id, week_start
  ), ordered as (
    select i.staff_id, i.week_start, i.starts_at, i.ends_at,
           max(i.ends_at) over (
             partition by i.staff_id, i.week_start
             order by i.starts_at, i.ends_at
             rows between unbounded preceding and 1 preceding
           ) as prior_covered_until
      from intervals i
  ), violations as (
    select sw.staff_id, sw.week_start, sw.branch_ids,
           worker.full_name as staff_name
      from staff_weeks sw
      join identity.staff_members worker on worker.id = sw.staff_id
     where not exists (
       select 1 from ordered o
        where o.staff_id = sw.staff_id
          and o.week_start = sw.week_start
          and case when o.prior_covered_until is null
                   then o.starts_at - (sw.week_start::timestamp at time zone
                     coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'))
                   else o.starts_at - o.prior_covered_until
              end >= interval '24 hours'
     )
       and coalesce((
         select max(i.ends_at) from intervals i
          where i.staff_id = sw.staff_id and i.week_start = sw.week_start
       ), sw.week_start::timestamp at time zone
            coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'))
           > ((sw.week_start + 7)::timestamp at time zone
             coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh')) - interval '24 hours'
  ), eligible_recipients as (
    select distinct on (v.staff_id, v.week_start, recipient.user_id)
           recipient.user_id, sr.branch_id,
           v.staff_id, v.week_start, v.staff_name
      from violations v
      join identity.staff_roles sr
        on sr.branch_id is null or sr.branch_id = any(v.branch_ids)
      join identity.staff_members recipient
        on recipient.id = sr.staff_id and recipient.status = 'active'
      join identity.roles r on r.id = sr.role_id
     where r.code = 'owner'
        or exists (
          select 1
            from identity.role_permissions rp
            join identity.permissions p on p.id = rp.permission_id
           where rp.role_id = r.id
             and p.code in (
               'hr.schedule.read', 'hr.schedule.manage'
             )
        )
     order by v.staff_id, v.week_start, recipient.user_id,
              (sr.branch_id is null) desc, sr.branch_id
  ), inserted as (
    insert into public.hr_staff_alerts(
      recipient_user_id, staff_id, branch_id, alert_type, event_key,
      week_start, staff_name, title_ar, title_en, body_ar, body_en
    )
    select r.user_id, r.staff_id, r.branch_id, 'weekly_rest',
           'weekly-rest:' || r.staff_id::text || ':' || r.week_start::text,
           r.week_start,
           r.staff_name,
           'مراجعة الراحة الأسبوعية',
           'Review weekly rest',
           'راجع سجل الراحة الأسبوعية للموظف ' || r.staff_name || ' عن أسبوع ' || r.week_start::text || '. هذا تنبيه تشغيلي وليس حكمًا نظاميًا.',
           'Review the recorded weekly rest for ' || r.staff_name || ' for the week of ' || r.week_start::text || '. This is an operational alert, not a legal finding.'
      from eligible_recipients r
    on conflict (recipient_user_id, event_key) do nothing
    returning id
  )
  select count(*)::integer into v_inserted from inserted;
  return v_inserted;
end;
$fn$;
revoke all on function hr.enqueue_weekly_rest_alerts()
  from public, anon, authenticated;
grant execute on function hr.enqueue_weekly_rest_alerts() to service_role;

comment on function hr.enqueue_weekly_rest_alerts() is
  'Idempotently routes recent completed weekly-rest audit alerts to active schedule readers who manage an affected branch and can open the Admin schedules inbox; it is not a legal finding.';
comment on table public.hr_staff_alerts is
  'Private branch-scoped HR operational alerts delivered to active schedule readers with an accessible Admin schedules inbox.';

-- Deliver alerts to an open Admin session without granting access to other recipients.
do $publication$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public' and tablename = 'hr_staff_alerts'
     ) then
    alter publication supabase_realtime add table public.hr_staff_alerts;
  end if;
end;
$publication$;

do $schedule$
declare
  v_job_id bigint;
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    select jobid into v_job_id from cron.job
     where jobname = 'hr-weekly-rest-alerts'
     limit 1;
    if v_job_id is not null then
      perform cron.unschedule(v_job_id);
    end if;
    perform cron.schedule(
      'hr-weekly-rest-alerts', '0 5 * * 1',
      'select hr.enqueue_weekly_rest_alerts()'
    );
  end if;
end;
$schedule$;

notify pgrst, 'reload schema';
commit;
