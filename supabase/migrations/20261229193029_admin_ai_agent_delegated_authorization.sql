-- Scoped, revocable delegation for durable read-only Admin Agent work.
-- This stores no user JWT or refresh token. A worker still needs a purpose-built
-- server adapter for each business tool; this migration is the authorization
-- gate and must fail closed when no such adapter exists.
begin;

alter table public.admin_ai_agent_task_runs
  add column if not exists task_expires_at timestamptz;
update public.admin_ai_agent_task_runs
   set task_expires_at = created_at + interval '1 day'
 where task_expires_at is null;
alter table public.admin_ai_agent_task_runs
  alter column task_expires_at set default (now() + interval '1 day'),
  alter column task_expires_at set not null;

create table if not exists public.admin_ai_agent_task_delegations (
  task_run_id uuid primary key references public.admin_ai_agent_task_runs(id)
    on delete cascade,
  staff_user_id uuid not null references auth.users(id) on delete cascade,
  allowed_tools text[] not null,
  allowed_branch_ids uuid[] not null default '{}',
  lease_generation bigint not null check (lease_generation > 0),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (cardinality(allowed_tools) between 1 and 6),
  check (cardinality(allowed_branch_ids) <= 50)
);
alter table public.admin_ai_agent_task_delegations enable row level security;
revoke all on public.admin_ai_agent_task_delegations from public, anon, authenticated;
revoke all on public.admin_ai_agent_task_delegations from service_role;

-- Keep the service role's identity lookup narrow; do not expose it to clients.
create or replace function identity.admin_ai_staff_has_permission(
  p_user_id uuid, p_permission text
) returns boolean
language sql stable security definer set search_path = ''
as $function$
  select coalesce(p_user_id is not null and p_permission is not null and exists (
    select 1
      from identity.staff_members staff
      join identity.staff_roles staff_role on staff_role.staff_id = staff.id
      join identity.roles role_row on role_row.id = staff_role.role_id
     where staff.user_id = p_user_id and staff.status = 'active'
       and (role_row.code = 'owner' or exists (
         select 1 from identity.role_permissions role_permission
         join identity.permissions permission_row
           on permission_row.id = role_permission.permission_id
         where role_permission.role_id = role_row.id
           and permission_row.code = p_permission
       ))
  ), false);
$function$;

create or replace function identity.admin_ai_staff_can_manage_branch(
  p_user_id uuid, p_branch_id uuid
) returns boolean
language sql stable security definer set search_path = ''
as $function$
  select coalesce(p_user_id is not null and p_branch_id is not null and exists (
    select 1
      from identity.staff_members staff
      join identity.staff_roles staff_role on staff_role.staff_id = staff.id
     where staff.user_id = p_user_id and staff.status = 'active'
       and (staff_role.branch_id is null or staff_role.branch_id = p_branch_id)
  ), false);
$function$;

create or replace function public.admin_ai_agent_delegated_tool_permission(
  p_tool_name text
) returns text
language sql immutable security definer set search_path = ''
as $function$
  select case p_tool_name
    when 'get_order_metrics' then 'orders.read'
    when 'get_product_performance' then 'orders.read'
    when 'get_product_stock' then 'inventory.read'
    when 'get_payment_metrics' then 'payments.read'
    when 'get_dining_summary' then 'tables.read'
    when 'get_kitchen_board' then 'kitchen.read'
    when 'get_kitchen_metrics' then 'kitchen.read'
    when 'get_inventory_movement_metrics' then 'inventory.read'
    when 'get_inventory_metrics' then 'inventory.read'
    when 'get_hr_workforce_summary' then 'hr.employee.read'
    else null
  end;
$function$;

