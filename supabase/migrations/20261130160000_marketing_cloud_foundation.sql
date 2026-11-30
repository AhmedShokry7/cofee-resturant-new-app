-- Additive Marketing Cloud foundation. Existing business and campaign rows
-- remain untouched. Provider secrets must stay in Vault / Edge Function secrets.

insert into identity.permissions (code, name_ar, name_en, description) values
  ('marketing.analytics.read', 'قراءة تحليلات التسويق', 'Read marketing analytics', 'View aggregate marketing events and campaign performance'),
  ('marketing.audience.read', 'قراءة جمهور التسويق', 'Read marketing audiences', 'View saved audience definitions'),
  ('marketing.audience.write', 'إدارة جمهور التسويق', 'Manage marketing audiences', 'Create and edit saved audience definitions'),
  ('marketing.integrations.read', 'قراءة تكاملات التسويق', 'Read marketing integrations', 'View provider connection metadata'),
  ('marketing.integrations.manage', 'إدارة تكاملات التسويق', 'Manage marketing integrations', 'Manage provider connection setup'),
  ('marketing.automation.read', 'قراءة أتمتة التسويق', 'Read marketing automations', 'View marketing workflows and runs'),
  ('marketing.automation.manage', 'إدارة أتمتة التسويق', 'Manage marketing automations', 'Create and manage marketing workflows'),
  ('marketing.abandoned_carts.read', 'قراءة السلال المتروكة', 'Read abandoned carts', 'View cart recovery records within managed branches')
on conflict (code) do update set name_ar = excluded.name_ar, name_en = excluded.name_en, description = excluded.description;

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r cross join identity.permissions p
where r.code = 'manager' and p.code in ('marketing.analytics.read','marketing.audience.read','marketing.audience.write','marketing.integrations.read','marketing.automation.read','marketing.abandoned_carts.read')
on conflict do nothing;
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p on p.code in ('marketing.analytics.read','marketing.audience.read','marketing.integrations.read','marketing.automation.read','marketing.abandoned_carts.read')
where r.code = 'branch_manager' on conflict do nothing;

alter table marketing.campaign_segments
  add column if not exists description text not null default '',
  add column if not exists segment_type text not null default 'dynamic' check (segment_type in ('dynamic','static')),
  add column if not exists archived_at timestamptz;
create index if not exists ix_campaign_segments_active_updated on marketing.campaign_segments (updated_at desc) where archived_at is null;

create table if not exists marketing.events (
  event_id uuid primary key,
  user_id uuid references identity.profiles(id) on delete set null,
  branch_id uuid references core.branches(id) on delete set null,
  event_type text not null check (event_type in ('app_opened','registration_completed','category_viewed','product_viewed','product_added_to_cart','product_removed_from_cart','cart_updated','checkout_started','cart_abandoned','purchase_completed','coupon_redeemed','subscription_activated','campaign_opened','campaign_clicked','notification_opened')),
  occurred_at timestamptz not null,
  received_at timestamptz not null default now(),
  campaign_id uuid references marketing.campaigns(id) on delete set null,
  channel text check (channel is null or channel in ('push','email','sms','whatsapp','in_app','social','ads')),
  purpose text check (purpose is null or purpose in ('promotions','offers','loyalty_marketing','transactional')),
  properties jsonb not null default '{}'::jsonb check (jsonb_typeof(properties) = 'object'),
  consent_checked_at timestamptz,
  source text not null check (source in ('customer_app','server','provider_webhook','admin')),
  created_at timestamptz not null default now()
);
create index if not exists ix_marketing_events_type_time on marketing.events (event_type, occurred_at desc);
create index if not exists ix_marketing_events_user_time on marketing.events (user_id, occurred_at desc) where user_id is not null;
create index if not exists ix_marketing_events_campaign_type on marketing.events (campaign_id, event_type, occurred_at desc) where campaign_id is not null;
create index if not exists ix_marketing_events_branch_time on marketing.events (branch_id, occurred_at desc) where branch_id is not null;
alter table marketing.events add column if not exists order_id uuid references orders.orders(id) on delete set null;
create unique index if not exists uq_marketing_purchase_event_order on marketing.events (order_id) where event_type = 'purchase_completed' and order_id is not null;

create or replace function marketing.capture_profile_registration()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  insert into marketing.events (
    event_id, user_id, branch_id, event_type, occurred_at, properties, source
  ) values (
    extensions.gen_random_uuid(), new.id, new.branch_id, 'registration_completed',
    coalesce(new.created_at, now()), '{}'::jsonb, 'server'
  ) on conflict do nothing;
  return new;
