-- Preserve the deployed service-only two-argument delivery RPC before the
-- forward security completion migration (305) revokes client access. The
-- reason-aware three-argument RPC remains the authenticated client contract.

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
