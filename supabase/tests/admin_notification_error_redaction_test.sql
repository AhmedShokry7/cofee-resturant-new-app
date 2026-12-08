begin;

insert into auth.users (id, email) values
  ('ae100000-0000-4000-8000-000000000001', 'redaction-manager@test.local'),
  ('ae100000-0000-4000-8000-000000000002', 'redaction-customer@test.local');

insert into identity.profiles (id, full_name, email)
values ('ae100000-0000-4000-8000-000000000002', 'Redaction Fixture', 'redaction-customer@test.local')
on conflict (id) do nothing;

insert into identity.staff_members (id, user_id, status, full_name, email)
values (
  'ae200000-0000-4000-8000-000000000001',
  'ae100000-0000-4000-8000-000000000001',
  'active',
  'Redaction Manager',
  'redaction-manager@test.local'
);

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'ae200000-0000-4000-8000-000000000001', id, null
  from identity.roles
 where code = 'manager';

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  join identity.permissions p on p.code in ('notifications.read', 'admin.staff.write')
 where r.code = 'manager'
on conflict do nothing;

insert into engagement.notifications (
  id, user_id, type, title_ar, title_en, body_ar, body_en, payload
) values (
  'ae300000-0000-4000-8000-000000000001',
  'ae100000-0000-4000-8000-000000000002',
  'system',
  'اختبار',
  'Test',
  'اختبار',
  'Test',
  '{}'::jsonb
);

insert into engagement.push_deliveries (
  notification_id, user_id, platform, status, error, created_at
) values (
  'ae300000-0000-4000-8000-000000000001',
  'ae100000-0000-4000-8000-000000000002',
  'android',
  'failed',
  'provider body token=synthetic-secret-token endpoint=https://internal.invalid',
  now()
);

insert into engagement.email_deliveries (
  notification_id, user_id, status, error, created_at
) values (
  'ae300000-0000-4000-8000-000000000001',
  'ae100000-0000-4000-8000-000000000002',
  'failed',
  'email provider body token=synthetic-secret-token endpoint=https://internal.invalid',
  now()
);

insert into identity.account_deletion_requests (user_id, status, last_error)
values (
  'ae100000-0000-4000-8000-000000000002',
  'processing',
  'deletion provider body token=synthetic-secret-token endpoint=https://internal.invalid'
);

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"ae100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
select set_config(
  'test.admin_notification_error_redaction',
  public.admin_push_health()::text,
  true
);
select set_config(
  'test.admin_notification_metrics_redaction',
  public.admin_notification_metrics()::text,
  true
);
select set_config(
  'test.admin_notifications_filtered_redaction',
  public.admin_notifications_filtered(p_source => 'automatic')::text,
  true
);
select set_config(
  'test.admin_account_deletion_redaction',
  coalesce(
    (select jsonb_agg(request_row)::text
       from public.admin_list_account_deletion_requests(100) request_row),
    '[]'
  ),
  true
);
reset role;

do $test$
declare
  definition text := pg_get_functiondef('public.admin_push_health()'::regprocedure);
  payload jsonb := current_setting('test.admin_notification_error_redaction')::jsonb;
  metrics jsonb := current_setting('test.admin_notification_metrics_redaction')::jsonb;
  directory jsonb := current_setting('test.admin_notifications_filtered_redaction')::jsonb;
  deletion_rows jsonb := current_setting('test.admin_account_deletion_redaction')::jsonb;
  raw_provider_error constant text :=
    'provider body token=synthetic-secret-token endpoint=https://internal.invalid';
  v_denied boolean;