end;
$fn$;
revoke all on function marketing.capture_profile_registration() from public, anon, authenticated;
drop trigger if exists tr_marketing_profile_registration on identity.profiles;
create trigger tr_marketing_profile_registration
  after insert on identity.profiles
  for each row execute function marketing.capture_profile_registration();

create table if not exists marketing.provider_connections (
  id uuid primary key default extensions.gen_random_uuid(),
  provider_code text not null,
  status text not null default 'not_configured' check (status in ('not_configured','awaiting_credentials','awaiting_approval','connected_limited','connected_verified','temporarily_unavailable','revoked')),
  account_label text,
  account_external_id text,
  capabilities jsonb not null default '[]'::jsonb check (jsonb_typeof(capabilities) = 'array'),
  granted_permissions text[] not null default '{}',
  missing_permissions text[] not null default '{}',
  token_expires_at timestamptz,
  last_synced_at timestamptz,
  last_health_check_at timestamptz,
  last_error_code text,
  metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider_code, account_external_id)
);
create index if not exists ix_marketing_provider_connections_health on marketing.provider_connections (status, updated_at desc);
create trigger tr_marketing_provider_connections_updated_at before update on marketing.provider_connections for each row execute function core.set_updated_at();

create table if not exists marketing.workflows (
  id uuid primary key default extensions.gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 120),
  description text not null default '',
  template_code text,
  status text not null default 'draft' check (status in ('draft','pending_review','approved','active','paused','archived')),
  current_version integer not null default 1 check (current_version > 0),
  definition jsonb not null default '{"nodes":[],"edges":[]}'::jsonb check (jsonb_typeof(definition) = 'object'),
  created_by uuid references auth.users(id) on delete set null,
  approved_by uuid references auth.users(id) on delete set null,
  approved_at timestamptz,
  activated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists ix_marketing_workflows_status_updated on marketing.workflows (status, updated_at desc);
create trigger tr_marketing_workflows_updated_at before update on marketing.workflows for each row execute function core.set_updated_at();

