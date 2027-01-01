begin;

create table hr.weekly_rest_reviews (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  week_start date not null check (extract(isodow from week_start) = 1),
  reviewed_by uuid not null references identity.staff_members(id) on delete restrict,
  reviewed_at timestamptz not null default now(),
  review_note text not null check (length(btrim(review_note)) between 10 and 2000),
  unique (staff_id, week_start)
);
revoke all on hr.weekly_rest_reviews from public, anon, authenticated;

alter function public.admin_hr_weekly_rest_violations(date,date,uuid)
  rename to admin_hr_weekly_rest_violations_unreviewed;
revoke all on function public.admin_hr_weekly_rest_violations_unreviewed(date,date,uuid)
  from public, anon, authenticated;

create or replace function public.admin_hr_weekly_rest_violations(
  p_from date,
  p_to date,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_rows jsonb;
begin
  v_rows := public.admin_hr_weekly_rest_violations_unreviewed(
    p_from, p_to, p_branch_id);
  return coalesce((
    select jsonb_agg(
      item || jsonb_build_object(
        'reviewed_at', r.reviewed_at,
        'reviewed_by_name', reviewer.full_name,
        'review_note', r.review_note
      ) order by (item->>'week_start')::date, item->>'staff_name'
    )
    from jsonb_array_elements(coalesce(v_rows, '[]'::jsonb)) item
    left join hr.weekly_rest_reviews r
      on r.staff_id = (item->>'staff_id')::uuid
     and r.week_start = (item->>'week_start')::date
    left join identity.staff_members reviewer on reviewer.id = r.reviewed_by
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_weekly_rest_violations(date,date,uuid)
  from public, anon;
grant execute on function public.admin_hr_weekly_rest_violations(date,date,uuid)
  to authenticated;

create or replace function public.admin_hr_review_weekly_rest(
  p_staff_id uuid,
  p_week_start date,
  p_review_note text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_note text := btrim(coalesce(p_review_note, ''));
  v_rows jsonb;
  v_review hr.weekly_rest_reviews%rowtype;
  v_name text;
begin
  v_actor := hr.require_staff();
  if not (identity.has_permission('hr.schedule.manage')
          or identity.has_permission('hr.attendance.manage')) then
    raise exception 'weekly rest review requires schedule or attendance manage permission'
      using errcode = '42501';
  end if;
  if p_staff_id is null or p_week_start is null
     or extract(isodow from p_week_start) <> 1 then
    raise exception 'staff and Monday week start are required'
      using errcode = '22023';
  end if;
  if length(v_note) < 10 or length(v_note) > 2000 then
    raise exception 'review note must be between 10 and 2000 characters'
      using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);

  v_rows := public.admin_hr_weekly_rest_violations_unreviewed(
    p_week_start, p_week_start, null);
  if not exists (
    select 1 from jsonb_array_elements(coalesce(v_rows, '[]'::jsonb)) item
     where item->>'staff_id' = p_staff_id::text
       and (item->>'week_start')::date = p_week_start
  ) then
    raise exception 'current weekly rest review item not found'
      using errcode = 'P0002';
  end if;

  insert into hr.weekly_rest_reviews(staff_id, week_start, reviewed_by, review_note)
  values (p_staff_id, p_week_start, v_actor, v_note)
  on conflict (staff_id, week_start) do update set
    reviewed_by = excluded.reviewed_by,
    reviewed_at = now(),
    review_note = excluded.review_note
  returning * into v_review;
  select full_name into v_name from identity.staff_members where id = v_actor;

  perform identity.audit(
    'hr.weekly_rest.review', 'weekly_rest_review', v_review.id,
    null,
    jsonb_build_object(
      'staff_id', p_staff_id,
      'week_start', p_week_start,
      'reviewed_at', v_review.reviewed_at,
      'review_note', v_review.review_note,
      'review_is_not_legal_finding', true
    ),
    null
  );
  return jsonb_build_object(
    'staff_id', v_review.staff_id,
    'week_start', v_review.week_start,
    'reviewed_at', v_review.reviewed_at,
    'reviewed_by_name', v_name,
    'review_note', v_review.review_note
  );
end;
$fn$;
revoke all on function public.admin_hr_review_weekly_rest(uuid,date,text)
  from public, anon;
grant execute on function public.admin_hr_review_weekly_rest(uuid,date,text)
  to authenticated;

create or replace function public.admin_hr_weekly_rest_dashboard(
  p_branch_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_today date := (now() at time zone hr.business_time_zone())::date;
begin
  if not (
    identity.has_permission('hr.schedule.read')
    or identity.has_permission('hr.schedule.manage')
    or identity.has_permission('hr.attendance.read')
    or identity.has_permission('hr.attendance.manage')
  ) then
    raise exception 'weekly rest dashboard requires schedule or attendance read permission'
      using errcode = '42501';
  end if;
  return public.admin_hr_weekly_rest_violations(
    v_today - 14, v_today, p_branch_id);
end;
$fn$;
revoke all on function public.admin_hr_weekly_rest_dashboard(uuid)
  from public, anon;
grant execute on function public.admin_hr_weekly_rest_dashboard(uuid)
  to authenticated;

comment on function public.admin_hr_review_weekly_rest(uuid,date,text) is
  'Records an authorized manager review of a weekly-rest audit item; the acknowledgement is not a legal finding.';
comment on function public.admin_hr_weekly_rest_dashboard(uuid) is
  'Returns recent completed weekly-rest review items for the HR dashboard with the same permission and branch scope as the schedule audit.';
notify pgrst, 'reload schema';
commit;
