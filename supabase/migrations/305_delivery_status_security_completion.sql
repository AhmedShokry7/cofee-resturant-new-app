-- Forward hardening after the Delivery Management base sequence (301).
-- Reconciles the status transition RPC and retains the original service path.
DO $preflight$
BEGIN
 IF current_database()<>'postgres' THEN RAISE EXCEPTION 'unexpected target database'; END IF;
 IF to_regclass('orders.delivery_assignments') IS NULL OR to_regclass('orders.delivery_events') IS NULL OR to_regclass('orders.delivery_cash_collections') IS NULL THEN RAISE EXCEPTION 'Delivery Management base objects are incomplete'; END IF;
 IF to_regprocedure('identity.is_staff()') IS NULL OR to_regprocedure('identity.has_permission(text)') IS NULL OR to_regprocedure('identity.can_manage_branch(uuid)') IS NULL THEN RAISE EXCEPTION 'delivery authorization dependencies missing'; END IF;
 IF EXISTS (SELECT 1 FROM orders.delivery_assignments WHERE status NOT IN ('assigned','picked_up','out_for_delivery','delivered','failed','customer_unavailable','customer_refused','invalid_address','returning_to_branch','returned_to_branch','cancelled')) THEN RAISE EXCEPTION 'unexpected delivery status requires data review'; END IF;
 IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='orders.delivery_events'::regclass) OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='orders.delivery_cash_collections'::regclass) THEN RAISE EXCEPTION 'delivery event/cash RLS is disabled'; END IF;
 IF has_table_privilege('anon','orders.delivery_events','SELECT') OR has_table_privilege('authenticated','orders.delivery_events','SELECT') OR has_table_privilege('service_role','orders.delivery_events','SELECT') OR has_table_privilege('anon','orders.delivery_cash_collections','SELECT') OR has_table_privilege('authenticated','orders.delivery_cash_collections','SELECT') OR has_table_privilege('service_role','orders.delivery_cash_collections','SELECT') THEN RAISE EXCEPTION 'delivery direct grants differ from reviewed state'; END IF;
 IF EXISTS(SELECT 1 FROM supabase_migrations.schema_migrations WHERE version='305') THEN RAISE EXCEPTION 'migration version 305 already recorded'; END IF;
END;
$preflight$;