create table if not exists marketing.workflow_runs (
  id uuid primary key default extensions.gen_random_uuid(),
  workflow_id uuid not null references marketing.workflows(id) on delete restrict,
  workflow_version integer not null check (workflow_version > 0),
  user_id uuid references identity.profiles(id) on delete set null,
  trigger_event_id uuid references marketing.events(event_id) on delete set null,
  status text not null default 'queued' check (status in ('queued','running','waiting','completed','failed','cancelled')),
  current_node_id text,
  next_run_at timestamptz,
  idempotency_key text not null unique,
  attempt_count integer not null default 0 check (attempt_count >= 0),
  last_error_code text,
  context jsonb not null default '{}'::jsonb check (jsonb_typeof(context) = 'object'),
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists ix_marketing_workflow_runs_queue on marketing.workflow_runs (status, next_run_at) where status in ('queued','waiting','running');
create index if not exists ix_marketing_workflow_runs_workflow_time on marketing.workflow_runs (workflow_id, created_at desc);

create table if not exists marketing.jobs (
  id uuid primary key default extensions.gen_random_uuid(),
  job_type text not null,
  payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object'),
  status text not null default 'pending' check (status in ('pending','processing','succeeded','failed','dead_letter','cancelled')),
  idempotency_key text not null unique,
  available_at timestamptz not null default now(),
  locked_by text,
  locked_until timestamptz,
  attempts integer not null default 0 check (attempts >= 0),
  max_attempts integer not null default 8 check (max_attempts between 1 and 20),
  last_error_code text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists ix_marketing_jobs_claim on marketing.jobs (available_at, created_at) where status in ('pending','processing');

create table if not exists marketing.cart_recovery_attempts (
  id uuid primary key default extensions.gen_random_uuid(),
  cart_id uuid not null references orders.carts(id) on delete restrict,
  user_id uuid not null references identity.profiles(id) on delete cascade,
  channel text not null check (channel in ('push','email','whatsapp','sms')),
  purpose text not null default 'offers' check (purpose in ('promotions','offers','loyalty_marketing')),
  status text not null default 'queued' check (status in ('queued','sent','skipped','failed','recovered','cancelled')),
  idempotency_key text not null unique,
  notification_id uuid references engagement.notifications(id) on delete set null,
  order_id uuid references orders.orders(id) on delete set null,
  error_code text,
  attempted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists ix_cart_recovery_cart_time on marketing.cart_recovery_attempts (cart_id, created_at desc);
create index if not exists ix_cart_recovery_user_time on marketing.cart_recovery_attempts (user_id, created_at desc);

create table if not exists marketing.audit_logs (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  target_type text not null,
  target_id uuid,
  details jsonb not null default '{}'::jsonb check (jsonb_typeof(details) = 'object'),
  created_at timestamptz not null default now()
);
create index if not exists ix_marketing_audit_time on marketing.audit_logs (created_at desc);
create index if not exists ix_marketing_audit_target on marketing.audit_logs (target_type,target_id,created_at desc);

alter table marketing.events enable row level security;
alter table marketing.provider_connections enable row level security;
alter table marketing.workflows enable row level security;
alter table marketing.workflow_runs enable row level security;
alter table marketing.jobs enable row level security;
alter table marketing.cart_recovery_attempts enable row level security;
alter table marketing.audit_logs enable row level security;
revoke all on marketing.events, marketing.provider_connections, marketing.workflows, marketing.workflow_runs, marketing.jobs, marketing.cart_recovery_attempts, marketing.audit_logs from public, anon, authenticated;
grant select, insert, update, delete on marketing.events, marketing.provider_connections, marketing.workflows, marketing.workflow_runs, marketing.jobs, marketing.cart_recovery_attempts, marketing.audit_logs to service_role;
grant select on marketing.audit_logs to authenticated;
grant select on marketing.provider_connections, marketing.workflows, marketing.workflow_runs, marketing.jobs, marketing.cart_recovery_attempts to authenticated;
create policy marketing_events_read on marketing.events for select to authenticated using (identity.has_permission('marketing.analytics.read') and (branch_id is null or identity.can_manage_branch(branch_id)));
create policy marketing_connections_read on marketing.provider_connections for select to authenticated using (identity.has_permission('marketing.integrations.read'));
create policy marketing_workflows_read on marketing.workflows for select to authenticated using (identity.has_permission('marketing.automation.read'));
create policy marketing_workflow_runs_read on marketing.workflow_runs for select to authenticated using (identity.has_permission('marketing.automation.read'));
create policy marketing_jobs_read on marketing.jobs for select to authenticated using (identity.has_permission('marketing.automation.read'));
create policy marketing_cart_recovery_read on marketing.cart_recovery_attempts for select to authenticated using (identity.has_permission('marketing.abandoned_carts.read') and exists (select 1 from orders.carts c where c.id = cart_id and identity.can_manage_branch(c.branch_id)));
create policy marketing_audit_logs_read on marketing.audit_logs for select to authenticated using (identity.has_permission('marketing.read'));

create or replace function marketing.record_customer_event(
  p_event_id uuid, p_event_type text, p_branch_id uuid default null,
  p_campaign_id uuid default null, p_channel text default null,
  p_properties jsonb default '{}'::jsonb, p_occurred_at timestamptz default now()
)
returns boolean language plpgsql security definer set search_path = '' as $fn$
begin
  if auth.uid() is null or p_event_id is null then raise exception 'authenticated user and event id are required' using errcode = '42501'; end if;
  if p_event_type not in ('app_opened','category_viewed','product_viewed','product_added_to_cart','product_removed_from_cart','cart_updated','checkout_started','campaign_opened','campaign_clicked','notification_opened') then
    raise exception 'event type is not accepted from a customer client' using errcode = '22023';
  end if;
  if p_properties is null or jsonb_typeof(p_properties) <> 'object' or octet_length(p_properties::text) > 4096 then raise exception 'event properties are invalid or too large' using errcode = '22023'; end if;
  insert into marketing.events (event_id,user_id,branch_id,event_type,occurred_at,campaign_id,channel,purpose,properties,source)
  values (p_event_id,auth.uid(),p_branch_id,p_event_type,least(coalesce(p_occurred_at,now()),now()+interval '5 minutes'),p_campaign_id,p_channel,case when p_event_type like 'campaign_%' then 'promotions' end,p_properties,'customer_app')
  on conflict (event_id) do nothing;
  return found;
end;
$fn$;
revoke all on function marketing.record_customer_event(uuid,text,uuid,uuid,text,jsonb,timestamptz) from public, anon;
grant execute on function marketing.record_customer_event(uuid,text,uuid,uuid,text,jsonb,timestamptz) to authenticated;

create or replace function marketing.save_audience_segment(p_id uuid, p_name text, p_description text, p_definition jsonb)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare
  v_id uuid := coalesce(p_id, extensions.gen_random_uuid());
  v_condition jsonb;
begin
  if not identity.has_permission('marketing.audience.write') then raise exception 'missing permission: marketing.audience.write' using errcode = '42501'; end if;
  if p_name is null or length(btrim(p_name)) not between 1 and 120 or p_description is null or length(p_description) > 1000
     or jsonb_typeof(p_definition) <> 'object' or coalesce(p_definition->>'version','') <> '1'
     or coalesce(p_definition->>'logic','') not in ('and','or') or jsonb_typeof(p_definition->'conditions') <> 'array'
     or jsonb_array_length(p_definition->'conditions') not between 1 and 32 then raise exception 'invalid audience definition' using errcode = '22023'; end if;
  for v_condition in select value from jsonb_array_elements(p_definition->'conditions') loop
    if coalesce(v_condition->>'field','') not in ('registered_at','last_order_at','order_count','total_spent','average_order_value','branch_id','product_id','category_id','loyalty_points','subscription_status','coupon_used','abandoned_cart','marketing_consent','inactive_days')
       or coalesce(v_condition->>'operator','') not in ('eq','neq','gt','gte','lt','lte','in','contains','within_days','not_within_days')
       or v_condition->'value' is null or v_condition->'value' = 'null'::jsonb then raise exception 'unsupported audience condition' using errcode = '22023'; end if;
  end loop;
  insert into marketing.campaign_segments (id,name,description,definition,segment_type,created_by,updated_at)
  values (v_id,btrim(p_name),p_description,p_definition,'dynamic',auth.uid(),now())
  on conflict (id) do update set name=excluded.name,description=excluded.description,definition=excluded.definition,segment_type='dynamic',archived_at=null,updated_at=now();
  return v_id;
end;
$fn$;
revoke all on function marketing.save_audience_segment(uuid,text,text,jsonb) from public, anon;
grant execute on function marketing.save_audience_segment(uuid,text,text,jsonb) to authenticated;

-- Live count preview for the condition types currently exposed by the UI.
-- Values are validated and quoted before composing SQL; field and operator
-- fragments come only from fixed allowlists. Unsupported fields fail clearly.
create or replace function marketing.preview_audience_segment(p_definition jsonb)
returns bigint language plpgsql stable security definer set search_path = '' as $fn$
declare
  v_condition jsonb;
  v_field text;
  v_operator text;
  v_value text;
  v_fragment text;
  v_predicates text[] := array[]::text[];
  v_logic text;
  v_count bigint;
begin
  if not (identity.has_permission('marketing.audience.read') or identity.has_permission('marketing.audience.write')) then
    raise exception 'missing permission: marketing.audience.read' using errcode = '42501';
  end if;
  if jsonb_typeof(p_definition) <> 'object'
     or coalesce(p_definition->>'version','') <> '1'
     or coalesce(p_definition->>'logic','') not in ('and','or')
     or jsonb_typeof(p_definition->'conditions') <> 'array'
     or jsonb_array_length(p_definition->'conditions') not between 1 and 32 then
    raise exception 'invalid audience definition' using errcode = '22023';
  end if;
  v_logic := case p_definition->>'logic' when 'or' then ' OR ' else ' AND ' end;
  for v_condition in select value from jsonb_array_elements(p_definition->'conditions') loop
    v_field := v_condition->>'field';
    v_operator := v_condition->>'operator';
    if v_condition->'value' is null or v_condition->'value' = 'null'::jsonb then
      raise exception 'audience condition value is required' using errcode = '22023';
    end if;
    if v_field in ('inactive_days','order_count','total_spent','average_order_value','loyalty_points') then
      v_value := v_condition->>'value';
      if v_value !~ '^-?[0-9]+([.][0-9]+)?$' then raise exception 'numeric audience value required' using errcode = '22023'; end if;
      if v_field = 'inactive_days' then
        v_fragment := '(case when p.last_seen_at is null then 999999 else floor(extract(epoch from (now()-p.last_seen_at))/86400) end)';
      elsif v_field = 'order_count' then
        v_fragment := 'coalesce(o.order_count,0)';
      elsif v_field = 'total_spent' then
        v_fragment := 'coalesce(o.total_spent,0)';
      elsif v_field = 'average_order_value' then
        v_fragment := 'coalesce(o.average_order_value,0)';
      else
        v_fragment := 'coalesce(la.points_balance,0)';
      end if;
      if v_operator not in ('eq','gte','lte') then raise exception 'unsupported operator for numeric audience field' using errcode = '22023'; end if;
      v_fragment := v_fragment || case v_operator when 'eq' then ' = ' when 'gte' then ' >= ' else ' <= ' end || v_value;
    elsif v_field in ('registered_at','last_order_at') then
      v_value := v_condition->>'value';
      if v_operator not in ('within_days','not_within_days') or v_value !~ '^[0-9]+$' or v_value::integer > 3650 then
        raise exception 'date audience fields require a day window from 0 to 3650' using errcode = '22023';
      end if;
      v_fragment := case v_field when 'registered_at' then 'p.created_at' else 'o.last_order_at' end;
      v_fragment := '(' || v_fragment || case v_operator when 'within_days' then ' >= now() - make_interval(days => ' else ' < now() - make_interval(days => ' end || v_value || '))';
    elsif v_field in ('branch_id','product_id','category_id') then
      v_value := v_condition->>'value';
      if v_value !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or v_operator not in ('eq','neq') then
        raise exception 'branch and product conditions require a UUID equality' using errcode = '22023';
      end if;
      if v_field = 'branch_id' then
        v_fragment := 'p.branch_id = ' || quote_literal(v_value) || '::uuid';
      elsif v_field = 'product_id' then
        v_fragment := 'exists (select 1 from orders.orders po join orders.order_items pi on pi.order_id=po.id where po.user_id=p.id and po.status=''completed'' and identity.can_manage_branch(po.branch_id) and pi.product_id=' || quote_literal(v_value) || '::uuid)';
      else
        v_fragment := 'exists (select 1 from orders.orders po join orders.order_items pi on pi.order_id=po.id join catalog.products pp on pp.id=pi.product_id where po.user_id=p.id and po.status=''completed'' and identity.can_manage_branch(po.branch_id) and pp.category_id=' || quote_literal(v_value) || '::uuid)';
      end if;
      if v_operator = 'neq' then v_fragment := 'not (' || v_fragment || ')'; end if;
    elsif v_field in ('coupon_used','abandoned_cart') then
      if v_operator <> 'eq' or jsonb_typeof(v_condition->'value') <> 'boolean' then raise exception 'cart/coupon conditions require a boolean equality' using errcode = '22023'; end if;
      if v_field = 'coupon_used' then
        v_fragment := 'exists (select 1 from orders.orders co where co.user_id=p.id and co.status=''completed'' and identity.can_manage_branch(co.branch_id) and co.discount_total > 0)';
      else
        v_fragment := 'exists (select 1 from orders.carts ac where ac.user_id=p.id and identity.can_manage_branch(ac.branch_id) and ac.status in (''active'',''abandoned'') and (ac.status=''abandoned'' or ac.updated_at <= now()-interval ''24 hours''))';
      end if;
      v_fragment := '(' || v_fragment || ') = ' || (v_condition->>'value');
    elsif v_field = 'subscription_status' then
      v_value := v_condition->>'value';
      if v_value not in ('active','expired','cancelled','pending_payment') or v_operator not in ('eq','neq') then raise exception 'invalid subscription condition' using errcode = '22023'; end if;
      v_fragment := 'exists (select 1 from subscriptions.subscriptions ss where ss.user_id=p.id and ss.status=' || quote_literal(v_value) || ')';
      if v_operator = 'neq' then v_fragment := 'not (' || v_fragment || ')'; end if;
    elsif v_field = 'marketing_consent' then
      if v_operator <> 'eq' or jsonb_typeof(v_condition->'value') <> 'boolean' then raise exception 'consent requires a boolean equality' using errcode = '22023'; end if;
      v_fragment := 'exists (select 1 from marketing.consent_states cs where cs.user_id=p.id and cs.purpose in (''promotions'',''offers'',''loyalty_marketing'') and cs.status=''granted'') = ' || (v_condition->>'value');
    else
      raise exception 'live preview is not yet available for audience field: %', coalesce(v_field,'(missing)') using errcode = '0A000';
    end if;
    v_predicates := array_append(v_predicates, '(' || v_fragment || ')');
  end loop;
  execute 'select count(*) from identity.profiles p left join lateral (' ||
          'select count(*)::bigint order_count, coalesce(sum(grand_total),0)::numeric total_spent, ' ||
          'case when count(*)=0 then 0 else coalesce(sum(grand_total),0)/count(*) end average_order_value, ' ||
          'max(coalesce(completed_at,placed_at)) last_order_at ' ||
          'from orders.orders od where od.user_id=p.id and od.status=''completed'' ' ||
          'and identity.can_manage_branch(od.branch_id)' ||
          ') o on true left join loyalty.loyalty_accounts la on la.user_id=p.id ' ||
          'where identity.can_manage_branch(p.branch_id) and (' || array_to_string(v_predicates,v_logic) || ')'
    into v_count;
  return v_count;
end;
$fn$;
revoke all on function marketing.preview_audience_segment(jsonb) from public, anon;
grant execute on function marketing.preview_audience_segment(jsonb) to authenticated;

create or replace function marketing.list_audience_segments()
returns setof jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
  if not identity.has_permission('marketing.audience.read') then raise exception 'missing permission: marketing.audience.read' using errcode = '42501'; end if;
  return query select jsonb_build_object('id',s.id,'name',s.name,'description',s.description,'definition',s.definition,'segment_type',s.segment_type,'updated_at',s.updated_at)
    from marketing.campaign_segments s where s.archived_at is null order by s.updated_at desc limit 200;
end;
$fn$;
revoke all on function marketing.list_audience_segments() from public, anon;
grant execute on function marketing.list_audience_segments() to authenticated;

create or replace function marketing.list_abandoned_carts()
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
  if not (identity.has_permission('marketing.abandoned_carts.read') or identity.has_permission('orders.read')) then
    raise exception 'missing permission: marketing.abandoned_carts.read' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', c.id, 'user_id', c.user_id, 'customer_name', p.full_name,
      'branch_id', c.branch_id, 'branch_name_ar', b.name_ar, 'branch_name_en', b.name_en,
      'status', case when c.status = 'abandoned' or c.updated_at <= now() - interval '24 hours' then 'abandoned' else 'active' end,
      'created_at', c.created_at, 'updated_at', c.updated_at, 'total', e.total,
      'items', coalesce((select jsonb_agg(jsonb_build_object(
        'id', ci.id, 'product_id', ci.product_id, 'product_name_ar', pr.name_ar,
        'product_name_en', pr.name_en, 'image_url', pr.image_url, 'quantity', ci.quantity,
        'unit_price', ci.unit_price, 'line_total', ci.line_total, 'note', ci.note
      ) order by ci.created_at, ci.id) from orders.cart_items ci
        join catalog.products pr on pr.id = ci.product_id where ci.cart_id = c.id), '[]'::jsonb)
    ) order by c.updated_at desc)
    from orders.carts c
    join identity.profiles p on p.id = c.user_id
    left join core.branches b on b.id = c.branch_id
    join lateral (select round(sum(ci.line_total), 2) as total
      from orders.cart_items ci join catalog.products pr on pr.id = ci.product_id
      where ci.cart_id = c.id and ci.quantity > 0 and ci.line_total > 0) e on e.total > 0
    where c.status in ('active','abandoned')
      and (c.status = 'abandoned' or c.updated_at <= now() - interval '24 hours')
      and identity.can_manage_branch(c.branch_id)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function marketing.list_abandoned_carts() from public, anon;
grant execute on function marketing.list_abandoned_carts() to authenticated;

create or replace function marketing.record_verified_purchase(p_event_id uuid, p_order_id uuid, p_campaign_id uuid default null)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare v_order orders.orders%rowtype;
begin
  if auth.role() <> 'service_role' then raise exception 'server role required' using errcode = '42501'; end if;
  if p_event_id is null or p_order_id is null then raise exception 'event and order ids required' using errcode = '22023'; end if;
  select * into v_order from orders.orders where id = p_order_id and status = 'completed' for share;
  if not found then raise exception 'purchase is not verified as completed' using errcode = '22023'; end if;
  insert into marketing.events (event_id,user_id,branch_id,event_type,occurred_at,campaign_id,order_id,properties,source)
  values (p_event_id,v_order.user_id,v_order.branch_id,'purchase_completed',coalesce(v_order.completed_at,v_order.placed_at),p_campaign_id,p_order_id,
    jsonb_build_object('order_total',v_order.grand_total,'currency',v_order.currency_code),'server')
  on conflict (event_id) do nothing;
  return found;
end;
$fn$;
revoke all on function marketing.record_verified_purchase(uuid,uuid,uuid) from public, anon, authenticated;
grant execute on function marketing.record_verified_purchase(uuid,uuid,uuid) to service_role;

create or replace function marketing.capture_coupon_redemption()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare v_order orders.orders%rowtype;
begin
  select * into v_order from orders.orders where id = new.order_id;
  if not found then return new; end if;
  insert into marketing.events (
    event_id, user_id, branch_id, event_type, occurred_at, order_id,
    properties, source
  ) values (
    extensions.gen_random_uuid(), new.user_id, v_order.branch_id,
    'coupon_redeemed', coalesce(v_order.placed_at, now()), new.order_id,
    jsonb_build_object('coupon_id', new.coupon_id, 'discount_amount', new.amount),
    'server'
  ) on conflict do nothing;
  return new;
end;
$fn$;
revoke all on function marketing.capture_coupon_redemption() from public, anon, authenticated;
drop trigger if exists tr_marketing_coupon_redemption on marketing.coupon_redemptions;
create trigger tr_marketing_coupon_redemption
  after insert on marketing.coupon_redemptions
  for each row execute function marketing.capture_coupon_redemption();

-- Revenue analytics must be fed by the order lifecycle itself. A client event
-- is never accepted as proof of purchase, and relying on a separately invoked
-- service RPC would silently miss orders when no worker is configured.
create or replace function marketing.capture_completed_order_purchase()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  if new.status = 'completed'
     and (tg_op = 'INSERT' or old.status is distinct from 'completed') then
    insert into marketing.events (
      event_id, user_id, branch_id, event_type, occurred_at, order_id,
      properties, source
    ) values (
      extensions.gen_random_uuid(), new.user_id, new.branch_id,
      'purchase_completed', coalesce(new.completed_at, new.placed_at, now()),
      new.id,
      jsonb_build_object('order_total', new.grand_total, 'currency', new.currency_code),
      'server'
    ) on conflict (order_id) where event_type = 'purchase_completed' and order_id is not null
      do nothing;
  end if;
  return new;
end;
$fn$;
revoke all on function marketing.capture_completed_order_purchase() from public, anon, authenticated;
drop trigger if exists tr_marketing_capture_completed_order on orders.orders;
create trigger tr_marketing_capture_completed_order
  after insert or update of status on orders.orders
  for each row execute function marketing.capture_completed_order_purchase();

create or replace function marketing.analytics_summary(p_from timestamptz default null,p_to timestamptz default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_result jsonb;
begin
  if not identity.has_permission('marketing.analytics.read') then raise exception 'missing permission: marketing.analytics.read' using errcode = '42501'; end if;
  if p_from is not null and p_to is not null and p_to <= p_from then raise exception 'invalid analytics date range' using errcode = '22023'; end if;
  select jsonb_build_object(
    'from',p_from,'to',p_to,
    'events',coalesce((select jsonb_object_agg(event_type,n) from (
      select event_type,count(*)::bigint as n from marketing.events
      where (p_from is null or occurred_at >= p_from) and (p_to is null or occurred_at < p_to)
        and (branch_id is null or identity.can_manage_branch(branch_id)) group by event_type
    ) counts),'{}'::jsonb),
    'verified_campaign_orders',count(*) filter (where e.event_type='purchase_completed' and e.campaign_id is not null),
    'verified_campaign_revenue',coalesce(sum(o.grand_total) filter (where e.event_type='purchase_completed' and e.campaign_id is not null),0),
    'currency','SAR', 'data_source','completed_orders_and_first_party_events'
  ) into v_result
  from marketing.events e left join orders.orders o on o.id=e.order_id
  where (p_from is null or e.occurred_at >= p_from) and (p_to is null or e.occurred_at < p_to)
    and (e.branch_id is null or identity.can_manage_branch(e.branch_id));
  return coalesce(v_result,'{}'::jsonb);
end;
$fn$;
revoke all on function marketing.analytics_summary(timestamptz,timestamptz) from public, anon;
grant execute on function marketing.analytics_summary(timestamptz,timestamptz) to authenticated;

create or replace function marketing.configure_provider_setup(p_provider_code text,p_business_label text,p_setup_notes text default '')
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_id uuid;
begin
  if not identity.has_permission('marketing.integrations.manage') then raise exception 'missing permission: marketing.integrations.manage' using errcode = '42501'; end if;
  if p_provider_code not in ('facebook_pages','instagram','meta_ads','tiktok','tiktok_ads','snapchat','snapchat_ads','google_ads','google_business_profile','youtube','x','linkedin','whatsapp_business','email','sms','firebase_push','in_app','firebase_analytics','google_analytics_4','meta_conversions','tiktok_events','snapchat_conversions','google_ads_conversions')
    or p_business_label is null or length(btrim(p_business_label)) not between 1 and 120
    or length(coalesce(p_setup_notes,'')) > 2000 then raise exception 'invalid provider setup details' using errcode = '22023'; end if;
  select id into v_id from marketing.provider_connections
    where provider_code=p_provider_code and account_external_id is null
    order by updated_at desc limit 1 for update;
  if v_id is null then
    insert into marketing.provider_connections (provider_code,status,account_label,metadata,created_by)
    values (p_provider_code,'awaiting_credentials',btrim(p_business_label),jsonb_build_object('setup_notes',coalesce(p_setup_notes,'')),auth.uid())
    returning id into v_id;
  else
    update marketing.provider_connections set status='awaiting_credentials',account_label=btrim(p_business_label),metadata=jsonb_build_object('setup_notes',coalesce(p_setup_notes,'')),updated_at=now() where id=v_id;
  end if;
  insert into marketing.audit_logs(actor_id,action,target_type,target_id,details)
  values(auth.uid(),'integration.setup_started','provider_connection',v_id,jsonb_build_object('provider_code',p_provider_code));
  return v_id;
end;
$fn$;
revoke all on function marketing.configure_provider_setup(text,text,text) from public, anon;
grant execute on function marketing.configure_provider_setup(text,text,text) to authenticated;

create or replace function marketing.save_workflow_draft(p_id uuid,p_name text,p_description text,p_definition jsonb)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare
  v_id uuid := coalesce(p_id,extensions.gen_random_uuid());
  v_nodes jsonb := p_definition->'nodes';
  v_edges jsonb := p_definition->'edges';
  v_count integer;
  v_node jsonb;
begin
  if not identity.has_permission('marketing.automation.manage') then raise exception 'missing permission: marketing.automation.manage' using errcode = '42501'; end if;
  if p_name is null or length(btrim(p_name)) not between 1 and 120 or length(coalesce(p_description,'')) > 1000
    or jsonb_typeof(p_definition) <> 'object' or jsonb_typeof(v_nodes) <> 'array' or jsonb_typeof(v_edges) <> 'array'
    or jsonb_array_length(v_nodes) not between 2 and 50 or jsonb_array_length(v_edges) > 100 then raise exception 'invalid workflow definition' using errcode = '22023'; end if;
  select count(*) into v_count from jsonb_array_elements(v_nodes) n where coalesce(n->>'id','') <> '';
  if v_count <> jsonb_array_length(v_nodes) or v_count <> (select count(distinct n->>'id') from jsonb_array_elements(v_nodes) n) then raise exception 'workflow node ids must be present and unique' using errcode = '22023'; end if;
  if (select count(*) from jsonb_array_elements(v_nodes) n where n->>'type' in ('customer_registered','first_order_completed','cart_abandoned','order_completed','customer_inactive','subscription_expiring','loyalty_milestone','scheduled_trigger')) <> 1 then raise exception 'workflow must contain exactly one supported trigger' using errcode = '22023'; end if;
  for v_node in select value from jsonb_array_elements(v_nodes) loop
    if coalesce(v_node->>'type','') not in ('customer_registered','first_order_completed','cart_abandoned','order_completed','customer_inactive','subscription_expiring','loyalty_milestone','scheduled_trigger','condition','delay','branch','send_push','send_email','send_whatsapp','send_sms','send_in_app','assign_coupon','update_segment','exit') then raise exception 'unsupported workflow node type' using errcode = '22023'; end if;
  end loop;
  if exists (select 1 from jsonb_array_elements(v_edges) e
    where not exists (select 1 from jsonb_array_elements(v_nodes) n where n->>'id'=e->>'source')
       or not exists (select 1 from jsonb_array_elements(v_nodes) n where n->>'id'=e->>'target')) then raise exception 'workflow edge references an unknown node' using errcode = '22023'; end if;
  if exists (
    with recursive walk(start_id,node_id,path,cycle) as (
      select n->>'id',n->>'id',array[n->>'id'],false from jsonb_array_elements(v_nodes) n
      union all
      select w.start_id,e->>'target',w.path || (e->>'target'),(e->>'target')=any(w.path)
      from walk w join jsonb_array_elements(v_edges) e on e->>'source'=w.node_id where not w.cycle and cardinality(w.path)<=v_count
    ) select 1 from walk where cycle
  ) then raise exception 'workflow contains a cycle' using errcode = '22023'; end if;
  insert into marketing.workflows(id,name,description,status,current_version,definition,created_by,updated_at)
  values(v_id,btrim(p_name),coalesce(p_description,''),'draft',1,p_definition,auth.uid(),now())
  on conflict(id) do update set name=excluded.name,description=excluded.description,status='draft',current_version=marketing.workflows.current_version+1,definition=excluded.definition,updated_at=now();
  insert into marketing.audit_logs(actor_id,action,target_type,target_id,details)
  values(auth.uid(),'workflow.draft_saved','workflow',v_id,jsonb_build_object('node_count',v_count));
  return v_id;
end;
$fn$;
revoke all on function marketing.save_workflow_draft(uuid,text,text,jsonb) from public, anon;
grant execute on function marketing.save_workflow_draft(uuid,text,text,jsonb) to authenticated;

notify pgrst, 'reload schema';