-- An authenticated staff member explicitly delegates only the saved run's
-- read-only tools and currently managed branches, for at most 15 minutes.
create or replace function public.admin_ai_agent_task_delegate_issue(
  p_task_run_id uuid,
  p_allowed_tools text[],
  p_allowed_branch_ids uuid[] default '{}',
  p_ttl_seconds integer default 600
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_tool text;
  v_permission text;
  v_branch uuid;
  v_expires_at timestamptz;
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_task_run_id is null or p_allowed_tools is null
     or p_ttl_seconds not between 30 and 900
     or cardinality(p_allowed_tools) not between 1 and 6
     or coalesce(cardinality(p_allowed_branch_ids), 0) > 50
     or exists (select 1 from unnest(p_allowed_tools) tool
       where tool is null or tool !~ '^[a-z][a-z0-9_]{1,79}$')
     or exists (select 1 from unnest(p_allowed_branch_ids) branch
       where branch is null) then
    raise exception 'invalid delegated task scope' using errcode = '22023';
  end if;
  if cardinality(p_allowed_tools) <> (
       select count(distinct tool) from unnest(p_allowed_tools) tool
     ) or cardinality(p_allowed_branch_ids) <> (
       select count(distinct branch) from unnest(p_allowed_branch_ids) branch
     ) then
    raise exception 'delegated scope contains duplicates' using errcode = '22023';
  end if;

  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id and run.staff_user_id = v_uid
   for update;
  if not found or v_run.state not in ('running', 'partially_completed', 'blocked')
     or v_run.task_expires_at <= now()
     or v_run.lease_expires_at <= now()
     or exists (select 1 from public.admin_ai_agent_task_steps step
       where step.task_run_id = v_run.id and step.risk <> 'read_only') then
    raise exception 'task cannot receive read delegation' using errcode = '42501';
  end if;
  if exists (select 1 from unnest(p_allowed_tools) requested(tool)
       where not exists (select 1 from public.admin_ai_agent_task_steps step
         where step.task_run_id = v_run.id and step.tool_name = requested.tool
           and step.risk = 'read_only')) then
    raise exception 'delegated tool is outside saved plan' using errcode = '42501';
  end if;
  foreach v_tool in array p_allowed_tools loop
    v_permission := public.admin_ai_agent_delegated_tool_permission(v_tool);
    if v_permission is null or not identity.has_permission(v_permission) then
      raise exception 'tool has no delegable current permission'
        using errcode = '42501';
    end if;
  end loop;
  foreach v_branch in array coalesce(p_allowed_branch_ids, '{}'::uuid[]) loop
    if not identity.can_manage_branch(v_branch) then
      raise exception 'delegated branch is outside current scope'
        using errcode = '42501';
    end if;
  end loop;

  v_expires_at := least(now() + make_interval(secs => p_ttl_seconds),
                        v_run.task_expires_at);
  insert into public.admin_ai_agent_task_delegations (
    task_run_id, staff_user_id, allowed_tools, allowed_branch_ids,
    lease_generation, expires_at, revoked_at, created_at
  ) values (
    v_run.id, v_uid, p_allowed_tools, coalesce(p_allowed_branch_ids, '{}'),
    v_run.lease_generation, v_expires_at, null, now()
  ) on conflict (task_run_id) do update
    set staff_user_id = excluded.staff_user_id,
        allowed_tools = excluded.allowed_tools,
        allowed_branch_ids = excluded.allowed_branch_ids,
        lease_generation = excluded.lease_generation,
        expires_at = excluded.expires_at,
        revoked_at = null,
        created_at = excluded.created_at;
  return jsonb_build_object(
    'task_run_id', v_run.id, 'expires_at', v_expires_at,
    'lease_generation', v_run.lease_generation,
    'allowed_tool_count', cardinality(p_allowed_tools),
    'allowed_branch_count', coalesce(cardinality(p_allowed_branch_ids), 0),
    'provenance', 'staff_scoped_agent_delegation'
  );
end;
$function$;

-- Called immediately before a purpose-built worker adapter executes a read.
-- It verifies the lease and recomputes current staff/permission/branch status.
-- It deliberately returns no business data and does not authorize generic RPCs.
create or replace function public.admin_ai_agent_task_delegate_authorize(
  p_task_run_id uuid,
  p_step_key text,
  p_tool_name text,
  p_branch_id uuid,
  p_lease_owner_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_step public.admin_ai_agent_task_steps%rowtype;
  v_grant public.admin_ai_agent_task_delegations%rowtype;
  v_permission text;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server task authority required' using errcode = '42501';
  end if;
  if p_task_run_id is null or p_step_key is null or p_tool_name is null
     or p_lease_owner_id is null or p_lease_token is null
     or p_lease_generation is null then
    raise exception 'invalid delegated execution reference' using errcode = '22023';
  end if;
  select run.* into v_run from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id for update;
  if not found or v_run.state in ('cancelled', 'completed', 'pending_confirmation')
     or v_run.task_expires_at <= now()
     or v_run.lease_owner_id is distinct from p_lease_owner_id
     or v_run.lease_generation is distinct from p_lease_generation
     or v_run.lease_expires_at <= now()
     or v_run.lease_token_hash is distinct from encode(extensions.digest(
       convert_to(p_lease_token, 'UTF8'), 'sha256'), 'hex') then
    raise exception 'task lease expired, cancelled, or superseded'
      using errcode = '40001';
  end if;
  select step.* into v_step from public.admin_ai_agent_task_steps step
   where step.task_run_id = v_run.id and step.step_key = p_step_key
   for update;
  if not found or v_step.tool_name is distinct from p_tool_name
     or v_step.risk <> 'read_only'
     or v_step.state not in ('planned', 'running', 'failed', 'blocked') then
    raise exception 'step is outside delegated read plan' using errcode = '42501';
  end if;
  select delegation.* into v_grant
    from public.admin_ai_agent_task_delegations delegation
   where delegation.task_run_id = v_run.id
   for share;
  if not found or v_grant.staff_user_id is distinct from v_run.staff_user_id
     or v_grant.revoked_at is not null
     or v_grant.expires_at <= now()
     or v_grant.lease_generation is distinct from p_lease_generation
     or not p_tool_name = any(v_grant.allowed_tools)
     or (p_branch_id is not null and not p_branch_id = any(v_grant.allowed_branch_ids)) then
    raise exception 'delegation is expired, revoked, or out of scope'
      using errcode = '42501';
  end if;
  if not exists (select 1 from identity.staff_members staff
      where staff.user_id = v_run.staff_user_id and staff.status = 'active') then
    raise exception 'delegated staff account is no longer active'
      using errcode = '42501';
  end if;
  v_permission := public.admin_ai_agent_delegated_tool_permission(p_tool_name);
  if v_permission is null
     or not identity.admin_ai_staff_has_permission(v_run.staff_user_id, v_permission)
     or (p_branch_id is not null and not identity.admin_ai_staff_can_manage_branch(
       v_run.staff_user_id, p_branch_id)) then
    raise exception 'current staff permission or branch scope denied'
      using errcode = '42501';
  end if;
  return jsonb_build_object(
    'authorized', true, 'task_run_id', v_run.id,
    'staff_user_id', v_run.staff_user_id, 'tool_name', v_step.tool_name,
    'branch_id', p_branch_id, 'lease_generation', v_run.lease_generation,
    'expires_at', least(v_grant.expires_at, v_run.task_expires_at,
                        v_run.lease_expires_at),
    'provenance', 'staff_scoped_agent_delegation'
  );
end;
$function$;

-- Claim a due, explicitly delegated read run without requiring a staff JWT.
-- The raw lease token is returned only to this worker invocation; only its
-- SHA-256 digest is persisted. No business RPC is exposed by this function.
create or replace function public.admin_ai_agent_task_worker_claim(
  p_worker_id uuid
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_delegation public.admin_ai_agent_task_delegations%rowtype;
  v_conversation public.admin_ai_conversations%rowtype;
  v_request jsonb;
  v_tool text;
  v_permission text;
  v_token text;
  v_generation bigint;
  v_expires_at timestamptz;
  v_steps jsonb;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server worker authority required' using errcode = '42501';
  end if;
  if p_worker_id is null then
    raise exception 'worker identity required' using errcode = '22023';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
    join public.admin_ai_agent_task_delegations delegation
      on delegation.task_run_id = run.id
   where run.state in ('running', 'partially_completed', 'blocked')
     and run.task_expires_at > now()
     and coalesce(run.lease_expires_at, '-infinity'::timestamptz) <= now()
     and run.lease_attempt_count < 5
     and delegation.revoked_at is null
     and delegation.expires_at > now()
     and delegation.lease_generation = run.lease_generation
     and exists (select 1 from public.admin_ai_agent_task_steps step
       where step.task_run_id = run.id
         and step.risk = 'read_only'
         and step.state in ('planned', 'running', 'failed', 'blocked'))
     and not exists (select 1 from public.admin_ai_agent_task_steps step
       where step.task_run_id = run.id and step.risk <> 'read_only')
   order by run.updated_at, run.created_at
   for update of run skip locked limit 1;
  if not found then return null; end if;
  select delegation.* into v_delegation
    from public.admin_ai_agent_task_delegations delegation
   where delegation.task_run_id = v_run.id
   for update;
  if not found or v_delegation.revoked_at is not null
     or v_delegation.expires_at <= now()
     or v_delegation.lease_generation is distinct from v_run.lease_generation
     or not exists (select 1 from identity.staff_members staff
       where staff.user_id = v_run.staff_user_id and staff.status = 'active') then
    raise exception 'delegation is no longer valid' using errcode = '42501';
  end if;
  foreach v_tool in array v_delegation.allowed_tools loop
    v_permission := public.admin_ai_agent_delegated_tool_permission(v_tool);
    if v_permission is null
       or not identity.admin_ai_staff_has_permission(v_run.staff_user_id, v_permission) then
      raise exception 'current staff permission was revoked'
        using errcode = '42501';
    end if;
  end loop;
  foreach v_tool in array v_delegation.allowed_tools loop
    if not exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = v_run.id and step.tool_name = v_tool
        and step.risk = 'read_only') then
      raise exception 'delegated tool is no longer in the saved plan'
        using errcode = '42501';
    end if;
  end loop;
  if exists (select 1 from unnest(v_delegation.allowed_branch_ids) branch_id
      where not identity.admin_ai_staff_can_manage_branch(
        v_run.staff_user_id, branch_id)) then
    raise exception 'current employee branch scope was revoked'
      using errcode = '42501';
  end if;
  select conversation.* into v_conversation
    from public.admin_ai_conversations conversation
   where conversation.staff_user_id = v_run.staff_user_id
     and conversation.id = v_run.conversation_id;
  if not found or jsonb_typeof(v_conversation.messages) is distinct from 'array'
     or jsonb_array_length(v_conversation.messages) < v_run.request_message_ordinal then
    raise exception 'saved request is unavailable' using errcode = '42501';
  end if;
  v_request := v_conversation.messages->(v_run.request_message_ordinal - 1);
  if v_request->>'role' is distinct from 'user'
     or encode(extensions.digest(convert_to(coalesce(v_request->>'text',''),'UTF8'),'sha256'),'hex')
       is distinct from v_run.request_message_hash then
    raise exception 'saved request provenance changed' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'stepKey', step.step_key,
      'tool', step.tool_name,
      'risk', step.risk,
      'dependsOn', to_jsonb(step.depends_on),
      'arguments', '{}'::jsonb
    ) order by step.created_at, step.step_key), '[]'::jsonb)
    into v_steps
    from public.admin_ai_agent_task_steps step
   where step.task_run_id = v_run.id
     and step.tool_name = any(v_delegation.allowed_tools)
     and step.risk = 'read_only'
     and step.state in ('planned', 'running', 'failed', 'blocked');
  v_token := extensions.gen_random_uuid()::text;
  v_generation := v_run.lease_generation + 1;
  v_expires_at := least(now() + interval '90 seconds',
                        v_delegation.expires_at, v_run.task_expires_at);
  update public.admin_ai_agent_task_runs run
     set lease_owner_id = p_worker_id,
         lease_token_hash = encode(extensions.digest(convert_to(v_token,'UTF8'),'sha256'),'hex'),
         lease_generation = v_generation,
         lease_expires_at = v_expires_at,
         lease_heartbeat_at = now(),
         lease_acquired_at = now(),
         lease_released_at = null,
         lease_attempt_count = run.lease_attempt_count + 1,
         updated_at = now()
   where run.id = v_run.id;
  update public.admin_ai_agent_task_delegations delegation
     set lease_generation = v_generation
   where delegation.task_run_id = v_run.id;
  return jsonb_build_object(
    'task_run_id', v_run.id,
    'staff_user_id', v_run.staff_user_id,
    'conversation_id', v_run.conversation_id,
    'request_message_ordinal', v_run.request_message_ordinal,
    'request_message_hash', v_run.request_message_hash,
    'steps', v_steps,
    'allowed_tools', to_jsonb(v_delegation.allowed_tools),
    'allowed_branch_ids', to_jsonb(v_delegation.allowed_branch_ids),
    'lease_owner_id', p_worker_id,
    'lease_token', v_token,
    'lease_generation', v_generation,
    'lease_expires_at', v_expires_at,
    'delegation_expires_at', v_delegation.expires_at,
    'provenance', 'staff_scoped_agent_delegation'
  );
