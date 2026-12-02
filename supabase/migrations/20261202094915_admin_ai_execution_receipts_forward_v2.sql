-- Forward-only release for the owner-authorized AI assistant implementation.

-- Durable, server-derived task and receipt metadata for confirmed assistant writes.
-- The client supplies only an owned conversation and a preview reference;
-- operation, record, branch, and status come from a consumed preview result.
create table if not exists public.admin_ai_tasks (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_user_id uuid not null,
  conversation_id text not null,
  source_operation text not null,
  source_preview_id uuid,
  source_token_hash text,
  state text not null default 'completed',
  created_at timestamptz not null default now(),
  executed_at timestamptz,
  foreign key (staff_user_id, conversation_id)
    references public.admin_ai_conversations(staff_user_id, id) on delete cascade,
  unique (id, staff_user_id, conversation_id, source_operation),
  unique (staff_user_id, source_operation, source_preview_id),
  unique (staff_user_id, source_operation, source_token_hash),
  constraint admin_ai_task_one_source check (
    num_nonnulls(source_preview_id, source_token_hash) = 1
  ),
  constraint admin_ai_task_state_check check (state in (
    'pending_confirmation', 'completed', 'partially_completed', 'blocked'
  )),
  constraint admin_ai_task_completion_check check (
    state <> 'completed' or executed_at is not null
  )
);

create index if not exists ix_admin_ai_tasks_owner_conversation
  on public.admin_ai_tasks (staff_user_id, conversation_id, created_at desc);
alter table public.admin_ai_tasks enable row level security;
revoke all on public.admin_ai_tasks from public, anon, authenticated;

create table if not exists public.admin_ai_execution_receipts (
  id uuid primary key default extensions.gen_random_uuid(),
  task_id uuid not null unique,
  staff_user_id uuid not null,
  conversation_id text not null,
  source_operation text not null,
  source_preview_id uuid,
  source_token_hash text,
  operation text not null,
  record_id uuid not null,
  record_label text,
  branch_id uuid,
  status text not null,
  executed_at timestamptz not null,
  foreign key (staff_user_id, conversation_id)
    references public.admin_ai_conversations(staff_user_id, id) on delete cascade,
  foreign key (task_id, staff_user_id, conversation_id, source_operation)
    references public.admin_ai_tasks(id, staff_user_id, conversation_id, source_operation)
    on delete cascade,
  unique (staff_user_id, source_operation, source_preview_id),
  unique (staff_user_id, source_operation, source_token_hash),
  constraint admin_ai_receipt_one_source check (
    num_nonnulls(source_preview_id, source_token_hash) = 1
  ),
  constraint admin_ai_receipt_operation_check check (source_operation in (
    'campaign_draft', 'targeted_campaign_draft', 'branch_discount',
    'branch_availability', 'branch_price', 'option_price_override',
    'category_state', 'banner_state', 'delivery_zone_update',
    'catalog_category_save', 'catalog_product_save', 'coupon_draft',
    'coupon_state', 'order_status', 'order_cancel', 'kitchen_ticket_status'
  )),
  constraint admin_ai_receipt_conversation_length check (
    length(conversation_id) between 1 and 80
  ),
  constraint admin_ai_receipt_record_label_length check (
    record_label is null or length(record_label) between 1 and 80
  )
);

create index if not exists ix_admin_ai_receipts_owner_conversation
  on public.admin_ai_execution_receipts
  (staff_user_id, conversation_id, executed_at desc);
alter table public.admin_ai_execution_receipts enable row level security;
revoke all on public.admin_ai_execution_receipts from public, anon, authenticated;

