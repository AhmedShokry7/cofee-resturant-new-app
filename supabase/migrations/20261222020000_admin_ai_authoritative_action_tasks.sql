-- Persist the server-side lifecycle for confirmation-gated Admin AI writes.
-- Conversation task traces remain a separate client-reported history record.
begin;

alter table public.admin_ai_tasks
  add column if not exists updated_at timestamptz not null default now(),
  add column if not exists cancelled_at timestamptz;

alter table public.admin_ai_tasks
  drop constraint if exists admin_ai_task_state_check;
alter table public.admin_ai_tasks
  add constraint admin_ai_task_state_check check (state in (
    'pending_confirmation', 'completed', 'partially_completed', 'blocked',
    'cancelled', 'expired'
  ));

create or replace function public.admin_ai_task_mark_receipt_completed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  update public.admin_ai_tasks task
     set state = 'completed',
         executed_at = new.executed_at,
         updated_at = now(),
         cancelled_at = null
   where task.id = new.task_id
     and task.staff_user_id = new.staff_user_id
     and task.conversation_id = new.conversation_id
     and task.source_operation = new.source_operation
     and task.state in ('pending_confirmation', 'completed');
  if not found then
    raise exception 'authoritative task state unavailable'
      using errcode = '40001';
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_admin_ai_task_receipt_completed
  on public.admin_ai_execution_receipts;
create trigger trg_admin_ai_task_receipt_completed
after insert on public.admin_ai_execution_receipts
for each row execute function public.admin_ai_task_mark_receipt_completed();