end;
$function$;

-- First purpose-built business adapter. It repeats authorization in this
-- transaction and scopes aggregate output to the delegated branch set.
create or replace function public.admin_ai_agent_task_delegate_order_metrics(
  p_task_run_id uuid,
  p_step_key text,
  p_branch_id uuid,
  p_from timestamptz,
  p_until timestamptz,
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
  v_from timestamptz := coalesce(p_from, now() - interval '30 days');
  v_until timestamptz := coalesce(p_until, now());
begin
  v_authorization := public.admin_ai_agent_task_delegate_authorize(
    p_task_run_id, p_step_key, 'get_order_metrics', p_branch_id,
    p_worker_id, p_lease_token, p_lease_generation);
  v_staff_user_id := (v_authorization->>'staff_user_id')::uuid;
  if v_from >= v_until or v_until - v_from > interval '366 days' then
    raise exception 'invalid delegated report window' using errcode = '22023';
  end if;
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
  return (
    with scoped as materialized (
      select order_row.branch_id, order_row.status,
             order_row.fulfillment_type, order_row.payment_status,
             order_row.grand_total, order_row.currency_code,
             order_row.placed_at, order_row.completed_at,
             branch.name_ar as branch_name_ar,
             branch.name_en as branch_name_en
        from orders.orders order_row
        join core.branches branch on branch.id = order_row.branch_id
       where order_row.branch_id = any(v_delegation.allowed_branch_ids)
         and (p_branch_id is null or order_row.branch_id = p_branch_id)
         and order_row.test_only is not true
         and order_row.placed_at >= v_from
         and order_row.placed_at < v_until
    ), status_rows as (
      select status, count(*)::integer as orders
        from scoped group by status
    ), currency_rows as (
      select currency_code,
             count(*) filter (where status <> 'cancelled')::integer as orders,
             coalesce(sum(grand_total) filter (where status <> 'cancelled'), 0)::numeric as order_total
        from scoped group by currency_code
    ), branch_rows as (
      select branch_id, branch_name_ar, branch_name_en, currency_code,
             count(*)::integer as orders,
             count(*) filter (where status <> 'cancelled')::integer as non_cancelled_orders,
             coalesce(sum(grand_total) filter (where status <> 'cancelled'), 0)::numeric as order_total
        from scoped group by branch_id, branch_name_ar, branch_name_en, currency_code
    )
    select jsonb_build_object(
      'from', v_from, 'until', v_until,
      'orders', (select count(*)::integer from scoped),
      'cancelled_orders', (select count(*)::integer from scoped where status = 'cancelled'),
      'completed_orders', (select count(*)::integer from scoped where status = 'completed'),
      'average_completed_minutes', (
        select round(avg(extract(epoch from (completed_at - placed_at)) / 60.0)::numeric, 2)
          from scoped where status = 'completed' and completed_at >= placed_at
      ),
      'status_counts', coalesce((select jsonb_agg(
        jsonb_build_object('status', status, 'orders', orders) order by status
      ) from status_rows), '[]'::jsonb),
      'order_totals_by_currency', coalesce((select jsonb_agg(
        jsonb_build_object('currency_code', currency_code, 'orders', orders,
                           'order_total', order_total) order by currency_code
      ) from currency_rows), '[]'::jsonb),
      'branch_comparison', coalesce((select jsonb_agg(
        jsonb_build_object('branch_name_ar', branch_name_ar,
          'branch_name_en', branch_name_en, 'currency_code', currency_code,
          'orders', orders, 'non_cancelled_orders', non_cancelled_orders,
          'order_total', order_total)
        order by branch_name_ar, branch_name_en, currency_code
      ) from branch_rows), '[]'::jsonb),
      'authorization', 'staff_scoped_agent_delegation'
    )
  );
end;
$function$;

create or replace function public.admin_ai_agent_task_delegation_revoke_on_cancel()
returns trigger language plpgsql security definer set search_path = ''
as $function$
begin
  if old.state is distinct from 'cancelled' and new.state = 'cancelled' then
    update public.admin_ai_agent_task_delegations
       set revoked_at = coalesce(revoked_at, now())
     where task_run_id = new.id;
  end if;
  return new;
end;
$function$;
drop trigger if exists trg_admin_ai_agent_task_delegation_revoke_on_cancel
  on public.admin_ai_agent_task_runs;
create trigger trg_admin_ai_agent_task_delegation_revoke_on_cancel
after update of state on public.admin_ai_agent_task_runs
for each row execute function public.admin_ai_agent_task_delegation_revoke_on_cancel();

revoke all on function identity.admin_ai_staff_has_permission(uuid, text)
  from public, anon, authenticated;
revoke all on function identity.admin_ai_staff_can_manage_branch(uuid, uuid)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_delegated_tool_permission(text)
  from public, anon, authenticated, service_role;
revoke all on function public.admin_ai_agent_task_delegate_issue(uuid, text[], uuid[], integer)
  from public, anon, service_role;
revoke all on function public.admin_ai_agent_task_delegate_authorize(uuid, text, text, uuid, uuid, text, bigint)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_worker_claim(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_delegate_order_metrics(
  uuid, text, uuid, timestamptz, timestamptz, uuid, text, bigint
) from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_delegation_revoke_on_cancel()
  from public, anon, authenticated;
grant execute on function identity.admin_ai_staff_has_permission(uuid, text)
  to service_role;
grant execute on function identity.admin_ai_staff_can_manage_branch(uuid, uuid)
  to service_role;
grant execute on function public.admin_ai_agent_task_delegate_issue(uuid, text[], uuid[], integer)
  to authenticated;
grant execute on function public.admin_ai_agent_task_delegate_authorize(uuid, text, text, uuid, uuid, text, bigint)
  to service_role;
grant execute on function public.admin_ai_agent_task_worker_claim(uuid)
  to service_role;
grant execute on function public.admin_ai_agent_task_delegate_order_metrics(
  uuid, text, uuid, timestamptz, timestamptz, uuid, text, bigint
) to service_role;

commit;
