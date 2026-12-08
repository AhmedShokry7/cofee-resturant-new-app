-- Forward-only redaction of persisted provider and account-deletion errors.
-- Preserve the original permission checks behind private implementations.
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='30s';
DO $preflight$
BEGIN
 IF current_database()<>'postgres' THEN RAISE EXCEPTION 'unexpected target database'; END IF;
 IF to_regnamespace('private') IS NOT NULL THEN RAISE EXCEPTION 'private schema appeared after preflight'; END IF;
 IF to_regprocedure('public.admin_push_health()') IS NULL
    OR to_regprocedure('public.admin_notification_metrics()') IS NULL
    OR to_regprocedure('public.admin_notifications_filtered(text,text,boolean,text,integer,integer,text,timestamptz,timestamptz)') IS NULL
    OR to_regprocedure('public.admin_list_account_deletion_requests(integer)') IS NULL THEN
   RAISE EXCEPTION 'notification RPC signatures differ from captured definitions';
 END IF;
 IF has_function_privilege('anon',to_regprocedure('public.admin_push_health()'),'EXECUTE')
    OR NOT has_function_privilege('authenticated',to_regprocedure('public.admin_push_health()'),'EXECUTE')
    OR NOT has_function_privilege('service_role',to_regprocedure('public.admin_push_health()'),'EXECUTE')
    OR NOT has_function_privilege('service_role',to_regprocedure('public.admin_notification_metrics()'),'EXECUTE')
    OR NOT has_function_privilege('service_role',to_regprocedure('public.admin_notifications_filtered(text,text,boolean,text,integer,integer,text,timestamptz,timestamptz)'),'EXECUTE') THEN
   RAISE EXCEPTION 'notification RPC grants differ from captured definitions';
 END IF;
 IF pg_get_functiondef(to_regprocedure('public.admin_push_health()')) ILIKE '%safe_notification_error%'
    OR pg_get_functiondef(to_regprocedure('public.admin_notification_metrics()')) ILIKE '%safe_notification_error%'
    OR pg_get_functiondef(to_regprocedure('public.admin_notifications_filtered(text,text,boolean,text,integer,integer,text,timestamptz,timestamptz)')) ILIKE '%safe_notification_error%'
    OR pg_get_functiondef(to_regprocedure('public.admin_list_account_deletion_requests(integer)')) ILIKE '%safe_account_deletion_error%' THEN
   RAISE EXCEPTION 'notification RPCs already contain redaction wrappers';
 END IF;
 IF EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='20261208115335') THEN
   RAISE EXCEPTION 'migration version already recorded';
 END IF;
END
$preflight$;-- Historical delivery rows and pg_net responses may contain provider bodies,
-- endpoint details, or tokens. Only stable error categories leave this RPC.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated, service_role;