-- The legacy service-only two-argument contract was recorded in
-- 304b_delivery_legacy_service_rpc_compatibility.sql, a CLI-skipped filename.
-- Keep its effect here so clean CLI replays have the same trusted server RPC
-- that the hosted project already exposes. The reason-aware overload below is
-- still the only client-callable delivery status contract.
create or replace function public.admin_delivery_set_status(
  p_order_id uuid,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_da orders.delivery_assignments%rowtype;
  v_order orders.orders%rowtype;
  v_from text;
  v_next_order_status text;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode='42501';
  end if;

  select * into v_order
    from orders.orders
   where id = p_order_id
   for update;
  if not found or v_order.fulfillment_type <> 'delivery' then
    raise exception 'delivery order not found' using errcode='P0002';
  end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501';
  end if;

  select * into v_da
    from orders.delivery_assignments
   where order_id = p_order_id
     and is_current
   for update;
  if not found then
    raise exception 'delivery is unassigned' using errcode='22023';
  end if;

  v_from := v_da.status;
  if p_status not in ('picked_up','out_for_delivery','delivered','failed','cancelled')
     or (v_from='assigned' and p_status not in ('picked_up','cancelled','failed'))
     or (v_from='picked_up' and p_status not in ('out_for_delivery','failed','cancelled'))
     or (v_from='out_for_delivery' and p_status not in ('delivered','failed')) then
    raise exception 'invalid delivery status transition' using errcode='22023';
  end if;

  update orders.delivery_assignments
     set status = p_status,
         updated_at = now(),
         picked_up_at = case when p_status='picked_up' then now() else picked_up_at end,
         delivered_at = case when p_status='delivered' then now() else delivered_at end
   where id = v_da.id;

  if p_status='out_for_delivery' then
    v_next_order_status := 'out_for_delivery';
  elsif p_status='delivered' then
    v_next_order_status := 'completed';
  end if;

  if v_next_order_status is not null
     and v_order.status is distinct from v_next_order_status then
    if not exists (
      select 1
        from orders.status_transitions st
       where st.from_status = v_order.status
         and st.to_status = v_next_order_status
         and st.is_allowed
    ) then
      raise exception 'order lifecycle does not allow delivery transition'
        using errcode='22023';
    end if;
    update orders.orders
       set status = v_next_order_status,
           completed_at = case when v_next_order_status='completed' then now() else completed_at end
     where id = p_order_id;
    insert into orders.order_status_history (
      order_id, from_status, to_status, changed_by, note
    ) values (
      p_order_id, v_order.status, v_next_order_status, auth.uid(), 'delivery handoff'
    );
  end if;

  insert into orders.order_events (order_id, event_type, payload)
  values (
    p_order_id,
    'delivery_status_changed',
    jsonb_build_object('from', v_from, 'to', p_status)
  );
  return jsonb_build_object('ok', true);
end;
$fn$;

revoke all on function public.admin_delivery_set_status(uuid, text)
  from public, anon, authenticated;
grant execute on function public.admin_delivery_set_status(uuid, text)
  to service_role;

comment on function public.admin_delivery_set_status(uuid, text) is
  'Legacy delivery status contract retained for trusted server calls; client calls use the reason-aware overload.';

alter table orders.delivery_assignments
  drop constraint if exists delivery_assignments_status_check,
  add constraint delivery_assignments_status_check check (status in (
    'assigned', 'picked_up', 'out_for_delivery', 'delivered', 'failed',
    'customer_unavailable', 'customer_refused', 'invalid_address',
    'returning_to_branch', 'returned_to_branch', 'cancelled'
  ));

create or replace function public.admin_delivery_set_status(
  p_order_id uuid,
  p_status text,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_da orders.delivery_assignments%rowtype;
  v_order orders.orders%rowtype;
  v_from text;
  v_next_order_status text;
  v_actor uuid;
begin
  if not identity.is_staff() or not identity.has_permission('delivery.manage') then
    raise exception 'missing permission: delivery.manage' using errcode='42501';
  end if;

  select * into v_order from orders.orders where id=p_order_id for update;
  if not found or v_order.fulfillment_type <> 'delivery' then
    raise exception 'delivery order not found' using errcode='P0002';
  end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'delivery branch access denied' using errcode='42501';
  end if;

  select * into v_da from orders.delivery_assignments
    where order_id=p_order_id and is_current for update;
  if not found then
    raise exception 'delivery is unassigned' using errcode='22023';
  end if;
  select id into v_actor from identity.staff_members
    where user_id=auth.uid() and status='active';

  v_from := v_da.status;
  if p_status not in (
      'picked_up', 'out_for_delivery', 'delivered', 'failed',
      'customer_unavailable', 'customer_refused', 'invalid_address',
      'returning_to_branch', 'returned_to_branch'
    )
    or (v_from='assigned' and p_status <> 'picked_up')
    or (v_from='picked_up' and p_status not in (
      'out_for_delivery', 'failed', 'customer_unavailable',
      'customer_refused', 'invalid_address'
    ))
    or (v_from='out_for_delivery' and p_status not in (
      'delivered', 'failed', 'customer_unavailable',
      'customer_refused', 'invalid_address'
    ))
    or (v_from in (
      'failed', 'customer_unavailable', 'customer_refused', 'invalid_address'
    ) and p_status <> 'returning_to_branch')
    or (v_from='returning_to_branch' and p_status <> 'returned_to_branch') then
    raise exception 'invalid delivery status transition' using errcode='22023';
  end if;

  if p_status in (
      'failed', 'customer_unavailable', 'customer_refused',
      'invalid_address', 'returning_to_branch'
    ) and nullif(trim(coalesce(p_reason,'')), '') is null then
    raise exception 'delivery reason required' using errcode='22023';
  end if;

  update orders.delivery_assignments
    set status=p_status,
        updated_at=now(),
        picked_up_at=case when p_status='picked_up' then now() else picked_up_at end,
        delivered_at=case when p_status='delivered' then now() else delivered_at end
    where id=v_da.id;

  if p_status='out_for_delivery' then
    v_next_order_status := 'out_for_delivery';
  elsif p_status='delivered' then
    v_next_order_status := 'completed';
  end if;

  if v_next_order_status is not null
     and v_order.status is distinct from v_next_order_status then
    if not exists (
      select 1 from orders.status_transitions st
      where st.from_status=v_order.status
        and st.to_status=v_next_order_status
        and st.is_allowed
    ) then
      raise exception 'order lifecycle does not allow delivery transition'
        using errcode='22023';
    end if;
    update orders.orders
      set status=v_next_order_status,
          completed_at=case when v_next_order_status='completed' then now() else completed_at end
      where id=p_order_id;
    insert into orders.order_status_history(
      order_id, from_status, to_status, changed_by, note
    ) values (
      p_order_id, v_order.status, v_next_order_status, auth.uid(), 'delivery handoff'
    );
  end if;

  insert into orders.delivery_events(
    assignment_id, order_id, branch_id, actor_id,
    event_type, from_status, to_status, reason
  ) values (
    v_da.id, p_order_id, v_order.branch_id, v_actor,
    'status_changed', v_from, p_status, p_reason
  );
  insert into orders.order_events(order_id, event_type, payload)
  values (
    p_order_id,
    'delivery_status_changed',
    jsonb_build_object(
      'from', v_from, 'to', p_status, 'reason', p_reason,
      'assignment_id', v_da.id
    )
  );
  return jsonb_build_object('ok', true);
end;
$fn$;

-- Preserve a pre-existing service_role grant on the legacy RPC for trusted
-- server-only compatibility while removing every client-role path around the
-- reason-aware lifecycle contract.
do $block$
begin
  if to_regprocedure('public.admin_delivery_set_status(uuid,text)') is not null then
    execute 'revoke all on function public.admin_delivery_set_status(uuid,text) from public, anon, authenticated';
  end if;
end;
$block$;
revoke all on function public.admin_delivery_set_status(uuid,text,text)
  from public, anon;
grant execute on function public.admin_delivery_set_status(uuid,text,text)
  to authenticated;DO $postflight$
BEGIN
 IF NOT has_function_privilege('authenticated','public.admin_delivery_set_status(uuid,text,text)','EXECUTE') OR has_function_privilege('anon','public.admin_delivery_set_status(uuid,text,text)','EXECUTE') THEN RAISE EXCEPTION 'reason-aware delivery status grants incorrect'; END IF;
 IF has_function_privilege('authenticated','public.admin_delivery_set_status(uuid,text)','EXECUTE') OR NOT has_function_privilege('service_role','public.admin_delivery_set_status(uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'legacy delivery status remains client callable or server grant lost'; END IF;
 IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid='orders.delivery_events'::regclass) OR NOT (SELECT relrowsecurity FROM pg_class WHERE oid='orders.delivery_cash_collections'::regclass) THEN RAISE EXCEPTION 'delivery RLS verification failed'; END IF;
END;
$postflight$;
