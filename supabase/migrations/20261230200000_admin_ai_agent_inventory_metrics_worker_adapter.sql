-- Durable, branch-fenced raw-material inventory aggregate read.
begin;

create or replace function public.admin_ai_agent_task_delegate_inventory_metrics(
  p_task_run_id uuid,
  p_step_key text,
  p_branch_id uuid,
  p_worker_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_authorization jsonb;
  v_delegation public.admin_ai_agent_task_delegations%rowtype;
  v_staff_user_id uuid;
begin
  v_authorization := public.admin_ai_agent_task_delegate_authorize(
    p_task_run_id, p_step_key, 'get_inventory_metrics', p_branch_id,
    p_worker_id, p_lease_token, p_lease_generation);
  v_staff_user_id := (v_authorization->>'staff_user_id')::uuid;

  select delegation.* into v_delegation
    from public.admin_ai_agent_task_delegations delegation
   where delegation.task_run_id = p_task_run_id
     and delegation.staff_user_id = v_staff_user_id
     and delegation.revoked_at is null
     and delegation.expires_at > now()
     and delegation.lease_generation = p_lease_generation
   for share;
  if not found or cardinality(v_delegation.allowed_branch_ids) = 0 then
    raise exception 'delegated branch set unavailable' using errcode = '42501';
  end if;
  if exists (
    select 1
      from unnest(v_delegation.allowed_branch_ids) as allowed(branch_id)
     where not identity.admin_ai_staff_can_manage_branch(
       v_staff_user_id, allowed.branch_id)
  ) then
    raise exception 'delegated branch scope was revoked' using errcode = '42501';
  end if;
  if p_branch_id is not null
     and not p_branch_id = any(v_delegation.allowed_branch_ids) then
    raise exception 'requested branch is outside delegated scope'
      using errcode = '42501';
  end if;

  return (
    with scoped_branches as materialized (
      select branch_id
        from unnest(v_delegation.allowed_branch_ids) as allowed(branch_id)
       where p_branch_id is null or branch_id = p_branch_id
    ), stock as materialized (
      select material.id, material.category, material.unit_cost,
             material.reorder_level,
             coalesce(sum(stock_row.quantity_on_hand), 0) as quantity
        from inventory.raw_materials material
        left join inventory.raw_material_stock stock_row
          on stock_row.material_id = material.id
         and stock_row.branch_id in (select branch_id from scoped_branches)
       group by material.id, material.category, material.unit_cost,
                material.reorder_level
    )
    select jsonb_build_object(
      'total', count(*)::integer,
      'out', count(*) filter (where quantity <= 0)::integer,
      'low', count(*) filter (
        where quantity > 0 and quantity <= reorder_level
      )::integer,
      'stock_value', coalesce(round(sum(quantity * unit_cost), 2), 0),
      'categories', count(distinct nullif(btrim(category), ''))::integer,
      'branches', (select count(*)::integer from scoped_branches),
      'latest_movement_at', (
        select max(movement.created_at)
          from inventory.raw_material_movements movement
         where movement.branch_id in (select branch_id from scoped_branches)
      ),
      'authorization', 'staff_scoped_agent_delegation'
    )
    from stock
  );
end;
$function$;

revoke all on function public.admin_ai_agent_task_delegate_inventory_metrics(
  uuid, text, uuid, uuid, text, bigint
) from public, anon, authenticated;
grant execute on function public.admin_ai_agent_task_delegate_inventory_metrics(
  uuid, text, uuid, uuid, text, bigint
) to service_role;

commit;
