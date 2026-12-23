-- Authorization, transition and catalog contract for the forward repair of a
-- partially represented delivery installation. Every fixture is synthetic and
-- the transaction rolls back.
begin;

do $test$
declare
  v_constraint text;
  v_definition text;
  v_has_legacy boolean;
  v_status text;
  v_legacy_definition text;
begin
  select pg_get_constraintdef(c.oid)
    into v_constraint
    from pg_constraint c
   where c.conrelid = 'orders.delivery_assignments'::regclass
     and c.conname = 'delivery_assignments_status_check';
  if v_constraint is null then
    raise exception 'FAIL: delivery status constraint is missing';
  end if;

  foreach v_status in array array[
    'assigned', 'picked_up', 'out_for_delivery', 'delivered', 'failed',
    'customer_unavailable', 'customer_refused', 'invalid_address',
    'returning_to_branch', 'returned_to_branch', 'cancelled'
  ] loop
    if position(v_status in v_constraint) = 0 then
      raise exception 'FAIL: status constraint omits %', v_status;
    end if;
  end loop;

  if not has_function_privilege(
    'authenticated',
    'public.admin_delivery_set_status(uuid,text,text)',
    'EXECUTE'
  ) then
    raise exception 'FAIL: authenticated cannot invoke the reason-aware RPC';
  end if;
  if has_function_privilege(
    'anon',
    'public.admin_delivery_set_status(uuid,text,text)',
    'EXECUTE'
  ) then
    raise exception 'FAIL: anon can invoke the reason-aware RPC';
  end if;

  select pg_get_functiondef(p.oid)
    into v_definition
    from pg_proc p
   where p.oid = 'public.admin_delivery_set_status(uuid,text,text)'::regprocedure;
  if v_definition not like '%identity.is_staff()%'
     or v_definition not like '%identity.has_permission(''delivery.manage'')%'
     or v_definition not like '%identity.can_manage_branch(v_order.branch_id)%'
     or v_definition not like '%delivery reason required%'
     or v_definition not like '%invalid delivery status transition%' then
    raise exception 'FAIL: reason-aware RPC lost its authorization or transition guards';
  end if;

  select exists (
    select 1 from pg_proc p
     where p.oid = to_regprocedure('public.admin_delivery_set_status(uuid,text)')
  ) into v_has_legacy;
  if v_has_legacy and has_function_privilege(
    'authenticated',
    'public.admin_delivery_set_status(uuid,text)',
    'EXECUTE'
  ) then
    raise exception 'FAIL: authenticated can still execute the legacy RPC';
  end if;
  if v_has_legacy and has_function_privilege(
    'anon',
    'public.admin_delivery_set_status(uuid,text)',
    'EXECUTE'
  ) then
    raise exception 'FAIL: anon can execute the legacy RPC';
  end if;
  if not v_has_legacy then
    raise exception 'FAIL: clean install is missing the captured legacy service RPC';
  end if;
  if v_has_legacy and not has_function_privilege(
    'service_role',
    'public.admin_delivery_set_status(uuid,text)',
    'EXECUTE'
  ) then
    raise exception 'FAIL: the repair removed the trusted service-role grant';
  end if;

  select pg_get_functiondef(p.oid)
    into v_legacy_definition
    from pg_proc p
   where p.oid = 'public.admin_delivery_set_status(uuid,text)'::regprocedure;
  if v_legacy_definition not like '%identity.is_staff()%'
     or v_legacy_definition not like '%identity.has_permission(''delivery.manage'')%'
     or v_legacy_definition not like '%identity.can_manage_branch(v_order.branch_id)%'
     or v_legacy_definition not like '%invalid delivery status transition%' then
    raise exception 'FAIL: legacy service RPC lost the observed authorization and transition guards';
  end if;
end
$test$;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"ffffffff-ffff-4fff-8fff-ffffffffffff","role":"authenticated","aud":"authenticated"}',
  true
);
do $runtime$
begin
  begin
    perform public.admin_delivery_set_status(
      'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'::uuid,
      'picked_up',
      null
    );
    raise exception 'FAIL: a non-staff user changed delivery status';
  exception
    when insufficient_privilege then null;
  end;
end
$runtime$;
reset role;

-- Two synthetic branches prove that a valid delivery manager remains scoped.
insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active
) values
  ('d3100000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001',
   'DSTAT-A', 'فرع اختبار أ', 'Status Test A', 'synthetic', true),
  ('d3100000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001',
   'DSTAT-B', 'فرع اختبار ب', 'Status Test B', 'synthetic', true);

