begin;
insert into auth.users(id, email) values
  ('10000000-0000-4000-8000-000000000001', 'memory-expiry-a@test.local'),
  ('10000000-0000-4000-8000-000000000002', 'memory-expiry-b@test.local');
do $test$
declare
  customer_a constant uuid := '10000000-0000-4000-8000-000000000001';
  customer_b constant uuid := '10000000-0000-4000-8000-000000000002';
  active_id uuid;
  expired_id uuid;
  rows_seen integer;
  expiry_delta interval;
begin
  if has_function_privilege(
    'authenticated', 'public.prune_expired_customer_memory()', 'EXECUTE'
  ) or not has_function_privilege(
    'service_role', 'public.prune_expired_customer_memory()', 'EXECUTE'
  ) then
    raise exception 'memory cleanup execute grant is not service-role-only';
  end if;

  insert into ai.assistant_memory_consent(customer_id, memory_enabled)
  values (customer_a, true), (customer_b, true);

  insert into ai.customer_memory(customer_id, kind, memory_key, value)
  values (customer_a, 'preference', 'prefers:latte', 'likes latte with oat milk')
  returning id, expires_at - last_seen into active_id, expiry_delta;
  if expiry_delta < interval '179 days' or expiry_delta > interval '181 days' then
    raise exception 'preference expiry was not set to 180 days';
  end if;

  insert into ai.customer_memory(customer_id, kind, memory_key, value)
  values (
    customer_a, 'preference', 'يفضل:قهوة_عربية',
    'يفضل القهوة العربية مع الهيل'
  );

  insert into ai.customer_memory(customer_id, kind, memory_key, value)
  values (customer_a, 'assumption', 'assumes:morning', 'morning')
  returning id into expired_id;
  update ai.customer_memory set expires_at = now() - interval '1 second'
  where id = expired_id;

  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', customer_a, 'role', 'authenticated')::text,
    true
  );
  select count(*) into rows_seen
  from public.assistant_recall_memory('oat milk', 20, null);
  if rows_seen <> 1 then
    raise exception 'full-text memory recall missed overlapping preference terms';
  end if;
  select count(*) into rows_seen
  from public.assistant_recall_memory('القهوة العربية', 20, null);
  if rows_seen <> 1 then
    raise exception 'Arabic full-text memory recall missed overlapping terms';
  end if;
  select count(*) into rows_seen from public.assistant_recall_memory('', 20, null);
  if rows_seen <> 2 then
    raise exception 'expired personal memory was recalled';
  end if;

  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', customer_b, 'role', 'authenticated')::text,
    true
  );
  select count(*) into rows_seen from public.assistant_recall_memory('', 20, null);
  if rows_seen <> 0 then
    raise exception 'personal memory crossed owner boundary';
  end if;

  if public.prune_expired_customer_memory() <> 1 then
    raise exception 'expired memory was not removed by cleanup';
  end if;
end
$test$;
rollback;
