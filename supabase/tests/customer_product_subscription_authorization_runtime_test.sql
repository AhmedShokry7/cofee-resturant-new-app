-- Runtime authorization contract for customer product subscriptions.
-- Uses only synthetic rows and rolls every fixture back.
\set ON_ERROR_STOP on

begin;

insert into auth.users (id, email)
values
  ('00000000-0000-4000-8000-00000000a101', 'replay-sub-customer-a@example.invalid'),
  ('00000000-0000-4000-8000-00000000a102', 'replay-sub-customer-b@example.invalid'),
  ('00000000-0000-4000-8000-00000000a103', 'replay-sub-branch-manager@example.invalid'),
  ('00000000-0000-4000-8000-00000000a104', 'replay-sub-cashier@example.invalid'),
  ('00000000-0000-4000-8000-00000000a105', 'replay-sub-owner@example.invalid'),
  ('00000000-0000-4000-8000-00000000a106', 'replay-sub-unscoped-branch-manager@example.invalid'),
  ('00000000-0000-4000-8000-00000000a107', 'replay-sub-manager@example.invalid');

insert into core.branches (id, brand_id, code, name_ar, name_en, address)
values
  ('00000000-0000-4000-8000-00000000a201', '00000000-0000-4000-8000-000000000001', 'REPLAY_SUB_A', 'فرع اختبار أ', 'Replay Branch A', 'Synthetic fixture'),
  ('00000000-0000-4000-8000-00000000a202', '00000000-0000-4000-8000-000000000001', 'REPLAY_SUB_B', 'فرع اختبار ب', 'Replay Branch B', 'Synthetic fixture');

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('00000000-0000-4000-8000-00000000a301', '00000000-0000-4000-8000-00000000a103', 'active', 'Replay Branch Manager', 'replay-sub-branch-manager@example.invalid'),
  ('00000000-0000-4000-8000-00000000a302', '00000000-0000-4000-8000-00000000a104', 'active', 'Replay Cashier', 'replay-sub-cashier@example.invalid'),
  ('00000000-0000-4000-8000-00000000a303', '00000000-0000-4000-8000-00000000a105', 'active', 'Replay Owner', 'replay-sub-owner@example.invalid'),
  ('00000000-0000-4000-8000-00000000a304', '00000000-0000-4000-8000-00000000a106', 'active', 'Replay Unscoped Branch Manager', 'replay-sub-unscoped-branch-manager@example.invalid'),
  ('00000000-0000-4000-8000-00000000a305', '00000000-0000-4000-8000-00000000a107', 'active', 'Replay Manager', 'replay-sub-manager@example.invalid');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select '00000000-0000-4000-8000-00000000a301', id, '00000000-0000-4000-8000-00000000a201'
  from identity.roles where code = 'branch_manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '00000000-0000-4000-8000-00000000a302', id, '00000000-0000-4000-8000-00000000a201'
  from identity.roles where code = 'cashier';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '00000000-0000-4000-8000-00000000a303', id, null
  from identity.roles where code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '00000000-0000-4000-8000-00000000a305', id, null
  from identity.roles where code = 'manager';

-- The constraint trigger rejects creation of an unscoped branch manager.
-- The shared role-scope trigger also rejects an unscoped cashier, which must
-- never acquire all-branch access through the generic identity helpers.
do $$
begin
  begin
    insert into identity.staff_roles (staff_id, role_id, branch_id)
    select '00000000-0000-4000-8000-00000000a304', id, null
      from identity.roles where code = 'branch_manager';
    raise exception 'branch-manager assignment unexpectedly accepted a NULL branch';
  exception when check_violation then
    null;
  end;
  begin
    insert into identity.staff_roles (staff_id, role_id, branch_id)
    select '00000000-0000-4000-8000-00000000a304', id, null
      from identity.roles where code = 'cashier';
    raise exception 'cashier assignment unexpectedly accepted a NULL branch';
  exception when check_violation then
    null;
  end;
end;
$$;

-- Model an invalid legacy assignment to prove the authorization helper also
-- fails closed if such a row predates the trigger.
set local session_replication_role = replica;
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '00000000-0000-4000-8000-00000000a304', id, null
  from identity.roles where code = 'branch_manager';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '00000000-0000-4000-8000-00000000a304', id, null
  from identity.roles where code = 'cashier';
set local session_replication_role = origin;

insert into subscriptions.customer_product_subscriptions
  (id, user_id, name, status, recurrence_type, interval_value, start_date, branch_id, fulfillment_type)
values
  ('00000000-0000-4000-8000-00000000a401', '00000000-0000-4000-8000-00000000a101', 'Replay customer A', 'active', 'weekly', 1, current_date, '00000000-0000-4000-8000-00000000a201', 'pickup'),
  ('00000000-0000-4000-8000-00000000a402', '00000000-0000-4000-8000-00000000a102', 'Replay customer B', 'active', 'weekly', 1, current_date, '00000000-0000-4000-8000-00000000a202', 'pickup');