insert into core.delivery_zones (id, brand_id, name_ar, name_en)
values
  ('d3200000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'منطقة أ', 'Zone A'),
  ('d3200000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'منطقة ب', 'Zone B');

insert into core.delivery_zone_branches (zone_id, branch_id)
values
  ('d3200000-0000-4000-8000-000000000001', 'd3100000-0000-4000-8000-000000000001'),
  ('d3200000-0000-4000-8000-000000000002', 'd3100000-0000-4000-8000-000000000002');

insert into auth.users (id, email)
values
  ('d3300000-0000-4000-8000-000000000001', 'delivery-status-customer-a@test.local'),
  ('d3300000-0000-4000-8000-000000000002', 'delivery-status-customer-b@test.local'),
  ('d3300000-0000-4000-8000-000000000011', 'delivery-status-manager-a@test.local'),
  ('d3300000-0000-4000-8000-000000000012', 'delivery-status-manager-b@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('d3400000-0000-4000-8000-000000000001', 'd3300000-0000-4000-8000-000000000011', 'active', 'Status Manager A', 'delivery-status-manager-a@test.local'),
  ('d3400000-0000-4000-8000-000000000002', 'd3300000-0000-4000-8000-000000000012', 'active', 'Status Manager B', 'delivery-status-manager-b@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'd3400000-0000-4000-8000-000000000001', id, 'd3100000-0000-4000-8000-000000000001'
  from identity.roles where code = 'manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'd3400000-0000-4000-8000-000000000002', id, 'd3100000-0000-4000-8000-000000000002'
  from identity.roles where code = 'manager';

insert into orders.orders (
  id, order_number, user_id, branch_id, fulfillment_type, delivery_zone_id,
  status, payment_status, subtotal, discount_total, delivery_fee, tax_total,
  grand_total, currency_code, idempotency_key
) values
  ('d3500000-0000-4000-8000-000000000001', 'TEST-DSTATUS-A', 'd3300000-0000-4000-8000-000000000001',
   'd3100000-0000-4000-8000-000000000001', 'delivery', 'd3200000-0000-4000-8000-000000000001',
   'confirmed', 'unpaid', 10, 0, 0, 0, 10, 'SAR', 'delivery-status-test-a'),
  ('d3500000-0000-4000-8000-000000000002', 'TEST-DSTATUS-B', 'd3300000-0000-4000-8000-000000000002',
   'd3100000-0000-4000-8000-000000000002', 'delivery', 'd3200000-0000-4000-8000-000000000002',
   'confirmed', 'unpaid', 10, 0, 0, 0, 10, 'SAR', 'delivery-status-test-b');

insert into orders.delivery_assignments (
  id, order_id, branch_id, staff_id, assignment_type, status
) values
  ('d3600000-0000-4000-8000-000000000001', 'd3500000-0000-4000-8000-000000000001',
   'd3100000-0000-4000-8000-000000000001', 'd3400000-0000-4000-8000-000000000001', 'manual', 'assigned'),
  ('d3600000-0000-4000-8000-000000000002', 'd3500000-0000-4000-8000-000000000002',
   'd3100000-0000-4000-8000-000000000002', 'd3400000-0000-4000-8000-000000000002', 'manual', 'assigned');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d3300000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}',
  true
);
do $scoped$
begin
  begin
    perform public.admin_delivery_set_status(
      'd3500000-0000-4000-8000-000000000002'::uuid, 'picked_up', null
    );
    raise exception 'FAIL: branch A manager changed branch B delivery';
  exception
    when insufficient_privilege then null;
  end;

  perform public.admin_delivery_set_status(
    'd3500000-0000-4000-8000-000000000001'::uuid, 'picked_up', null
  );

  begin
    perform public.admin_delivery_set_status(
      'd3500000-0000-4000-8000-000000000001'::uuid,
      'customer_unavailable', null
    );
    raise exception 'FAIL: a customer-unavailable status accepted an empty reason';
  exception
    when SQLSTATE '22023' then null;
  end;

end
$scoped$;
reset role;

do $rolled_back_transitions$
begin
  if (select status from orders.delivery_assignments
       where id = 'd3600000-0000-4000-8000-000000000001') <> 'picked_up' then
    raise exception 'FAIL: a rejected reasonless transition mutated the assignment';
  end if;
  if (select status from orders.delivery_assignments
       where id = 'd3600000-0000-4000-8000-000000000002') <> 'assigned' then
    raise exception 'FAIL: denied branch change mutated the assignment';
  end if;
  if exists (
    select 1 from orders.delivery_events
     where order_id in (
       'd3500000-0000-4000-8000-000000000001',
       'd3500000-0000-4000-8000-000000000002'
     ) and to_status = 'customer_unavailable'
  ) then
    raise exception 'FAIL: a rejected transition wrote an event';
  end if;
end
$rolled_back_transitions$;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d3300000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}',
  true
);
select public.admin_delivery_set_status(
  'd3500000-0000-4000-8000-000000000001'::uuid,
  'customer_unavailable',
  'Customer not at delivery address'
);
reset role;

do $event_recorded$
begin
  if not exists (
    select 1 from orders.delivery_events
     where order_id = 'd3500000-0000-4000-8000-000000000001'
       and from_status = 'picked_up'
       and to_status = 'customer_unavailable'
       and reason = 'Customer not at delivery address'
  ) then
    raise exception 'FAIL: authorized delivery status event or reason was not recorded';
  end if;
  if exists (
    select 1 from orders.delivery_events
     where order_id = 'd3500000-0000-4000-8000-000000000002'
  ) then
    raise exception 'FAIL: denied cross-branch delivery produced an event';
  end if;
end
$event_recorded$;

rollback;
