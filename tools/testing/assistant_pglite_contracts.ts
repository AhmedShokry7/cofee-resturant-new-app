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
create schema auth; create schema ai; create schema core; create schema identity; create schema extensions;
create role anon; create role authenticated; create role service_role;
create function extensions.gen_random_uuid() returns uuid language sql volatile as $$ select pg_catalog.gen_random_uuid() $$;
create function extensions.similarity(text, text) returns real language sql immutable as $$ select 0.0::real $$;
create table auth.users(id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claims', true)::jsonb->>'sub','')::uuid $$;
create function auth.role() returns text language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims', true)::jsonb->>'role',''), current_setting('request.jwt.claim.role', true)) $$;
create table identity.profiles(id uuid primary key, full_name text, email text);
create function identity.is_staff() returns boolean language sql stable as $$ select true $$;
create table core.branches(id uuid primary key, brand_id uuid, code text, name_ar text, name_en text, address text, is_active boolean, settings jsonb);
create table ai.assistant_conversations(id uuid primary key default extensions.gen_random_uuid(), customer_id uuid not null references auth.users(id) on delete cascade, topic text, created_at timestamptz not null default now(), last_message_at timestamptz not null default now(), message_count integer not null default 0);
create table ai.assistant_messages(id uuid primary key default extensions.gen_random_uuid(), conversation_id uuid not null references ai.assistant_conversations(id) on delete cascade, customer_id uuid not null references auth.users(id) on delete cascade, role text not null, text text not null, sources jsonb, created_at timestamptz not null default now());
create table ai.assistant_memory_consent(customer_id uuid primary key references auth.users(id) on delete cascade, memory_enabled boolean not null default false, web_search_enabled boolean not null default false);
create table ai.customer_memory(id uuid primary key default extensions.gen_random_uuid(), customer_id uuid not null references auth.users(id) on delete cascade, kind text not null, memory_key text not null, value text, is_secret boolean not null default false, confidence real not null default 0.5, source text not null default 'user_said', status text not null default 'active', last_seen timestamptz not null default now());
create table public.admin_ai_conversations(id text not null, staff_user_id uuid not null references auth.users(id) on delete cascade, title text not null default '', messages jsonb not null default '[]'::jsonb, updated_at timestamptz not null default now(), primary key(staff_user_id,id));
alter table public.admin_ai_conversations enable row level security;
revoke all on public.admin_ai_conversations from anon, authenticated;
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
    "supabase/tests/assistant_recent_conversation_messages_test.sql",
    "supabase/tests/customer_ai_agent_task_checkpoints_test.sql",
    "supabase/tests/customer_memory_expiry_test.sql",
    "supabase/tests/admin_ai_conversation_recall_test.sql",
  ]
) {
  const sql = await Deno.readTextFile(path);
  await db.exec(sql);
  console.log(`PASS ${path}`);
}
await db.close();