create or replace function private.safe_notification_error(p_error text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $fn$
  select case
    when p_error is null or btrim(p_error) = '' then null
    when p_error = any (array[
      'no_address',
      'no_device_token',
      'push_disabled',
      'email_disabled',
      'type_disabled',
      'channel_not_targeted',
      'marketing_consent_required',
      'marketing_consent_revoked',
      'email_not_verified',
      'email_not_configured',
      'service_account_not_configured',
      'push_provider_failure',
      'email_provider_failure',
      'brevo_transport_failure',
      'push_delivery_internal_failure',
      'email_delivery_internal_failure'
    ]) then p_error
    when p_error ~ '^(fcm|brevo)_provider_rejected_[1-5][0-9]{2}$'
      then p_error
    else 'delivery_failure'
  end
$fn$;
revoke all on function private.safe_notification_error(text)
  from public, anon, authenticated;

create or replace function private.safe_account_deletion_error(p_error text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $fn$
  select case when p_error is null or btrim(p_error) = ''
    then null else 'deletion_failure' end
$fn$;
revoke all on function private.safe_account_deletion_error(text)
  from public, anon, authenticated;

create or replace function public.admin_push_health()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_vault_available  boolean := false;
  v_secret           boolean := false;
  v_function_url     text;
  v_pg_net           boolean;
  v_trigger          boolean;
  v_http_status      integer;
  v_http_error       text;
  v_http_at          timestamptz;
  v_deliveries       jsonb;
  v_last_success     timestamptz;
  v_last_failure     timestamptz;
  v_last_error       text;
  v_last_error_at    timestamptz;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('notifications.read') then
    raise exception 'missing permission: notifications.read' using errcode = '42501';
  end if;

  begin
    select exists (
      select 1 from vault.decrypted_secrets where name = 'push_webhook_secret'
    ) into v_secret;
    v_vault_available := true;
  exception when others then
    v_vault_available := false;
    v_secret := false;
  end;

  select value #>> '{}' into v_function_url
    from core.app_settings
   where key = 'push_function_url';

  v_pg_net := exists (
    select 1 from pg_extension where extname = 'pg_net'
  );

  v_trigger := exists (
    select 1
      from pg_trigger
     where tgname = 'tr_notifications_dispatch_push'
       and tgrelid = to_regclass('engagement.notifications')
       and not tgisinternal
  );

  begin
    if to_regclass('net._http_response') is not null then
      select r.status_code, r.error_msg, r.created
        into v_http_status, v_http_error, v_http_at
        from net._http_response r
       order by r.created desc
       limit 1;
    end if;
  exception when others then
    v_http_status := null;
    v_http_error := null;
    v_http_at := null;
  end;

  select
    jsonb_build_object(
      'sent',          count(*) filter (where status = 'sent'),
      'failed',        count(*) filter (where status = 'failed'),
      'skipped',       count(*) filter (where status = 'skipped'),
      'invalid_token', count(*) filter (where status = 'invalid_token')
    ),
    max(created_at) filter (where status = 'sent'),
    max(created_at) filter (where status in ('failed','invalid_token'))
  into v_deliveries, v_last_success, v_last_failure
  from engagement.push_deliveries
  where created_at >= now() - interval '30 days';

  select d.error, d.created_at
    into v_last_error, v_last_error_at
    from engagement.push_deliveries d
   where d.error is not null
   order by d.created_at desc
   limit 1;

  v_last_error := private.safe_notification_error(v_last_error);
  if v_http_error is not null and btrim(v_http_error) <> '' then
    v_http_error := 'webhook_failure';
  else
    v_http_error := null;
  end if;

  return jsonb_build_object(
    'vault_available',           v_vault_available,
    'webhook_secret_configured', v_secret,
    'pg_net_installed',          v_pg_net,
    'dispatch_trigger_installed', v_trigger,
    'function_url',              v_function_url,
    'function_url_configured',
      v_function_url is not null and trim(v_function_url) <> '',
    'devices_total',
      (select count(*) from engagement.device_tokens),
    'devices_android',
      (select count(*) from engagement.device_tokens where platform = 'android'),
    'devices_ios',
      (select count(*) from engagement.device_tokens where platform = 'ios'),
    'devices_with_locale',
      (select count(*) from engagement.device_tokens where locale is not null),
    'customers_total',
      (select count(*) from identity.profiles),
    'push_enabled_customers',
      (select count(*) from engagement.notification_preferences where push_enabled),
    'reachable_customers',
      (select count(*)
         from identity.profiles p
         join engagement.notification_preferences pref on pref.user_id = p.id
        where pref.push_enabled
          and exists (select 1 from engagement.device_tokens t where t.user_id = p.id)),
    'deliveries_30d',            v_deliveries,
    'last_success_at',           v_last_success,
    'last_failure_at',           v_last_failure,
    'last_error',                v_last_error,
    'last_error_at',             v_last_error_at,
    'last_webhook_status',       v_http_status,
    'last_webhook_error',        v_http_error,
    'last_webhook_at',           v_http_at
  );
end;
$fn$;

comment on function public.admin_push_health is
  'Returns push delivery health with provider and transport diagnostics reduced to stable failure categories.';

revoke all on function public.admin_push_health() from public, anon;
grant execute on function public.admin_push_health() to authenticated;

-- Keep the historical implementations private for their permission and data
-- logic; public wrappers redact the persisted diagnostic fields at the RPC
-- boundary. No historical migration body is rewritten.
alter function public.admin_notification_metrics() set schema private;
alter function private.admin_notification_metrics() rename to admin_notification_metrics_unredacted;
revoke all on function private.admin_notification_metrics_unredacted()
  from public, anon, authenticated, service_role;

create function public.admin_notification_metrics()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_payload jsonb;
  v_error text;
begin
  v_payload := private.admin_notification_metrics_unredacted();
  v_error := private.safe_notification_error(v_payload #>> '{email,last_error}');
  return jsonb_set(
    v_payload,
    '{email,last_error}',
    coalesce(to_jsonb(v_error), 'null'::jsonb),
    true
  );
end;
$fn$;
comment on function public.admin_notification_metrics is
  'Notification counters with persisted provider diagnostics reduced to stable failure categories.';
revoke all on function public.admin_notification_metrics() from public, anon;
grant execute on function public.admin_notification_metrics()
  to authenticated, service_role;

alter function public.admin_notifications_filtered(
  text, text, boolean, text, integer, integer, text, timestamptz, timestamptz
) set schema private;
alter function private.admin_notifications_filtered(
  text, text, boolean, text, integer, integer, text, timestamptz, timestamptz
) rename to admin_notifications_filtered_unredacted;
revoke all on function private.admin_notifications_filtered_unredacted(
  text, text, boolean, text, integer, integer, text, timestamptz, timestamptz
) from public, anon, authenticated, service_role;

create function public.admin_notifications_filtered(
  p_search text default null,
  p_type text default null,
  p_read boolean default null,
  p_push text default null,
  p_limit integer default 20,
  p_offset integer default 0,
  p_source text default null,
  p_created_from timestamptz default null,
  p_created_before timestamptz default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_payload jsonb;
  v_rows jsonb;
begin
  v_payload := private.admin_notifications_filtered_unredacted(
    p_search,
    p_type,
    p_read,
    p_push,
    p_limit,
    p_offset,
    p_source,
    p_created_from,
    p_created_before
  );

  select coalesce(
    jsonb_agg(
      case
        when row_data #>> '{push,last_error}' is null then row_data
        else jsonb_set(
          row_data,
          '{push,last_error}',
          coalesce(
            to_jsonb(private.safe_notification_error(row_data #>> '{push,last_error}')),
            'null'::jsonb
          ),
          true
        )
      end
      order by ordinal
    ),
    '[]'::jsonb
  )
    into v_rows
    from jsonb_array_elements(coalesce(v_payload -> 'rows', '[]'::jsonb))
      with ordinality as entries(row_data, ordinal);

  return jsonb_set(v_payload, '{rows}', v_rows, true);
end;
$fn$;
comment on function public.admin_notifications_filtered(
  text, text, boolean, text, integer, integer, text, timestamptz, timestamptz
) is 'Filtered notification directory with persisted delivery diagnostics redacted.';
revoke all on function public.admin_notifications_filtered(
  text, text, boolean, text, integer, integer, text, timestamptz, timestamptz
) from public, anon;
grant execute on function public.admin_notifications_filtered(
  text, text, boolean, text, integer, integer, text, timestamptz, timestamptz
) to authenticated, service_role;

alter function public.admin_list_account_deletion_requests(integer) set schema private;
alter function private.admin_list_account_deletion_requests(integer)
  rename to admin_list_account_deletion_requests_unredacted;
revoke all on function private.admin_list_account_deletion_requests_unredacted(integer)
  from public, anon, authenticated, service_role;

create function public.admin_list_account_deletion_requests(p_limit integer default 100)
returns setof jsonb
language sql
stable
security definer
set search_path = ''
as $fn$
  select jsonb_set(
    request_row,
    '{last_error}',
    coalesce(
      to_jsonb(private.safe_account_deletion_error(request_row ->> 'last_error')),
      'null'::jsonb
    ),
    true
  )
  from private.admin_list_account_deletion_requests_unredacted(p_limit) as request_row
$fn$;
comment on function public.admin_list_account_deletion_requests(integer) is
  'Account deletion request list with stored processing details reduced to a generic failure category.';
revoke all on function public.admin_list_account_deletion_requests(integer) from public, anon;
grant execute on function public.admin_list_account_deletion_requests(integer) to authenticated;

select pg_notify('pgrst', 'reload schema');

COMMIT;