create or replace function public.admin_ai_execution_task_begin(
  p_conversation_id text,
  p_source_operation text,
  p_preview_id uuid default null,
  p_approval_token text default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_session text := nullif(auth.jwt()->>'session_id', '');
  v_table text;
  v_required_permission text;
  v_extra_permission text;
  v_expected_action text;
  v_preview jsonb;
  v_branch_id uuid;
  v_source_hash text;
  v_task_id uuid;
  v_existing_conversation text;
  v_state text;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if v_session is null then
    raise exception 'authenticated session required' using errcode = '42501';
  end if;
  if p_conversation_id is null
     or length(p_conversation_id) not between 1 and 80
     or p_source_operation is null then
    raise exception 'invalid task reference' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.admin_ai_conversations conversation
     where conversation.staff_user_id = v_uid
       and conversation.id = p_conversation_id
  ) then
    raise exception 'conversation not found' using errcode = '42501';
  end if;

  if p_source_operation in ('order_status', 'order_cancel') then
    if p_preview_id is not null or p_approval_token is null
       or p_approval_token !~ '^[0-9a-fA-F]{64}$' then
      raise exception 'invalid order task reference' using errcode = '22023';
    end if;
    v_source_hash := encode(extensions.digest(
      convert_to(p_approval_token, 'UTF8'), 'sha256'
    ), 'hex');
    select task.id, task.conversation_id, task.state
      into v_task_id, v_existing_conversation, v_state
      from public.admin_ai_tasks task
     where task.staff_user_id = v_uid
       and task.source_operation = p_source_operation
       and task.source_token_hash = v_source_hash;
    if found then
      if v_existing_conversation is distinct from p_conversation_id then
        raise exception 'task already bound to another conversation'
          using errcode = '42501';
      end if;
      return jsonb_build_object(
        'task_id', v_task_id, 'state', v_state,
        'provenance', 'server_action_lifecycle'
      );
    end if;
    select to_jsonb(preview) into v_preview
      from orders.admin_assistant_order_action_previews preview
     where preview.token_hash = v_source_hash
     for update;
    v_required_permission := case p_source_operation
      when 'order_cancel' then 'orders.cancel'
      else 'orders.status.update'
    end;
    if v_preview->>'action' is distinct from (
      case p_source_operation
        when 'order_cancel' then 'cancel' else 'status'
      end
    ) then
      raise exception 'order preview action mismatch' using errcode = '42501';
    end if;
  else
    if p_preview_id is null or p_approval_token is not null then
      raise exception 'invalid task preview reference' using errcode = '22023';
    end if;
    case p_source_operation
      when 'campaign_draft' then
        v_table := 'admin_assistant_campaign_draft_previews';
        v_required_permission := 'marketing.create';
      when 'targeted_campaign_draft' then
        v_table := 'admin_assistant_targeted_campaign_draft_previews';
        v_required_permission := 'marketing.create';
        v_extra_permission := 'marketing.audience.read';
      when 'branch_discount' then
        v_table := 'admin_assistant_branch_discount_previews';
        v_required_permission := 'catalog.product.write';
      when 'branch_availability' then
        v_table := 'admin_assistant_branch_availability_previews';
        v_required_permission := 'catalog.product.write';
      when 'branch_price' then
        v_table := 'admin_assistant_branch_price_previews';
        v_required_permission := 'catalog.product.write';
      when 'kitchen_ticket_status' then
        v_table := 'admin_assistant_kitchen_ticket_previews';
        v_required_permission := 'kitchen.manage';
        v_extra_permission := 'kitchen.read';
      when 'option_price_override' then
        v_table := 'admin_assistant_option_price_previews';
        v_required_permission := 'catalog.product.write';
      when 'category_state' then
        v_table := 'admin_assistant_category_state_previews';
        v_required_permission := 'catalog.category.write';
      when 'banner_state' then
        v_table := 'admin_assistant_banner_state_previews';
        v_required_permission := 'settings.write';
      when 'delivery_zone_update' then
        v_table := 'admin_assistant_delivery_zone_previews';
        v_required_permission := 'settings.write';
      when 'catalog_category_save' then
        v_table := 'admin_assistant_action_previews';
        v_required_permission := 'catalog.category.write';
        v_expected_action := 'catalog.category.save';
      when 'catalog_product_save' then
        v_table := 'admin_assistant_action_previews';
        v_required_permission := 'catalog.product.write';
        v_expected_action := 'catalog.product.save';
      when 'coupon_draft' then
        v_table := 'admin_assistant_action_previews';
        v_required_permission := 'settings.write';
        v_expected_action := 'marketing.coupon.save';
      when 'coupon_state' then
        v_table := 'admin_assistant_action_previews';
        v_required_permission := 'settings.write';
        v_expected_action := 'marketing.coupon.activate';
      else
        raise exception 'unsupported task source' using errcode = '22023';
    end case;

    select task.id, task.conversation_id, task.state
      into v_task_id, v_existing_conversation, v_state
      from public.admin_ai_tasks task
     where task.staff_user_id = v_uid
       and task.source_operation = p_source_operation
       and task.source_preview_id = p_preview_id;
    if found then
      if v_existing_conversation is distinct from p_conversation_id then
        raise exception 'task already bound to another conversation'
          using errcode = '42501';
      end if;
      return jsonb_build_object(
        'task_id', v_task_id, 'state', v_state,
        'provenance', 'server_action_lifecycle'
      );
    end if;

    execute format(
      'select to_jsonb(preview) from _ops.%I preview where preview.id = $1 for update',
      v_table
    ) into v_preview using p_preview_id;
  end if;

  if v_preview is null
     or nullif(v_preview->>'actor_user_id', '')::uuid is distinct from v_uid
     or nullif(v_preview->>'auth_session_id', '') is distinct from v_session
     or nullif(v_preview->>'consumed_at', '') is not null
     or nullif(v_preview->>'expires_at', '') is null
     or nullif(v_preview->>'expires_at', '')::timestamptz <= now() then
    raise exception 'active actor-bound preview required' using errcode = '42501';
  end if;
  if v_expected_action is not null
     and v_preview->>'action_type' is distinct from v_expected_action then
    raise exception 'task preview action mismatch' using errcode = '42501';
  end if;
  if not identity.has_permission(v_required_permission)
     or (v_extra_permission is not null
       and not identity.has_permission(v_extra_permission)) then
    raise exception 'missing task permission' using errcode = '42501';
  end if;
  v_branch_id := nullif(v_preview->>'branch_id', '')::uuid;
  if v_branch_id is not null and not identity.can_manage_branch(v_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  insert into public.admin_ai_tasks (
    staff_user_id, conversation_id, source_operation,
    source_preview_id, source_token_hash, state, created_at, updated_at
  ) values (
    v_uid, p_conversation_id, p_source_operation,
    p_preview_id, v_source_hash, 'pending_confirmation', now(), now()
  ) on conflict do nothing returning id into v_task_id;
  if v_task_id is null then
    select task.id, task.conversation_id, task.state
      into v_task_id, v_existing_conversation, v_state
      from public.admin_ai_tasks task
     where task.staff_user_id = v_uid
       and task.source_operation = p_source_operation
       and ((p_preview_id is not null and task.source_preview_id = p_preview_id)
         or (v_source_hash is not null and task.source_token_hash = v_source_hash));
    if v_existing_conversation is distinct from p_conversation_id then
      raise exception 'task already bound to another conversation'
        using errcode = '42501';
    end if;
  else
    v_state := 'pending_confirmation';
  end if;
  return jsonb_build_object(
    'task_id', v_task_id, 'state', v_state,
    'provenance', 'server_action_lifecycle'
  );
end;
$function$;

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
  v_exists boolean;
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
    delete from orders.admin_assistant_order_action_previews preview
     where preview.token_hash = v_task.source_token_hash
       and preview.actor_user_id = v_uid
       and preview.consumed_at is null;
    get diagnostics v_deleted = row_count;
    if v_deleted = 0 then
      if exists (select 1 from orders.admin_assistant_order_action_previews preview
        where preview.token_hash = v_task.source_token_hash
          and preview.consumed_at is not null) then
        raise exception 'executed task cannot be cancelled' using errcode = '40001';
      end if;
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
    execute format(
      'select exists (select 1 from _ops.%I preview where preview.id = $1 and preview.consumed_at is not null)',
      v_table
    ) into v_exists using v_task.source_preview_id;
    if v_exists then
      raise exception 'executed task cannot be cancelled' using errcode = '40001';
    end if;
    execute format(
      'delete from _ops.%I preview where preview.id = $1 and preview.actor_user_id = $2 and preview.consumed_at is null',
      v_table
    ) using v_task.source_preview_id, v_uid;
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

create or replace function public.admin_ai_execution_task_source_consumed(
  p_task_id uuid
) returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_task public.admin_ai_tasks%rowtype;
  v_table text;
  v_consumed boolean := false;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select task.* into v_task from public.admin_ai_tasks task
   where task.id = p_task_id and task.staff_user_id = v_uid;
  if not found then
    raise exception 'task not found' using errcode = '42501';
  end if;
  if v_task.source_token_hash is not null then
    select preview.consumed_at is not null into v_consumed
      from orders.admin_assistant_order_action_previews preview
     where preview.token_hash = v_task.source_token_hash
       and preview.actor_user_id = v_uid;
    return coalesce(v_consumed, false);
  end if;
  v_table := case v_task.source_operation
    when 'campaign_draft' then 'admin_assistant_campaign_draft_previews'
    when 'targeted_campaign_draft' then 'admin_assistant_targeted_campaign_draft_previews'
    when 'branch_discount' then 'admin_assistant_branch_discount_previews'
    when 'branch_availability' then 'admin_assistant_branch_availability_previews'
    when 'branch_price' then 'admin_assistant_branch_price_previews'
    when 'kitchen_ticket_status' then 'admin_assistant_kitchen_ticket_previews'
    when 'option_price_override' then 'admin_assistant_option_price_previews'
    when 'category_state' then 'admin_assistant_category_state_previews'
    when 'banner_state' then 'admin_assistant_banner_state_previews'
    when 'delivery_zone_update' then 'admin_assistant_delivery_zone_previews'
    when 'catalog_category_save' then 'admin_assistant_action_previews'
    when 'catalog_product_save' then 'admin_assistant_action_previews'
    when 'coupon_draft' then 'admin_assistant_action_previews'
    when 'coupon_state' then 'admin_assistant_action_previews'
    else null
  end;
  if v_table is null then return false; end if;
  execute format(
    'select coalesce((select preview.consumed_at is not null from _ops.%I preview where preview.id = $1 and preview.actor_user_id = $2), false)',
    v_table
  ) into v_consumed using v_task.source_preview_id, v_uid;
  return coalesce(v_consumed, false);
end;
$function$;

create or replace function public.admin_ai_execution_tasks_list(p_conversation_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or not exists (select 1 from public.admin_ai_conversations conversation
       where conversation.staff_user_id = v_uid
         and conversation.id = p_conversation_id) then
    raise exception 'conversation not found' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'task_id', task.id,
      'source_operation', task.source_operation,
      'state', task.state,
      'created_at', task.created_at,
      'updated_at', task.updated_at,
      'executed_at', task.executed_at,
      'cancelled_at', task.cancelled_at,
      'source_consumed', public.admin_ai_execution_task_source_consumed(task.id),
      'source_expired', public.admin_ai_execution_task_source_expired(task.id),
      'receipt_verified', receipt.id is not null,
      'provenance', 'server_action_lifecycle'
    ) order by task.created_at desc)
    from (
      select owned.* from public.admin_ai_tasks owned
       where owned.staff_user_id = v_uid
         and owned.conversation_id = p_conversation_id
       order by owned.created_at desc
       limit 50
    ) task
    left join public.admin_ai_execution_receipts receipt
      on receipt.task_id = task.id
     and receipt.staff_user_id = task.staff_user_id
  ), '[]'::jsonb);