begin
  if private.safe_notification_error(null) is not null then
    raise exception 'FAIL: missing diagnostic must remain null';
  end if;

  if private.safe_notification_error('fcm_provider_rejected_503')
     <> 'fcm_provider_rejected_503' then
    raise exception 'FAIL: stable provider status category was not preserved';
  end if;

  if private.safe_notification_error('marketing_consent_revoked')
     <> 'marketing_consent_revoked' then
    raise exception 'FAIL: stable delivery skip category was not preserved';
  end if;

  if private.safe_notification_error(raw_provider_error) <> 'delivery_failure' then
    raise exception 'FAIL: raw provider diagnostic was not reduced to a category';
  end if;

  if private.safe_account_deletion_error(raw_provider_error) <> 'deletion_failure' then
    raise exception 'FAIL: raw deletion diagnostic was not reduced to a category';
  end if;

  if definition not like '%private.safe_notification_error(v_last_error)%' then
    raise exception 'FAIL: admin_push_health does not sanitize stored delivery errors';
  end if;

  if definition not like '%webhook_failure%' then
    raise exception 'FAIL: admin_push_health does not sanitize pg_net transport errors';
  end if;

  if payload ->> 'last_error' is distinct from 'delivery_failure' then
    raise exception 'FAIL: authenticated RPC response exposed raw delivery text';
  end if;

  if payload::text like '%synthetic-secret-token%' or
     payload::text like '%internal.invalid%' then
    raise exception 'FAIL: authenticated RPC response contains provider diagnostics';
  end if;

  if metrics #>> '{email,last_error}' is distinct from 'delivery_failure' then
    raise exception 'FAIL: admin_notification_metrics returned raw email provider text';
  end if;

  if directory #>> '{rows,0,push,last_error}' is distinct from 'delivery_failure' then
    raise exception 'FAIL: admin_notifications_filtered returned raw push provider text';
  end if;

  if jsonb_array_length(deletion_rows) <> 1 or
     deletion_rows #>> '{0,last_error}' is distinct from 'deletion_failure' then
    raise exception 'FAIL: account deletion list returned raw processing details';
  end if;

  if metrics::text like '%synthetic-secret-token%' or
     directory::text like '%synthetic-secret-token%' or
     deletion_rows::text like '%synthetic-secret-token%' then
    raise exception 'FAIL: a related RPC response contains provider diagnostics';
  end if;

  if has_function_privilege('anon', 'public.admin_push_health()', 'EXECUTE') then
    raise exception 'FAIL: anonymous role can execute admin_push_health';
  end if;

  if not has_function_privilege('authenticated', 'public.admin_push_health()', 'EXECUTE') then
    raise exception 'FAIL: authenticated staff execution grant was lost';
  end if;

  if has_schema_privilege('authenticated', 'private', 'USAGE') or
     has_schema_privilege('service_role', 'private', 'USAGE') or
     has_function_privilege('authenticated', 'private.admin_notification_metrics_unredacted()', 'EXECUTE') then
    raise exception 'FAIL: authenticated role can reach a private raw metrics implementation';
  end if;

  if has_function_privilege('authenticated', 'private.admin_notifications_filtered_unredacted(text,text,boolean,text,integer,integer,text,timestamp with time zone,timestamp with time zone)', 'EXECUTE') or
     has_function_privilege('authenticated', 'private.admin_list_account_deletion_requests_unredacted(integer)', 'EXECUTE') then
    raise exception 'FAIL: authenticated role can execute a private raw error-list implementation';
  end if;

  if not has_function_privilege('authenticated', 'public.admin_notification_metrics()', 'EXECUTE') or
     not has_function_privilege('authenticated', 'public.admin_notifications_filtered(text,text,boolean,text,integer,integer,text,timestamp with time zone,timestamp with time zone)', 'EXECUTE') or
     not has_function_privilege('authenticated', 'public.admin_list_account_deletion_requests(integer)', 'EXECUTE') then
    raise exception 'FAIL: authenticated role lost an expected safe RPC grant';
  end if;
  perform set_config(
    'request.jwt.claims',
    '{"sub":"ae100000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',
    true
  );
  v_denied := false;
  begin
    perform public.admin_push_health();
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then raise exception 'FAIL: non-staff customer executed admin_push_health'; end if;

  v_denied := false;
  begin
    perform public.admin_notification_metrics();
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then raise exception 'FAIL: non-staff customer executed admin_notification_metrics'; end if;

  v_denied := false;
  begin
    perform public.admin_notifications_filtered(p_source => 'automatic');
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then raise exception 'FAIL: non-staff customer executed admin_notifications_filtered'; end if;

  v_denied := false;
  begin
    perform (select count(*) from public.admin_list_account_deletion_requests(100));
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then raise exception 'FAIL: non-staff customer executed account deletion list'; end if;
end
$test$;

rollback;
