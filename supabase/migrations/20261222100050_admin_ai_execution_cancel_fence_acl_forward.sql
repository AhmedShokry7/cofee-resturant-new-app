-- Reapply the confirmation/cancellation serialization after the action-task
-- schema bridge and remove the default PUBLIC execution grant.
begin;

create or replace function public.admin_ai_execution_task_cancel(p_task_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_task public.admin_ai_tasks%rowtype;
  v_table text;
  v_consumed boolean;
  v_deleted integer;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select task.* into v_task from public.admin_ai_tasks task
   where task.id = p_task_id and task.staff_user_id = v_uid
   for update;
  if not found then
    raise exception 'task not found' using errcode = '42501';
  end if;
  if v_task.state <> 'pending_confirmation' then
    return jsonb_build_object(
      'task_id', v_task.id, 'state', v_task.state,
      'provenance', 'server_action_lifecycle'
    );
  end if;

  if v_task.source_token_hash is not null then
    select preview.consumed_at is not null into v_consumed
      from orders.admin_assistant_order_action_previews preview
     where preview.token_hash = v_task.source_token_hash
       and preview.actor_user_id = v_uid
     for update;
    if v_consumed is distinct from false then
      raise exception 'execution state unavailable; recover receipt before cancellation'
        using errcode = '40001';
    end if;
    delete from orders.admin_assistant_order_action_previews preview
     where preview.token_hash = v_task.source_token_hash
       and preview.actor_user_id = v_uid
       and preview.consumed_at is null;
    get diagnostics v_deleted = row_count;
    if v_deleted <> 1 then
      raise exception 'execution state changed during cancellation'
        using errcode = '40001';
    end if;
  else
    v_table := case
      when v_task.source_operation = 'campaign_draft'
        then 'admin_assistant_campaign_draft_previews'
      when v_task.source_operation = 'targeted_campaign_draft'
        then 'admin_assistant_targeted_campaign_draft_previews'
      when v_task.source_operation = 'branch_discount'
        then 'admin_assistant_branch_discount_previews'
      when v_task.source_operation = 'branch_availability'
        then 'admin_assistant_branch_availability_previews'
      when v_task.source_operation = 'branch_price'
        then 'admin_assistant_branch_price_previews'
      when v_task.source_operation = 'kitchen_ticket_status'
        then 'admin_assistant_kitchen_ticket_previews'
      when v_task.source_operation = 'option_price_override'
        then 'admin_assistant_option_price_previews'
      when v_task.source_operation = 'category_state'
        then 'admin_assistant_category_state_previews'
      when v_task.source_operation = 'banner_state'
        then 'admin_assistant_banner_state_previews'
      when v_task.source_operation = 'delivery_zone_update'
        then 'admin_assistant_delivery_zone_previews'
      when v_task.source_operation in (
        'catalog_category_save', 'catalog_product_save', 'coupon_draft', 'coupon_state'
      ) then 'admin_assistant_action_previews'
      else null
    end;
    if v_table is null then
      raise exception 'unsupported task source' using errcode = '22023';
    end if;
    v_consumed := null;
    execute format(
      'select preview.consumed_at is not null from _ops.%I preview where preview.id = $1 and preview.actor_user_id = $2 for update',
      v_table
    ) into v_consumed using v_task.source_preview_id, v_uid;
    if v_consumed is distinct from false then
      raise exception 'execution state unavailable; recover receipt before cancellation'
        using errcode = '40001';
    end if;
    execute format(
      'delete from _ops.%I preview where preview.id = $1 and preview.actor_user_id = $2 and preview.consumed_at is null',
      v_table
    ) using v_task.source_preview_id, v_uid;
    get diagnostics v_deleted = row_count;
    if v_deleted <> 1 then
      raise exception 'execution state changed during cancellation'
        using errcode = '40001';
    end if;
  end if;

  update public.admin_ai_tasks task
     set state = 'cancelled', cancelled_at = now(), updated_at = now()
   where task.id = v_task.id and task.staff_user_id = v_uid
     and task.state = 'pending_confirmation';
  return jsonb_build_object(
    'task_id', v_task.id, 'state', 'cancelled',
    'provenance', 'server_action_lifecycle'
  );
end;
$function$;

revoke all on function public.admin_ai_execution_task_cancel(uuid)
  from public, anon;
grant execute on function public.admin_ai_execution_task_cancel(uuid)
  to authenticated;

commit;