create or replace function public.admin_ai_execution_receipt_capture(
  p_conversation_id text, p_source_operation text, p_preview_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_actor uuid;
  v_branch uuid;
  v_consumed timestamptz;
  v_result jsonb;
  v_operation text;
  v_record_key text;
  v_record_id uuid;
  v_record_label text;
  v_status text;
  v_permission text;
  v_id uuid;
  v_task_id uuid;
  v_existing_task uuid;
  v_existing_conversation text;
  v_target uuid;
  v_payload jsonb;
  v_action_type text;
  v_verified boolean := false;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or p_preview_id is null then
    raise exception 'invalid receipt reference' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.admin_ai_conversations c
     where c.staff_user_id = v_uid and c.id = p_conversation_id
  ) then
    raise exception 'conversation not found' using errcode = '42501';
  end if;

  case p_source_operation
    when 'campaign_draft' then
      select actor_user_id, null::uuid, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_campaign_draft_previews where id = p_preview_id;
      v_operation := 'campaign_draft';
      v_record_key := 'campaign_id';
      v_permission := 'marketing.create';
    when 'targeted_campaign_draft' then
      select actor_user_id, null::uuid, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_targeted_campaign_draft_previews where id = p_preview_id;
      v_operation := 'campaign_draft';
      v_record_key := 'campaign_id';
      v_permission := 'marketing.create';
    when 'branch_discount' then
      select actor_user_id, branch_id, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_branch_discount_previews where id = p_preview_id;
      v_operation := 'branch_discount';
      v_record_key := 'product_id';
      v_permission := 'catalog.product.write';
    when 'branch_availability' then
      select actor_user_id, branch_id, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_branch_availability_previews where id = p_preview_id;
      v_operation := 'branch_availability';
      v_record_key := 'product_id';
      v_permission := 'catalog.product.write';
    when 'branch_price' then
      select actor_user_id, branch_id, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_branch_price_previews where id = p_preview_id;
      v_operation := 'branch_price';
      v_record_key := 'product_id';
      v_permission := 'catalog.product.write';
    when 'kitchen_ticket_status' then
      select actor_user_id, branch_id, consumed_at, result,
             ticket_id, order_number, target_status
        into v_actor, v_branch, v_consumed, v_result,
             v_target, v_record_label, v_action_type
        from _ops.admin_assistant_kitchen_ticket_previews where id = p_preview_id;
      v_operation := 'kitchen_ticket_status';
      v_record_key := 'ticket_id';
      v_permission := 'kitchen.manage';
      v_verified := v_result->>'ok' = 'true'
        and v_result->>'verified' = 'true'
        and v_result->>'ticket_id' = v_target::text
        and v_result->>'order_number' = v_record_label
        and v_result->>'ticket_status' = v_action_type
        and exists (select 1 from kitchen.tickets t
          join orders.orders o on o.id = t.order_id
          where t.id = v_target and t.branch_id = v_branch
            and t.status = v_action_type
            and o.order_number = v_record_label
            and o.status = v_result->>'order_status');
    when 'option_price_override' then
      select actor_user_id, null::uuid, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_option_price_previews where id = p_preview_id;
      v_operation := 'option_price_override';
      v_record_key := 'product_id';
      v_permission := 'catalog.product.write';
    when 'category_state' then
      select actor_user_id, null::uuid, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_category_state_previews where id = p_preview_id;
      v_operation := 'category_state';
      v_record_key := 'category_id';
      v_permission := 'catalog.category.write';
    when 'banner_state' then
      select actor_user_id, null::uuid, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_banner_state_previews where id = p_preview_id;
      v_operation := 'banner_state';
      v_record_key := 'banner_id';
      v_permission := 'settings.write';
    when 'delivery_zone_update' then
      select actor_user_id, branch_id, consumed_at, result
        into v_actor, v_branch, v_consumed, v_result
        from _ops.admin_assistant_delivery_zone_previews where id = p_preview_id;
      v_operation := 'delivery_zone_update';
      v_record_key := 'zone_id';
      v_permission := 'settings.write';
    when 'catalog_category_save' then
      select actor_user_id, null::uuid, consumed_at, result,
             target_id, payload, action_type
        into v_actor, v_branch, v_consumed, v_result,
             v_target, v_payload, v_action_type
        from _ops.admin_assistant_action_previews where id = p_preview_id;
      v_operation := case when v_target is null
        then 'category_creation' else 'category_update' end;
      v_record_key := 'id';
      v_permission := 'catalog.category.write';
      v_verified := v_action_type = 'catalog.category.save'
        and v_result->>'action_type' = v_action_type
        and (v_target is null or v_result->>'id' = v_target::text)
        and v_result->>'name_ar' = btrim(v_payload->>'name_ar')
        and v_result->>'name_en' = btrim(v_payload->>'name_en')
        and v_result->>'description_ar' is not distinct from
          nullif(btrim(coalesce(v_payload->>'description_ar', '')), '')
        and v_result->>'description_en' is not distinct from
          nullif(btrim(coalesce(v_payload->>'description_en', '')), '');
    when 'catalog_product_save' then
      select actor_user_id, branch_id, consumed_at, result,
             target_id, payload, action_type
        into v_actor, v_branch, v_consumed, v_result,
             v_target, v_payload, v_action_type
        from _ops.admin_assistant_action_previews where id = p_preview_id;
      v_operation := case when v_target is null
        then 'product_creation' else 'product_update' end;
      v_record_key := 'id';
      v_permission := 'catalog.product.write';
      v_verified := v_action_type = 'catalog.product.save'
        and v_result->>'action_type' = v_action_type
        and (v_target is null or v_result->>'id' = v_target::text)
        and not exists (select 1 from jsonb_each(v_payload) field
          where case
            when field.key in ('stock_quantity', 'allergens')
              and field.value = 'null'::jsonb then false
            when field.key in ('sku', 'slug')
              and nullif(btrim(coalesce(field.value #>> '{}', '')), '') is null
              then false
            when field.key in ('name_ar', 'name_en', 'sku', 'slug') then
              btrim(coalesce(v_result ->> (field.key), '')) is distinct from
              btrim(coalesce(field.value #>> '{}', ''))
            when field.key in ('description_ar', 'description_en') then
              nullif(btrim(coalesce(v_result ->> (field.key), '')), '') is distinct from
              nullif(btrim(coalesce(field.value #>> '{}', '')), '')
            when field.key in ('discount_starts_at', 'discount_ends_at') then
              nullif(v_result ->> (field.key), '')::timestamptz is distinct from
              nullif(field.value #>> '{}', '')::timestamptz
            else (v_result -> (field.key)) is distinct from field.value
          end)
        and (v_payload->'stock_quantity' is null
          or v_payload->'stock_quantity' = 'null'::jsonb
          or (v_branch is not null
            and identity.has_permission('inventory.adjust')));
    when 'coupon_draft' then
      select actor_user_id, null::uuid, consumed_at, result,
             target_id, payload, action_type
        into v_actor, v_branch, v_consumed, v_result,
             v_target, v_payload, v_action_type
        from _ops.admin_assistant_action_previews where id = p_preview_id;
      v_operation := 'coupon_draft';
      v_record_key := 'id';
      v_permission := 'settings.write';
      v_verified := v_action_type = 'marketing.coupon.save'
        and v_target is null
        and v_result->>'action_type' = v_action_type
        and v_result->>'ok' = 'true'
        and exists (select 1 from marketing.coupons c
          where c.id = nullif(v_result->>'id', '')::uuid
            and c.code = upper(btrim(v_payload->>'code'))
            and c.title_ar = btrim(v_payload->>'title_ar')
            and c.title_en = btrim(v_payload->>'title_en')
            and c.description_ar is not distinct from
              nullif(btrim(coalesce(v_payload->>'description_ar', '')), '')
            and c.description_en is not distinct from
              nullif(btrim(coalesce(v_payload->>'description_en', '')), '')
            and c.discount_type = lower(btrim(v_payload->>'discount_type'))
            and c.discount_value = (v_payload->>'discount_value')::numeric
            and c.max_discount is not distinct from
              nullif(v_payload->>'max_discount', '')::numeric
            and c.min_order_amount =
              coalesce(nullif(v_payload->>'min_order_amount', '')::numeric, 0)
            and c.applies_to = 'all'
            and c.usage_limit is not distinct from
              nullif(v_payload->>'usage_limit', '')::integer
            and c.per_user_limit =
              coalesce(nullif(v_payload->>'per_user_limit', '')::integer, 1)
            and c.starts_at is not distinct from
              nullif(v_payload->>'starts_at', '')::timestamptz
            and c.ends_at is not distinct from
              nullif(v_payload->>'ends_at', '')::timestamptz
            and c.is_active = false);
    when 'coupon_state' then
      select actor_user_id, null::uuid, consumed_at, result,
             target_id, payload, action_type
        into v_actor, v_branch, v_consumed, v_result,
             v_target, v_payload, v_action_type
        from _ops.admin_assistant_action_previews where id = p_preview_id;
      v_operation := 'coupon_state';
      v_permission := 'settings.write';
      v_verified := v_action_type = 'marketing.coupon.activate'
        and v_result->>'action_type' = v_action_type
        and v_result->>'ok' = 'true'
        and exists (select 1 from marketing.coupons c
          where c.id = v_target
            and c.is_active is not distinct from
              coalesce((v_payload->>'is_active')::boolean, false));
    else
      raise exception 'unsupported receipt source' using errcode = '22023';
  end case;

  if p_source_operation not in (
    'catalog_category_save', 'catalog_product_save', 'coupon_draft',
    'coupon_state', 'kitchen_ticket_status'
  ) then
    v_verified := v_result->>'ok' = 'true'
      and v_result->>'verified' = 'true';
  end if;

  if v_actor is distinct from v_uid or v_consumed is null
     or v_verified is distinct from true
     or not identity.has_permission(v_permission)
     or (p_source_operation = 'targeted_campaign_draft'
       and not identity.has_permission('marketing.audience.read'))
     or (p_source_operation = 'kitchen_ticket_status'
       and not identity.has_permission('kitchen.read'))
     or (v_branch is not null and not identity.can_manage_branch(v_branch)) then
    raise exception 'verified receipt not available' using errcode = '42501';
  end if;
  v_record_id := case when p_source_operation = 'coupon_state'
    then v_target else nullif(v_result->>v_record_key, '')::uuid end;
  if v_record_id is null then
    raise exception 'verified record missing' using errcode = '22023';
  end if;
  v_status := case v_operation
    when 'campaign_draft' then 'draft'
    when 'branch_availability' then
      case when v_result->>'is_available' = 'true' then 'available' else 'unavailable' end
    when 'category_state' then
      case when v_result->>'is_active' = 'true' then 'active' else 'inactive' end
    when 'banner_state' then
      case when v_result->>'is_published' = 'true' then 'published' else 'draft' end
    when 'coupon_state' then
      case when v_payload->>'is_active' = 'true' then 'active' else 'inactive' end
    when 'coupon_draft' then 'draft'
    when 'kitchen_ticket_status' then v_result->>'ticket_status'
    else 'verified'
  end;

  insert into public.admin_ai_tasks (
    staff_user_id, conversation_id, source_operation, source_preview_id,
    state, executed_at
  ) values (
    v_uid, p_conversation_id, p_source_operation, p_preview_id,
    'completed', v_consumed
  ) on conflict (staff_user_id, source_operation, source_preview_id)
    do nothing returning id into v_task_id;
  if v_task_id is null then
    select id, conversation_id into v_task_id, v_existing_conversation
      from public.admin_ai_tasks
     where staff_user_id = v_uid and source_operation = p_source_operation
       and source_preview_id = p_preview_id;
    if v_existing_conversation is distinct from p_conversation_id then
      raise exception 'task already bound to another conversation'
        using errcode = '42501';
    end if;
  end if;

  insert into public.admin_ai_execution_receipts (
    task_id, staff_user_id, conversation_id, source_operation, source_preview_id,
    operation, record_id, record_label, branch_id, status, executed_at
  ) values (
    v_task_id, v_uid, p_conversation_id, p_source_operation, p_preview_id,
    v_operation, v_record_id, v_record_label, v_branch, v_status, v_consumed
  ) on conflict (staff_user_id, source_operation, source_preview_id)
    do nothing
  returning id into v_id;
  if v_id is null then
    select id, conversation_id, task_id
      into v_id, v_existing_conversation, v_existing_task
      from public.admin_ai_execution_receipts
     where staff_user_id = v_uid
       and source_operation = p_source_operation
       and source_preview_id = p_preview_id;
    if v_existing_conversation is distinct from p_conversation_id
       or v_existing_task is distinct from v_task_id then
      raise exception 'receipt already bound to another conversation'
        using errcode = '42501';
    end if;
  end if;
  return jsonb_build_object('id', v_id, 'task_id', v_task_id,
    'operation', v_operation,
    'record', coalesce(v_record_label, v_record_id::text),
    'status', v_status, 'executed_at', v_consumed);
end;
$$;

-- Order approvals use a random 64-character token. Retain only its digest.
create or replace function public.admin_ai_order_execution_receipt_capture(
  p_conversation_id text, p_source_operation text, p_approval_token text
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_hash text;
  v_preview orders.admin_assistant_order_action_previews%rowtype;
  v_order orders.orders%rowtype;
  v_id uuid;
  v_task_id uuid;
  v_existing_task uuid;
  v_existing_conversation text;
  v_event_type text;
  v_permission text;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or p_source_operation not in ('order_status', 'order_cancel')
     or p_approval_token is null
     or p_approval_token !~ '^[0-9a-fA-F]{64}$' then
    raise exception 'invalid order receipt reference' using errcode = '22023';
  end if;
  if not exists (select 1 from public.admin_ai_conversations c
    where c.staff_user_id = v_uid and c.id = p_conversation_id) then
    raise exception 'conversation not found' using errcode = '42501';
  end if;
  v_hash := encode(extensions.digest(convert_to(p_approval_token, 'UTF8'), 'sha256'), 'hex');
  select * into v_preview from orders.admin_assistant_order_action_previews p
    where p.token_hash = v_hash;
  if p_source_operation = 'order_cancel' then
    v_event_type := 'assistant.order.cancel';
    v_permission := 'orders.cancel';
  else
    v_event_type := 'assistant.order.status';
    v_permission := 'orders.status.update';
  end if;
  if v_preview.actor_user_id is distinct from v_uid
     or v_preview.auth_session_id is distinct from coalesce(auth.jwt()->>'session_id', '')
     or v_preview.action is null
     or (p_source_operation = 'order_cancel' and v_preview.action <> 'cancel')
     or (p_source_operation = 'order_status' and v_preview.action <> 'status')
     or v_preview.consumed_at is null
     or v_preview.result->>'ok' is distinct from 'true'
     or not identity.has_permission(v_permission)
     or not identity.can_manage_branch(v_preview.branch_id) then
    raise exception 'verified order receipt not available' using errcode = '42501';
  end if;
  select * into v_order from orders.orders o where o.id = v_preview.order_id;
  if not found or coalesce(v_order.test_only, false)
     or v_order.branch_id is distinct from v_preview.branch_id
     or v_order.order_number is distinct from v_preview.result->>'order_number'
     or v_order.status is distinct from v_preview.result->>'new_status'
     or not exists (select 1 from orders.order_events e
       where e.order_id = v_preview.order_id and e.event_type = v_event_type
         and e.payload->>'approval' = v_hash
         and e.payload->>'actor_user_id' = v_uid::text) then
    raise exception 'saved order state could not be verified' using errcode = '40001';
  end if;
  insert into public.admin_ai_tasks (
    staff_user_id, conversation_id, source_operation, source_token_hash,
    state, executed_at
  ) values (
    v_uid, p_conversation_id, p_source_operation, v_hash,
    'completed', v_preview.consumed_at
  ) on conflict (staff_user_id, source_operation, source_token_hash)
    do nothing returning id into v_task_id;
  if v_task_id is null then
    select id, conversation_id into v_task_id, v_existing_conversation
      from public.admin_ai_tasks
     where staff_user_id = v_uid and source_operation = p_source_operation
       and source_token_hash = v_hash;
    if v_existing_conversation is distinct from p_conversation_id then
      raise exception 'task already bound to another conversation'
        using errcode = '42501';
    end if;
  end if;

  insert into public.admin_ai_execution_receipts (
    task_id, staff_user_id, conversation_id, source_operation, source_token_hash,
    operation, record_id, record_label, branch_id, status, executed_at
  ) values (
    v_task_id, v_uid, p_conversation_id, p_source_operation, v_hash,
    'order_status', v_order.id, v_order.order_number, v_order.branch_id,
    v_preview.result->>'new_status', v_preview.consumed_at
  ) on conflict (staff_user_id, source_operation, source_token_hash)
    do nothing
  returning id into v_id;
  if v_id is null then
    select id, conversation_id, task_id
      into v_id, v_existing_conversation, v_existing_task
      from public.admin_ai_execution_receipts
     where staff_user_id = v_uid and source_operation = p_source_operation
       and source_token_hash = v_hash;
    if v_existing_conversation is distinct from p_conversation_id
       or v_existing_task is distinct from v_task_id then
      raise exception 'receipt already bound to another conversation'
        using errcode = '42501';
    end if;
  end if;
  return jsonb_build_object('id', v_id, 'task_id', v_task_id,
    'operation', 'order_status',
    'record', v_order.order_number, 'status', v_preview.result->>'new_status',
    'executed_at', v_preview.consumed_at);
end;
$$;

create or replace function public.admin_ai_execution_receipts_list(
  p_conversation_id text
) returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_conversation_id is null or length(p_conversation_id) not between 1 and 80
     or not exists (select 1 from public.admin_ai_conversations c
       where c.staff_user_id = v_uid and c.id = p_conversation_id) then
    raise exception 'conversation not found' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object(
    'id', r.id, 'task_id', r.task_id, 'operation', r.operation,
    'record', coalesce(r.record_label, r.record_id::text),
    'status', r.status, 'executed_at', r.executed_at
  ) order by r.executed_at desc)
    from (select * from public.admin_ai_execution_receipts r
      where r.staff_user_id = v_uid and r.conversation_id = p_conversation_id
      and (r.branch_id is null or identity.can_manage_branch(r.branch_id))
      and (r.source_operation <> 'targeted_campaign_draft'
        or identity.has_permission('marketing.audience.read'))
      and (r.source_operation <> 'kitchen_ticket_status'
        or identity.has_permission('kitchen.read'))
      and identity.has_permission(case
        when r.source_operation = 'order_cancel' then 'orders.cancel'
        when r.source_operation = 'order_status' then 'orders.status.update'
        when r.operation = 'campaign_draft' then 'marketing.create'
        when r.operation = 'kitchen_ticket_status' then 'kitchen.manage'
        when r.operation in ('category_state', 'category_creation', 'category_update')
          then 'catalog.category.write'
        when r.operation in ('banner_state', 'delivery_zone_update', 'coupon_state')
          then 'settings.write'
        when r.operation = 'coupon_draft' then 'settings.write'
        else 'catalog.product.write' end)
      order by r.executed_at desc limit 30) r
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_ai_execution_receipt_capture(text, text, uuid)
  from public, anon;
revoke all on function public.admin_ai_execution_receipts_list(text)
  from public, anon;
grant execute on function public.admin_ai_execution_receipt_capture(text, text, uuid)
  to authenticated;
revoke all on function public.admin_ai_order_execution_receipt_capture(text, text, text)
  from public, anon;
grant execute on function public.admin_ai_order_execution_receipt_capture(text, text, text)
  to authenticated;
grant execute on function public.admin_ai_execution_receipts_list(text)
  to authenticated;