-- A branch manager sees and mutates only the assigned branch through both the
-- table RLS policy and the administration RPC.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-00000000a103', true);
set local role authenticated;
do $$
declare
  v_count integer;
  v_denied boolean := false;
begin
  select count(*) into v_count
    from subscriptions.customer_product_subscriptions;
  if v_count <> 1 then
    raise exception 'branch manager RLS exposed % rows, expected 1', v_count;
  end if;

  if jsonb_array_length(public.admin_list_customer_product_subscriptions()) <> 1 then
    raise exception 'branch manager admin list was not restricted to its branch';
  end if;

  begin
    perform public.admin_set_customer_product_subscription_status(
      '00000000-0000-4000-8000-00000000a402', 'cancelled'
    );
  exception when insufficient_privilege then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'branch manager changed a subscription at another branch';
  end if;

  if not public.admin_set_customer_product_subscription_status(
    '00000000-0000-4000-8000-00000000a401', 'paused'
  ) then
    raise exception 'branch manager could not change a same-branch subscription';
  end if;
end;
$$;
reset role;

-- A cashier has no subscription management permission. Customer ownership
-- remains available through RLS, but the staff directory RPC is denied.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-00000000a104', true);
set local role authenticated;
do $$
declare
  v_denied boolean := false;
begin
  if identity.can_manage_customer_product_subscription_branch(
       '00000000-0000-4000-8000-00000000a201'
     ) then
    raise exception 'cashier unexpectedly passed branch management helper';
  end if;
  begin
    perform public.admin_list_customer_product_subscriptions();
  exception when insufficient_privilege then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'cashier unexpectedly accessed the admin subscription directory';
  end if;
end;
$$;
reset role;

-- A NULL-scoped legacy branch_manager must not inherit global subscription
-- access even though it holds subscriptions.manage. The helper and Admin RPC
-- both fail closed; the assignment guard prevents new rows in this state.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-00000000a106', true);
set local role authenticated;
do $$
declare
  v_count integer;
  v_denied boolean := false;
begin
  if identity.can_manage_customer_product_subscription_branch(
       '00000000-0000-4000-8000-00000000a202'
     ) then
    raise exception 'unscoped branch manager unexpectedly passed the helper';
  end if;
  if identity.can_manage_branch('00000000-0000-4000-8000-00000000a202')
     or identity.manages_all_branches() then
    raise exception 'legacy unscoped non-global roles unexpectedly passed shared branch helpers';
  end if;
  select count(*) into v_count
    from subscriptions.customer_product_subscriptions;
  if v_count <> 0 then
    raise exception 'unscoped branch manager saw % subscriptions', v_count;
  end if;
  if jsonb_array_length(public.admin_list_customer_product_subscriptions()) <> 0 then
    raise exception 'unscoped branch manager accessed the Admin subscription directory';
  end if;
  begin
    perform public.admin_set_customer_product_subscription_status(
      '00000000-0000-4000-8000-00000000a402', 'cancelled'
    );
  exception when insufficient_privilege then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'unscoped branch manager changed a subscription';
  end if;
end;
$$;
reset role;

-- A globally assigned manager retains the intended all-branch subscription
-- access granted by the new seed migration.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-00000000a107', true);
set local role authenticated;
do $$
declare
  v_count integer;
begin
  select count(*) into v_count
    from subscriptions.customer_product_subscriptions;
  if v_count <> 2 or jsonb_array_length(public.admin_list_customer_product_subscriptions()) <> 2 then
    raise exception 'global manager access returned % RLS rows', v_count;
  end if;
  if not identity.can_manage_branch('00000000-0000-4000-8000-00000000a202')
     or not identity.manages_all_branches() then
    raise exception 'global manager lost intended all-branch identity scope';
  end if;
end;
$$;
reset role;

-- Customers retain access to their own rows and cannot see another account's.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-00000000a101', true);
set local role authenticated;
do $$
declare
  v_count integer;
begin
  select count(*) into v_count
    from subscriptions.customer_product_subscriptions;
  if v_count <> 1 then
    raise exception 'customer RLS exposed % rows, expected only the owned row', v_count;
  end if;
end;
$$;
reset role;

-- The owner role remains global by explicit owner semantics.
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-00000000a105', true);
set local role authenticated;
do $$
declare
  v_count integer;
begin
  select count(*) into v_count
    from subscriptions.customer_product_subscriptions;
  if v_count <> 2 then
    raise exception 'owner RLS exposed % rows, expected both branches', v_count;
  end if;
  if not identity.can_manage_branch('00000000-0000-4000-8000-00000000a202')
     or not identity.manages_all_branches() then
    raise exception 'owner lost all-branch identity scope';
  end if;
  if jsonb_array_length(public.admin_list_customer_product_subscriptions()) <> 2 then
    raise exception 'owner admin list did not include both branches';
  end if;
end;
$$;

rollback;
