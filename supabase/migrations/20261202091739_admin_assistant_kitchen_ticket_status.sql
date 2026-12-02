-- Forward-only release for the owner-authorized AI assistant implementation.

-- Confirmation-gated forward kitchen ticket transitions. The existing kitchen
-- RPC remains the sole business action; this wrapper binds approval to state.
create table if not exists _ops.admin_assistant_kitchen_ticket_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid not null,
  ticket_id uuid not null references kitchen.tickets(id) on delete cascade,
  branch_id uuid not null references core.branches(id) on delete cascade,
  order_number text not null,
  target_status text not null check (target_status in ('preparing', 'ready', 'completed')),
  expected_ticket_status text not null,
  expected_ticket_updated_at timestamptz not null,
  expected_order_status text not null,
  expected_order_after text not null,
  expected_items jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);
create index if not exists ix_admin_assistant_kitchen_ticket_actor_expiry
  on _ops.admin_assistant_kitchen_ticket_previews(actor_user_id, expires_at);
alter table _ops.admin_assistant_kitchen_ticket_previews enable row level security;
revoke all on _ops.admin_assistant_kitchen_ticket_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_kitchen_ticket_status(
  p_order_number text, p_target_status text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_session uuid := nullif(auth.jwt()->>'session_id', '')::uuid;
  v_number text := btrim(coalesce(p_order_number, ''));
  v_target text := lower(btrim(coalesce(p_target_status, '')));
  v_ticket kitchen.tickets%rowtype;
  v_order orders.orders%rowtype;
  v_branch core.branches%rowtype;
  v_items jsonb;
  v_count integer;
  v_order_after text;
  v_preview_id uuid;
begin
  if not identity.is_staff()
     or not identity.has_permission('kitchen.read')
     or not identity.has_permission('kitchen.manage')
     or v_session is null then
    raise exception 'kitchen read, manage and session required' using errcode = '42501';
  end if;
  if length(v_number) not between 2 and 80 then
    raise exception 'exact order number required' using errcode = '22023';
  end if;
  select t.* into v_ticket from kitchen.tickets t
    join orders.orders o on o.id = t.order_id
   where o.order_number = v_number;
  if not found then raise exception 'kitchen ticket not found' using errcode = '22023'; end if;
  if not identity.can_manage_branch(v_ticket.branch_id) then
    raise exception 'branch is outside staff scope' using errcode = '42501';
  end if;
  select * into v_order from orders.orders where id = v_ticket.order_id;
  select * into v_branch from core.branches where id = v_ticket.branch_id;
  if not (
    (v_ticket.status = 'queued' and v_target = 'preparing'
      and v_order.status in ('pending', 'confirmed'))
    or (v_ticket.status = 'preparing' and v_target = 'ready'
      and v_order.status = 'preparing')
    or (v_ticket.status = 'ready' and v_target = 'completed'
      and v_order.status = 'ready')
  ) then
    raise exception 'kitchen ticket transition is not available' using errcode = '22023';
  end if;
  select count(*), coalesce(jsonb_agg(jsonb_build_object(
    'id', ti.id, 'status', ti.status, 'updated_at', ti.updated_at
  ) order by ti.id), '[]'::jsonb) into v_count, v_items
  from kitchen.ticket_items ti where ti.ticket_id = v_ticket.id;
  if v_count > 100 then
    raise exception 'ticket has too many items for assistant preview' using errcode = '22023';
  end if;
  v_order_after := case
    when v_target = 'completed' and v_order.fulfillment_type = 'delivery'
      then 'ready'
    else v_target
  end;
  insert into _ops.admin_assistant_kitchen_ticket_previews
    (actor_user_id, auth_session_id, ticket_id, branch_id, order_number,
     target_status, expected_ticket_status, expected_ticket_updated_at,
     expected_order_status, expected_order_after, expected_items)
  values
    (auth.uid(), v_session, v_ticket.id, v_ticket.branch_id, v_number,
     v_target, v_ticket.status, v_ticket.updated_at, v_order.status,
     v_order_after, v_items)
  returning id into v_preview_id;
  return jsonb_build_object(
    'preview_id', v_preview_id, 'expires_at', now() + interval '5 minutes',
    'order_number', v_number, 'branch_id', v_branch.id,
    'branch_name_ar', v_branch.name_ar, 'branch_name_en', v_branch.name_en,
    'before', jsonb_build_object('ticket_status', v_ticket.status,
      'order_status', v_order.status, 'item_count', v_count),
    'target_status', v_target, 'expected_order_status', v_order_after,
    'scope', 'this order and its kitchen ticket'
  );
end;
$$;

create or replace function public.admin_assistant_execute_kitchen_ticket_status(
  p_preview_id uuid
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_preview _ops.admin_assistant_kitchen_ticket_previews%rowtype;
  v_ticket kitchen.tickets%rowtype;
  v_order orders.orders%rowtype;
  v_items jsonb;
  v_count integer;
  v_ready integer;
  v_action jsonb;
  v_result jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('kitchen.read')
     or not identity.has_permission('kitchen.manage') then
    raise exception 'kitchen read and manage required' using errcode = '42501';
  end if;
  select * into v_preview from _ops.admin_assistant_kitchen_ticket_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid() for update;
  if not found then raise exception 'kitchen preview not found' using errcode = '42501'; end if;
  if v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'kitchen preview belongs to another session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then
    if v_preview.result is null then
      raise exception 'kitchen receipt is missing' using errcode = '40001';
    end if;
    return v_preview.result;
  end if;
  if v_preview.expires_at <= now() then
    raise exception 'kitchen preview expired' using errcode = '40001';
  end if;
  if not identity.can_manage_branch(v_preview.branch_id) then
    raise exception 'branch is outside staff scope' using errcode = '42501';
  end if;
  select * into v_ticket from kitchen.tickets
   where id = v_preview.ticket_id for update;
  if not found or v_ticket.branch_id is distinct from v_preview.branch_id
     or v_ticket.status is distinct from v_preview.expected_ticket_status
     or v_ticket.updated_at is distinct from v_preview.expected_ticket_updated_at then
    raise exception 'kitchen ticket changed since preview' using errcode = '40001';
  end if;
  perform 1 from kitchen.ticket_items ti
   where ti.ticket_id = v_ticket.id order by ti.id for update;
  select count(*), coalesce(jsonb_agg(jsonb_build_object(
    'id', ti.id, 'status', ti.status, 'updated_at', ti.updated_at
  ) order by ti.id), '[]'::jsonb) into v_count, v_items
  from kitchen.ticket_items ti where ti.ticket_id = v_ticket.id;
  if v_count > 100 or v_items is distinct from v_preview.expected_items then
    raise exception 'kitchen items changed since preview' using errcode = '40001';
  end if;
  select * into v_order from orders.orders
   where id = v_ticket.order_id for update;
  if not found or v_order.order_number is distinct from v_preview.order_number
     or v_order.status is distinct from v_preview.expected_order_status then
    raise exception 'order changed since kitchen preview' using errcode = '40001';
  end if;
  v_action := public.admin_kitchen_set_ticket_status(
    v_ticket.id, v_preview.target_status
  );
  if v_action->>'ok' <> 'true' or v_action->>'changed' <> 'true'
     or v_action->>'status' is distinct from v_preview.target_status then
    raise exception 'kitchen ticket action was refused' using errcode = '40001';
  end if;
  select * into v_ticket from kitchen.tickets where id = v_preview.ticket_id;
  select * into v_order from orders.orders where id = v_ticket.order_id;
  select count(*) filter (where ti.status = 'ready') into v_ready
    from kitchen.ticket_items ti where ti.ticket_id = v_ticket.id;
  if v_ticket.status is distinct from v_preview.target_status
     or v_order.status is distinct from v_preview.expected_order_after
     or (v_preview.target_status in ('ready', 'completed') and v_ready <> v_count) then
    raise exception 'kitchen ticket persistence verification failed' using errcode = '40001';
  end if;
  v_result := jsonb_build_object('ok', true, 'verified', true,
    'ticket_id', v_preview.ticket_id, 'order_number', v_preview.order_number,
    'branch_id', v_preview.branch_id,
    'ticket_status', v_ticket.status, 'order_status', v_order.status,
    'scope', 'this order and its kitchen ticket');
  update _ops.admin_assistant_kitchen_ticket_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$$;

create or replace function public.admin_assistant_cancel_kitchen_ticket_status(
  p_preview_id uuid
) returns boolean language plpgsql security definer set search_path = '' as $$
declare v_deleted integer;
begin
  if not identity.is_staff() or not identity.has_permission('kitchen.manage') then
    raise exception 'kitchen manage required' using errcode = '42501';
  end if;
  delete from _ops.admin_assistant_kitchen_ticket_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
     and p.auth_session_id is not distinct from nullif(auth.jwt()->>'session_id', '')::uuid
     and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$$;

revoke all on function public.admin_assistant_prepare_kitchen_ticket_status(text, text) from public, anon;
revoke all on function public.admin_assistant_execute_kitchen_ticket_status(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_kitchen_ticket_status(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_kitchen_ticket_status(text, text) to authenticated;
grant execute on function public.admin_assistant_execute_kitchen_ticket_status(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_kitchen_ticket_status(uuid) to authenticated;