end;
$function$;

create or replace function public.admin_ai_execution_task_source_expired(
  p_task_id uuid
) returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_task public.admin_ai_tasks%rowtype;
  v_table text;
  v_expired boolean := false;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select task.* into v_task from public.admin_ai_tasks task
   where task.id = p_task_id and task.staff_user_id = v_uid;
  if not found then
    raise exception 'task not found' using errcode = '42501';
  end if;
  if v_task.source_token_hash is not null then
    select preview.expires_at <= now() into v_expired
      from orders.admin_assistant_order_action_previews preview
     where preview.token_hash = v_task.source_token_hash
       and preview.actor_user_id = v_uid
       and preview.consumed_at is null;
    return coalesce(v_expired, false);
  end if;
  v_table := case v_task.source_operation
    when 'campaign_draft' then 'admin_assistant_campaign_draft_previews'
    when 'targeted_campaign_draft' then 'admin_assistant_targeted_campaign_draft_previews'
    when 'branch_discount' then 'admin_assistant_branch_discount_previews'
    when 'branch_availability' then 'admin_assistant_branch_availability_previews'
    when 'branch_price' then 'admin_assistant_branch_price_previews'
    when 'kitchen_ticket_status' then 'admin_assistant_kitchen_ticket_previews'
    when 'option_price_override' then 'admin_assistant_option_price_previews'
    when 'category_state' then 'admin_assistant_category_state_previews'
    when 'banner_state' then 'admin_assistant_banner_state_previews'
    when 'delivery_zone_update' then 'admin_assistant_delivery_zone_previews'
    when 'catalog_category_save' then 'admin_assistant_action_previews'
    when 'catalog_product_save' then 'admin_assistant_action_previews'
    when 'coupon_draft' then 'admin_assistant_action_previews'
    when 'coupon_state' then 'admin_assistant_action_previews'
    else null
  end;
  if v_table is null then return false; end if;
  execute format(
    'select coalesce((select preview.expires_at <= now() from _ops.%I preview where preview.id = $1 and preview.actor_user_id = $2 and preview.consumed_at is null), false)',
    v_table
  ) into v_expired using v_task.source_preview_id, v_uid;
  return coalesce(v_expired, false);
