/**
 * Runs the assistant conversation, memory and task SQL contracts in a
 * disposable PostgreSQL engine with only the Supabase base objects required.
 *
 * This checks migration syntax and the covered function behavior. It is not a
 * replay of the complete Supabase schema and must not be described as hosted
 * or production validation.
 *
 * Run from the repository root:
 *   deno run --allow-read --allow-env --allow-net tools/testing/assistant_pglite_contracts.ts
 */
import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const bootstrap = String.raw`
create schema auth; create schema ai; create schema core; create schema identity; create schema extensions; create schema orders; create schema payments; create schema catalog; create schema inventory;
create role anon; create role authenticated; create role service_role;
create function extensions.gen_random_uuid() returns uuid language sql volatile as $$ select pg_catalog.gen_random_uuid() $$;
create function extensions.digest(bytea, text) returns bytea language sql immutable as $$ select decode(md5(encode($1,'hex')) || md5('delegated-test:' || encode($1,'hex')), 'hex') $$;
create function extensions.similarity(text, text) returns real language sql immutable as $$ select 0.0::real $$;
create table auth.users(id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claims', true)::jsonb->>'sub','')::uuid $$;
create function auth.role() returns text language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims', true)::jsonb->>'role',''), current_setting('request.jwt.claim.role', true)) $$;
create table identity.profiles(id uuid primary key, full_name text, email text);
create function identity.is_staff() returns boolean language sql stable as $$ select true $$;
create table core.brands(id uuid primary key, name_ar text, name_en text);
create table core.branches(id uuid primary key, brand_id uuid, code text, name_ar text, name_en text, address text, is_active boolean, settings jsonb);
create table inventory.raw_materials(id uuid primary key, category text, unit_cost numeric not null default 0, reorder_level numeric not null default 0);
create table inventory.raw_material_stock(material_id uuid not null, branch_id uuid not null, quantity_on_hand numeric not null default 0);
create table inventory.raw_material_movements(branch_id uuid not null, created_at timestamptz not null default now());
create table catalog.products(id uuid primary key, sku text not null, slug text not null, name_ar text not null, name_en text not null, base_price numeric not null);
create table orders.orders(id uuid primary key, order_number text not null, branch_id uuid not null references core.branches(id), status text not null, fulfillment_type text not null, payment_status text, subtotal numeric not null, grand_total numeric not null, idempotency_key text not null, currency_code text not null, placed_at timestamptz not null, completed_at timestamptz, test_only boolean not null default false);
create table orders.order_items(id uuid primary key, order_id uuid not null references orders.orders(id), product_id uuid, product_name_ar text not null, product_name_en text not null, sku_snapshot text not null, unit_price numeric not null, quantity numeric not null, line_total numeric not null);
create table payments.payment_methods(id uuid primary key, code text, name_ar text, name_en text);
create table payments.payment_transactions(id uuid primary key, order_id uuid not null references orders.orders(id), method_id uuid, status text not null, refund_status text, amount numeric not null, currency_code text not null, created_at timestamptz not null default now());
create table ai.assistant_conversations(id uuid primary key default extensions.gen_random_uuid(), customer_id uuid not null references auth.users(id) on delete cascade, topic text, created_at timestamptz not null default now(), last_message_at timestamptz not null default now(), message_count integer not null default 0);
create table ai.assistant_messages(id uuid primary key default extensions.gen_random_uuid(), conversation_id uuid not null references ai.assistant_conversations(id) on delete cascade, customer_id uuid not null references auth.users(id) on delete cascade, role text not null, text text not null, sources jsonb, created_at timestamptz not null default now());
create table ai.assistant_memory_consent(customer_id uuid primary key references auth.users(id) on delete cascade, memory_enabled boolean not null default false, web_search_enabled boolean not null default false);
create table ai.customer_memory(id uuid primary key default extensions.gen_random_uuid(), customer_id uuid not null references auth.users(id) on delete cascade, kind text not null, memory_key text not null, value text, is_secret boolean not null default false, confidence real not null default 0.5, source text not null default 'user_said', status text not null default 'active', last_seen timestamptz not null default now());
create table public.admin_ai_conversations(id text not null, staff_user_id uuid not null references auth.users(id) on delete cascade, title text not null default '', messages jsonb not null default '[]'::jsonb, updated_at timestamptz not null default now(), primary key(staff_user_id,id));
alter table public.admin_ai_conversations enable row level security;
revoke all on public.admin_ai_conversations from anon, authenticated;
create table identity.staff_members(id uuid primary key, user_id uuid not null unique references auth.users(id), status text not null, full_name text not null, email text not null);
create table identity.roles(id uuid primary key, code text not null unique, name_ar text not null, name_en text not null, is_system boolean not null default false);
create table identity.permissions(id uuid primary key, code text not null unique, name_ar text not null, name_en text not null);
create table identity.staff_roles(id uuid primary key default extensions.gen_random_uuid(), staff_id uuid not null references identity.staff_members(id), role_id uuid not null references identity.roles(id), branch_id uuid);
create table identity.role_permissions(role_id uuid not null references identity.roles(id), permission_id uuid not null references identity.permissions(id), primary key(role_id,permission_id));
create or replace function identity.has_permission(p_code text) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from identity.staff_members sm join identity.staff_roles sr on sr.staff_id=sm.id join identity.roles r on r.id=sr.role_id where sm.user_id=auth.uid() and sm.status='active' and (r.code='owner' or exists(select 1 from identity.role_permissions rp join identity.permissions p on p.id=rp.permission_id where rp.role_id=r.id and p.code=p_code))) $$;
create or replace function identity.can_manage_branch(p_branch_id uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from identity.staff_members sm join identity.staff_roles sr on sr.staff_id=sm.id where sm.user_id=auth.uid() and sm.status='active' and (sr.branch_id is null or sr.branch_id=p_branch_id)) $$;
create table public.admin_ai_agent_task_runs(id uuid primary key, staff_user_id uuid not null references auth.users(id), conversation_id text not null, request_message_ordinal integer not null default 1, request_message_hash text not null default repeat('0',64), state text not null, lease_generation bigint not null, lease_owner_id uuid, lease_token_hash text, lease_expires_at timestamptz, lease_heartbeat_at timestamptz, lease_acquired_at timestamptz, lease_released_at timestamptz, lease_attempt_count integer not null default 0, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table public.admin_ai_agent_task_steps(task_run_id uuid not null references public.admin_ai_agent_task_runs(id), step_key text not null, tool_name text not null, risk text not null, depends_on text[] not null default '{}', state text not null, outcome_code text, action_task_id uuid, created_at timestamptz not null default now(), started_at timestamptz, finished_at timestamptz, updated_at timestamptz not null default now());
create table public.admin_ai_execution_receipts(id uuid primary key, task_id uuid not null);
create function public.assistant_may_touch(p_customer uuid) returns boolean language sql stable as $$ select p_customer is not null and (auth.role() = 'service_role' or auth.uid() = p_customer) $$;
grant usage on schema ai to authenticated; grant select on ai.assistant_messages, ai.assistant_conversations to authenticated;
create function public.assistant_log_message(p_role text, p_text text, p_conversation_id uuid default null, p_sources jsonb default null, p_topic text default null, p_customer uuid default null) returns table(conversation_id uuid, message_id uuid) language plpgsql security definer set search_path = '' as $$ declare v_id uuid := p_conversation_id; v_message uuid; v_customer uuid := coalesce(p_customer, auth.uid()); begin if v_id is null then insert into ai.assistant_conversations(customer_id,topic) values(v_customer,left(p_text,120)) returning id into v_id; end if; insert into ai.assistant_messages(conversation_id,customer_id,role,text,sources) values(v_id,v_customer,p_role,p_text,p_sources) returning id into v_message; update ai.assistant_conversations c set last_message_at=now(),message_count=c.message_count+1,topic=coalesce(p_topic,c.topic) where c.id=v_id; return query select v_id,v_message; end $$;
create function public.assistant_set_consent(p_memory_enabled boolean, p_web_search_enabled boolean) returns void language plpgsql security definer set search_path = '' as $$ begin insert into ai.assistant_memory_consent(customer_id,memory_enabled,web_search_enabled) values(auth.uid(),p_memory_enabled,p_web_search_enabled) on conflict(customer_id) do update set memory_enabled=excluded.memory_enabled, web_search_enabled=excluded.web_search_enabled; end $$;
`;
await db.exec(bootstrap);
for (
  const path of [
    "supabase/migrations/315_assistant_conversation_scoped_recent_messages.sql",
    "supabase/migrations/316_customer_ai_agent_task_checkpoints.sql",
    "supabase/migrations/317_customer_memory_expiry.sql",
    "supabase/migrations/318_admin_staff_conversation_recall.sql",
    "supabase/migrations/319_customer_memory_hybrid_recall.sql",
    "supabase/migrations/320_admin_conversation_token_recall.sql",
    "supabase/migrations/20261229144900_admin_ai_agent_task_result_checkpoint.sql",
    "supabase/migrations/20261229193029_admin_ai_agent_delegated_authorization.sql",
    "supabase/migrations/20261230150000_admin_ai_agent_worker_read_adapters.sql",
    "supabase/migrations/20261230170000_admin_ai_agent_task_delegate_current_scope.sql",
    "supabase/migrations/20261230190000_admin_ai_agent_task_timing.sql",
    "supabase/migrations/20261230200000_admin_ai_agent_inventory_metrics_worker_adapter.sql",
    "supabase/migrations/20261230205000_admin_ai_agent_result_terminal_state.sql",
    "supabase/tests/assistant_recent_conversation_messages_test.sql",
    "supabase/tests/customer_ai_agent_task_checkpoints_test.sql",
    "supabase/tests/customer_memory_expiry_test.sql",
    "supabase/tests/admin_ai_conversation_recall_test.sql",
    "supabase/tests/admin_ai_agent_task_result_checkpoint_test.sql",
    "supabase/tests/admin_ai_agent_task_timing_test.sql",
    "supabase/tests/admin_ai_agent_result_terminal_state_test.sql",
    "supabase/tests/admin_ai_agent_delegated_authorization_test.sql",
    "supabase/tests/admin_ai_agent_task_inventory_metrics_test.sql",
  ]
) {
  const sql = await Deno.readTextFile(path);
  await db.exec(sql);
  console.log(`PASS ${path}`);
}
const terminalStateRollback = await Deno.readTextFile(
  "supabase/rollback/20261230205000_admin_ai_agent_result_terminal_state.sql",
);
await db.exec(terminalStateRollback);
const restoredTaskRefresh = await db.query(
  "select pg_get_functiondef('public.admin_ai_agent_task_run_refresh(uuid)'::regprocedure) as definition",
);
const restoredTaskRefreshDefinition = String(
  restoredTaskRefresh.rows[0]?.definition ?? "",
);
if (
  !restoredTaskRefreshDefinition.includes("else 'completed'") ||
  restoredTaskRefreshDefinition.includes("else 'running'")
) {
  throw new Error(
    "task terminal-state rollback did not restore prior behavior",
  );
}
console.log(
  "PASS supabase/rollback/20261230205000_admin_ai_agent_result_terminal_state.sql",
);
const timingRollback = await Deno.readTextFile(
  "supabase/rollback/20261230190000_admin_ai_agent_task_timing.sql",
);
await db.exec(timingRollback);
const restored = await db.query(
  "select pg_get_functiondef('public.admin_ai_agent_task_runs_list(text)'::regprocedure) as definition",
);
const restoredDefinition = String(restored.rows[0]?.definition ?? "");
if (
  !restoredDefinition.includes("'result_text'") ||
  restoredDefinition.includes("'dispatch_delay_ms'")
) {
  throw new Error("task timing rollback did not restore the prior function");
}
console.log(
  "PASS supabase/rollback/20261230190000_admin_ai_agent_task_timing.sql",
);
const inventoryRollback = await Deno.readTextFile(
  "supabase/rollback/20261230200000_admin_ai_agent_inventory_metrics_worker_adapter.sql",
);
await db.exec(inventoryRollback);
const removedInventoryAdapter = await db.query(
  "select to_regprocedure('public.admin_ai_agent_task_delegate_inventory_metrics(uuid,text,uuid,uuid,text,bigint)') is null as removed",
);
if (removedInventoryAdapter.rows[0]?.removed !== true) {
  throw new Error(
    "inventory adapter rollback did not remove the dedicated function",
  );
}
console.log(
  "PASS supabase/rollback/20261230200000_admin_ai_agent_inventory_metrics_worker_adapter.sql",
);
await db.close();
