begin;

-- A delivery can fail before the sender knows what kind of device was
-- involved. Keep that attempt visible without guessing a mobile platform.
do $platform_constraint$
declare
  v_constraint text;
begin
  for v_constraint in
    select conname
    from pg_constraint
    where conrelid = 'engagement.push_deliveries'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%platform%'
  loop
    execute format(
      'alter table engagement.push_deliveries drop constraint %I',
      v_constraint
    );
  end loop;
end
$platform_constraint$;

alter table engagement.push_deliveries
  add constraint push_deliveries_platform_check
  check (platform in ('ios', 'android', 'web', 'unknown'));

create or replace function public.admin_notification_campaign_deliveries(
  p_campaign_id uuid,
  p_search text default null,
  p_limit integer default 25,
  p_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_search text := nullif(lower(trim(coalesce(p_search, ''))), '');
  v_limit integer := least(greatest(coalesce(p_limit, 25), 1), 100);
  v_offset integer := greatest(coalesce(p_offset, 0), 0);
  v_total bigint;
  v_rows jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('notifications.read') then
    raise exception 'missing permission: notifications.read' using errcode = '42501';
  end if;

  with deliveries as (
    select n.id as notification_id,
      n.created_at,
      pr.id as customer_id,
      pr.full_name,
      pr.email,
      pr.phone,
      coalesce(d.total, 0) as total,
      coalesce(d.sent, 0) as sent,
      coalesce(d.failed, 0) as failed,
      coalesce(d.invalid_token, 0) as invalid_token,
      coalesce(d.skipped, 0) as skipped,
      d.last_at,
      private.safe_notification_error(d.last_error) as last_error
    from engagement.notifications n
    join identity.profiles pr on pr.id = n.user_id
    left join lateral (
      select count(*)::integer as total,
        count(*) filter (where pd.status = 'sent')::integer as sent,
        count(*) filter (where pd.status = 'failed')::integer as failed,
        count(*) filter (where pd.status = 'invalid_token')::integer as invalid_token,
        count(*) filter (where pd.status = 'skipped')::integer as skipped,
        max(pd.created_at) as last_at,
        (array_agg(pd.error order by pd.created_at desc)
          filter (where pd.error is not null))[1] as last_error
      from engagement.push_deliveries pd
      where pd.notification_id = n.id
    ) d on true
    where n.campaign_id = p_campaign_id
      and (
        v_search is null
        or strpos(lower(coalesce(pr.full_name, '')), v_search) > 0
        or strpos(lower(coalesce(pr.email, '')), v_search) > 0
        or strpos(lower(coalesce(pr.phone, '')), v_search) > 0
      )
  ), page as (
    select * from deliveries
    order by created_at desc, notification_id desc
    limit v_limit offset v_offset
  )
  select
    (select count(*) from deliveries),
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'notification_id', page.notification_id,
          'created_at', page.created_at,
          'customer', jsonb_build_object(
            'id', page.customer_id,
            'full_name', page.full_name,
            'email', page.email,
            'phone', page.phone,
            'avatar_url', null
          ),
          'push', jsonb_build_object(
            'state', case
              when page.sent > 0 and page.failed + page.invalid_token + page.skipped > 0 then 'partial'
              when page.sent > 0 then 'sent'
              when page.failed + page.invalid_token > 0 then 'failed'
              when page.skipped > 0 then 'skipped'
              else 'none'
            end,
            'total', page.total,
            'sent', page.sent,
            'failed', page.failed,
            'invalid_token', page.invalid_token,
            'skipped', page.skipped,
            'last_at', page.last_at,
            'last_error', page.last_error
          )
        ) order by page.created_at desc, page.notification_id desc
      )
      from page
    ), '[]'::jsonb)
  into v_total, v_rows;

  return jsonb_build_object('total', v_total, 'rows', v_rows);
end;
$fn$;

comment on function public.admin_notification_campaign_deliveries(uuid, text, integer, integer) is
  'Paged recipient-level push outcomes for one notification campaign, with delivery errors reduced to stable safe codes.';
revoke all on function public.admin_notification_campaign_deliveries(uuid, text, integer, integer)
  from public, anon;
grant execute on function public.admin_notification_campaign_deliveries(uuid, text, integer, integer)
  to authenticated, service_role;

select pg_notify('pgrst', 'reload schema');

commit;