end;
$function$;

create or replace function public.admin_ai_execution_task_recover(p_task_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_session text := coalesce(auth.jwt()->>'session_id', '');
  v_task public.admin_ai_tasks%rowtype;
  v_preview orders.admin_assistant_order_action_previews%rowtype;
  v_order orders.orders%rowtype;
  v_receipt public.admin_ai_execution_receipts%rowtype;
  v_receipt_id uuid;
  v_event_type text;
  v_permission text;
  v_operation text := 'order_status';
  v_table text;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select task.* into v_task
    from public.admin_ai_tasks task
   where task.id = p_task_id and task.staff_user_id = v_uid
   for update;
  if not found then
    raise exception 'task not found' using errcode = '42501';
  end if;
  if exists (
    select 1 from public.admin_ai_execution_receipts receipt
     where receipt.task_id = v_task.id
       and receipt.staff_user_id = v_uid
       and receipt.conversation_id = v_task.conversation_id
  ) then
    select receipt.* into v_receipt
      from public.admin_ai_execution_receipts receipt
     where receipt.task_id = v_task.id and receipt.staff_user_id = v_uid;
    return jsonb_build_object(
      'task_id', v_task.id, 'state', 'completed', 'receipt_verified', true,
      'receipt', jsonb_build_object(
        'id', v_receipt.id, 'operation', v_receipt.operation,
        'record', coalesce(v_receipt.record_label, v_receipt.record_id::text),
        'status', v_receipt.status, 'executed_at', v_receipt.executed_at
      ), 'provenance', 'server_action_lifecycle'
    );
  end if;
  if not public.admin_ai_execution_task_source_consumed(v_task.id)
     and public.admin_ai_execution_task_source_expired(v_task.id) then
    update public.admin_ai_tasks task
       set state = 'expired', updated_at = now()
     where task.id = v_task.id and task.state = 'pending_confirmation';
    if v_task.source_token_hash is not null then
      delete from orders.admin_assistant_order_action_previews preview
       where preview.token_hash = v_task.source_token_hash
         and preview.actor_user_id = v_uid and preview.consumed_at is null;
    else
      v_table := case v_task.source_operation
        when 'campaign_draft' then 'admin_assistant_campaign_draft_previews'
        when 'targeted_campaign_draft' then 'admin_assistant_targeted_campaign_draft_previews'
        when 'branch_discount' then 'admin_assistant_branch_discount_previews'
        when 'branch_availability' then 'admin_assistant_branch_availability_previews'
        when 'branch_price' then 'admin_assistant_branch_price_previews'
        when 'kitchen_ticket_status' then 'admin_assistant_kitchen_ticket_previews'
        when 'option_price_override' then 'admin_assistant_option_price_previews'
        when 'category_state' then 'admin_assistant_category_state_previews'
        when 'banner_state' then 'admin_assistant_banner_state_previews'
        when 'delivery_zone_update' then 'admin_assistant_delivery_zone_previews'
        when 'catalog_category_save' then 'admin_assistant_action_previews'
        when 'catalog_product_save' then 'admin_assistant_action_previews'
        when 'coupon_draft' then 'admin_assistant_action_previews'
        when 'coupon_state' then 'admin_assistant_action_previews'
        else null
      end;
      if v_table is not null then
        execute format(
          'delete from _ops.%I preview where preview.id = $1 and preview.actor_user_id = $2 and preview.consumed_at is null',
          v_table
        ) using v_task.source_preview_id, v_uid;
      end if;
    end if;
    return jsonb_build_object(
      'task_id', v_task.id, 'state', 'expired', 'receipt_verified', false,
      'provenance', 'server_action_lifecycle'
    );
  end if;
  if v_task.source_preview_id is not null then
    if not public.admin_ai_execution_task_source_consumed(v_task.id) then
      return jsonb_build_object(
        'task_id', v_task.id, 'state', v_task.state,
        'receipt_verified', false, 'source_consumed', false,
        'provenance', 'server_action_lifecycle'
      );
    end if;
    perform public.admin_ai_execution_receipt_capture(
      v_task.conversation_id, v_task.source_operation, v_task.source_preview_id
    );
    select receipt.* into v_receipt
      from public.admin_ai_execution_receipts receipt
     where receipt.task_id = v_task.id and receipt.staff_user_id = v_uid;
    return jsonb_build_object(
      'task_id', v_task.id, 'state', 'completed', 'receipt_verified', true,
      'receipt', jsonb_build_object(
        'id', v_receipt.id, 'operation', v_receipt.operation,
        'record', coalesce(v_receipt.record_label, v_receipt.record_id::text),
        'status', v_receipt.status, 'executed_at', v_receipt.executed_at
      ), 'provenance', 'server_action_lifecycle'
    );
  end if;

  if v_task.source_token_hash is null
     or v_task.source_operation not in ('order_status', 'order_cancel') then
    raise exception 'task source cannot be recovered' using errcode = '22023';
  end if;
  select preview.* into v_preview
    from orders.admin_assistant_order_action_previews preview
   where preview.token_hash = v_task.source_token_hash
   for update;
  if not found or v_preview.actor_user_id is distinct from v_uid
     or v_preview.auth_session_id is distinct from v_session then
    raise exception 'owned order preview unavailable' using errcode = '42501';
  end if;
  if v_preview.consumed_at is null then
    if v_preview.expires_at <= now() then
      update public.admin_ai_tasks task
         set state = 'expired', updated_at = now()
       where task.id = v_task.id and task.state = 'pending_confirmation';
      delete from orders.admin_assistant_order_action_previews preview
       where preview.token_hash = v_task.source_token_hash
         and preview.consumed_at is null;
      return jsonb_build_object(
        'task_id', v_task.id, 'state', 'expired', 'receipt_verified', false,
        'provenance', 'server_action_lifecycle'
      );
    end if;
    return jsonb_build_object(
      'task_id', v_task.id, 'state', v_task.state,
      'receipt_verified', false, 'source_consumed', false,
      'provenance', 'server_action_lifecycle'
    );
  end if;
  if v_preview.action = 'cancel' and v_task.source_operation = 'order_cancel' then
    v_event_type := 'assistant.order.cancel';
    v_permission := 'orders.cancel';
  elsif v_preview.action = 'status' and v_task.source_operation = 'order_status' then
    v_event_type := 'assistant.order.status';
    v_permission := 'orders.status.update';
  else
    raise exception 'order action does not match task' using errcode = '42501';
  end if;
  if v_preview.result->>'ok' is distinct from 'true'
     or not identity.has_permission(v_permission)
     or not identity.can_manage_branch(v_preview.branch_id) then
    raise exception 'order receipt cannot be verified for current permissions'
      using errcode = '42501';
  end if;
  select order_row.* into v_order
    from orders.orders order_row
   where order_row.id = v_preview.order_id;
  if not found or coalesce(v_order.test_only, false)
     or v_order.branch_id is distinct from v_preview.branch_id
     or v_order.order_number is distinct from v_preview.result->>'order_number'
     or v_order.status is distinct from v_preview.result->>'new_status'
     or not exists (
       select 1 from orders.order_events event
        where event.order_id = v_preview.order_id
          and event.event_type = v_event_type
          and event.payload->>'approval' = v_task.source_token_hash
          and event.payload->>'actor_user_id' = v_uid::text
     ) then
    raise exception 'saved order state could not be recovered'
      using errcode = '40001';
  end if;
  v_operation := 'order_status';
  insert into public.admin_ai_execution_receipts (
    task_id, staff_user_id, conversation_id, source_operation,
    source_token_hash, operation, record_id, record_label, branch_id,
    status, executed_at
  ) values (
    v_task.id, v_uid, v_task.conversation_id, v_task.source_operation,
    v_task.source_token_hash, v_operation, v_order.id, v_order.order_number,
    v_order.branch_id, v_preview.result->>'new_status', v_preview.consumed_at
  ) on conflict (staff_user_id, source_operation, source_token_hash)
    do nothing returning id into v_receipt_id;
  if v_receipt_id is null then
    select receipt.id into v_receipt_id
      from public.admin_ai_execution_receipts receipt
     where receipt.staff_user_id = v_uid
       and receipt.source_operation = v_task.source_operation
       and receipt.source_token_hash = v_task.source_token_hash
       and receipt.task_id = v_task.id
       and receipt.conversation_id = v_task.conversation_id;
    if v_receipt_id is null then
      raise exception 'order recovery receipt belongs to another task'
        using errcode = '42501';
    end if;
  end if;
  select receipt.* into v_receipt
    from public.admin_ai_execution_receipts receipt where receipt.id = v_receipt_id;
  return jsonb_build_object(
    'task_id', v_task.id, 'state', 'completed', 'receipt_verified', true,
    'receipt', jsonb_build_object(
      'id', v_receipt.id, 'operation', v_receipt.operation,
      'record', coalesce(v_receipt.record_label, v_receipt.record_id::text),
      'status', v_receipt.status, 'executed_at', v_receipt.executed_at
    ), 'provenance', 'server_action_lifecycle'
  );
end;
$function$;

revoke all on function public.admin_ai_task_mark_receipt_completed()
  from public, anon, authenticated;
revoke all on function public.admin_ai_execution_task_begin(text, text, uuid, text)
  from public, anon;
revoke all on function public.admin_ai_execution_task_cancel(uuid)
  from public, anon;
revoke all on function public.admin_ai_execution_tasks_list(text)
  from public, anon;
revoke all on function public.admin_ai_execution_task_source_consumed(uuid)
  from public, anon;
revoke all on function public.admin_ai_execution_task_source_expired(uuid)
  from public, anon;
revoke all on function public.admin_ai_execution_task_recover(uuid)
  from public, anon;
grant execute on function public.admin_ai_execution_task_begin(text, text, uuid, text)
  to authenticated;
grant execute on function public.admin_ai_execution_task_cancel(uuid)
  to authenticated;
grant execute on function public.admin_ai_execution_tasks_list(text)
  to authenticated;
grant execute on function public.admin_ai_execution_task_source_consumed(uuid)
  to authenticated;
grant execute on function public.admin_ai_execution_task_source_expired(uuid)
  to authenticated;
grant execute on function public.admin_ai_execution_task_recover(uuid)
  to authenticated;

comment on function public.admin_ai_execution_task_begin(text, text, uuid, text) is
  'Creates an owner-scoped, server-validated pending task for an existing short-lived confirmation preview. It never executes the business action.';
comment on function public.admin_ai_execution_tasks_list(text) is
  'Lists server-owned action lifecycle states. A completed state is paired with a server-verified execution receipt; client conversation traces are stored separately.';

notify pgrst, 'reload schema';
commit;
