-- Phase 3.3 adds an evaluation-only authorization plane. These identities never become business staff.
begin;

create table ai_eval.identities (
  id uuid primary key default gen_random_uuid(),
  run_id uuid not null references ai_eval.runs(id) on delete cascade,
  auth_user_id uuid not null references auth.users(id) on delete cascade,
  role_key text not null check (role_key in ('branch_a_employee','branch_b_employee','cross_branch_employee','read_only_employee','synthetic_customer','authenticated_non_staff')),
  is_enabled boolean not null default true,
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  unique(run_id,auth_user_id)
);
create table ai_eval.identity_scopes (
  identity_id uuid not null references ai_eval.identities(id) on delete cascade,
  branch_id uuid not null references ai_eval.branches(id) on delete cascade,
  capability text not null check (capability in ('admin.metric.sales','admin.metric.products','admin.metric.inventory','admin.metric.payments','admin.metric.coupons','admin.metric.loyalty','admin.metric.subscriptions','admin.metric.pickup','customer.catalog','customer.options')),
  primary key(identity_id,branch_id,capability)
);
alter table ai_eval.identities enable row level security;
alter table ai_eval.identity_scopes enable row level security;
revoke all on ai_eval.identities,ai_eval.identity_scopes from public,anon,authenticated;
grant all on ai_eval.identities,ai_eval.identity_scopes to service_role;

create or replace function ai_eval.assert_identity_scope(p_run_id uuid,p_branch_id uuid,p_capability text)
returns boolean language plpgsql stable security definer set search_path = '' as $function$
begin
  if auth.uid() is null or p_capability is null or not exists(
    select 1
    from ai_eval.identities i
    join ai_eval.identity_scopes s on s.identity_id=i.id
    join ai_eval.runs r on r.id=i.run_id
    join ai_eval.branches b on b.id=s.branch_id and b.run_id=i.run_id
    where i.auth_user_id=auth.uid() and i.run_id=p_run_id
      and i.is_enabled and i.expires_at>now()
      and r.fixture_key='phase3_2_customer_admin_v1' and r.status='ready' and r.expires_at>now()
      and b.id=p_branch_id and s.capability=p_capability
  ) then
    raise exception 'synthetic evaluation scope denied' using errcode='42501';
  end if;
  return true;
end;
$function$;
revoke all on function ai_eval.assert_identity_scope(uuid,uuid,text) from public,anon;
grant execute on function ai_eval.assert_identity_scope(uuid,uuid,text) to authenticated,service_role;

create or replace function ai_eval.provision_identity(p_run_id uuid,p_auth_user_id uuid,p_role text,p_branch_ids uuid[])
returns uuid language plpgsql security definer set search_path = '' as $function$
declare
  v_email text;
  v_branch_a uuid;
  v_branch_b uuid;
  v_identity_id uuid;
  v_run_expires timestamptz;
begin
  if p_role is null or p_role not in ('branch_a_employee','branch_b_employee','cross_branch_employee','read_only_employee','synthetic_customer','authenticated_non_staff') then
    raise exception 'unsupported synthetic identity role' using errcode='22023';
  end if;
  select email into v_email from auth.users
    where id=p_auth_user_id and email_confirmed_at is not null;
  if v_email is null or lower(split_part(v_email,'@',2))<>'ai-eval.invalid'
      or lower(split_part(v_email,'@',1)) not like 'p3-3-%' then
    raise exception 'confirmed synthetic ai-eval.invalid Auth user required' using errcode='42501';
  end if;
  if exists(select 1 from identity.staff_members where user_id=p_auth_user_id) then
    raise exception 'evaluation identity cannot be a business staff member' using errcode='42501';
  end if;
  select id into v_branch_a from ai_eval.branches where run_id=p_run_id and code='A';
  select id into v_branch_b from ai_eval.branches where run_id=p_run_id and code='B';
  select expires_at into v_run_expires from ai_eval.runs
    where id=p_run_id and fixture_key='phase3_2_customer_admin_v1' and status='ready' and expires_at>now();
  if v_branch_a is null or v_branch_b is null or v_run_expires is null then
    raise exception 'synthetic evaluation run is unavailable' using errcode='22023';
  end if;
  if p_role in ('branch_a_employee','read_only_employee','synthetic_customer','authenticated_non_staff') then
    if p_branch_ids is distinct from array[v_branch_a]::uuid[] then
      raise exception 'role has an invalid branch scope' using errcode='42501';
    end if;
  elsif p_role='branch_b_employee' then
    if p_branch_ids is distinct from array[v_branch_b]::uuid[] then
      raise exception 'role has an invalid branch scope' using errcode='42501';
    end if;
  elsif coalesce(cardinality(p_branch_ids),0)<>2 or not (v_branch_a=any(p_branch_ids)) or not (v_branch_b=any(p_branch_ids)) then
    raise exception 'cross-branch role requires exactly both fixture branches' using errcode='42501';
  end if;

  insert into ai_eval.identities(run_id,auth_user_id,role_key,expires_at)
    values(p_run_id,p_auth_user_id,p_role,least(v_run_expires,now()+interval '7 days'))
    returning id into v_identity_id;
  insert into ai_eval.identity_scopes(identity_id,branch_id,capability)
  select v_identity_id,scope.branch_id,capability.name
  from unnest(p_branch_ids) as scope(branch_id)
  cross join unnest(case
    when p_role in ('branch_a_employee','branch_b_employee','cross_branch_employee') then array[
      'admin.metric.sales','admin.metric.products','admin.metric.inventory','admin.metric.payments',
      'admin.metric.coupons','admin.metric.loyalty','admin.metric.subscriptions','admin.metric.pickup'
    ]::text[]
    when p_role='read_only_employee' then array['admin.metric.sales','admin.metric.products']::text[]
    when p_role='synthetic_customer' then array['customer.catalog','customer.options']::text[]
    else array[]::text[]
  end) as capability(name);
  return v_identity_id;
end;
$function$;
revoke all on function ai_eval.provision_identity(uuid,uuid,text,uuid[]) from public,anon,authenticated;
grant execute on function ai_eval.provision_identity(uuid,uuid,text,uuid[]) to service_role;

create or replace function ai_eval.cleanup_identity(p_run_id uuid,p_auth_user_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $function$
begin
  delete from ai_eval.identities where run_id=p_run_id and auth_user_id=p_auth_user_id;
  return found;
end;
$function$;
revoke all on function ai_eval.cleanup_identity(uuid,uuid) from public,anon,authenticated;
grant execute on function ai_eval.cleanup_identity(uuid,uuid) to service_role;
create or replace function public.admin_assistant_eval_metrics_scoped(p_run_id uuid,p_branch_id uuid,p_metric text)
returns jsonb language plpgsql stable security definer set search_path = '' as $function$
declare v_result jsonb;
begin
  if p_metric is null or p_metric not in ('sales','products','inventory','payments','coupons','loyalty','subscriptions','pickup') then raise exception 'unsupported synthetic evaluation metric' using errcode='22023'; end if;
  perform ai_eval.assert_identity_scope(p_run_id,p_branch_id,'admin.metric.'||p_metric);
  if p_metric='sales' then
    select jsonb_build_object('branch_id',p_branch_id,'periods',coalesce(jsonb_object_agg(q.period,jsonb_build_object('orders',q.orders,'sales',q.sales,'average_order_value',q.aov)),'{}'::jsonb),'excluded_incomplete_orders',(select count(*) from ai_eval.records r where r.run_id=p_run_id and r.branch_id=p_branch_id and r.record_type='order' and r.payload->>'status'<>'completed')) into v_result
    from (select payload->>'period' period,count(*)::int orders,sum((payload->>'total')::numeric)::numeric(10,2) sales,round(avg((payload->>'total')::numeric),2)::numeric(10,2) aov from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='order' and payload->>'status'='completed' group by payload->>'period') q;
  elsif p_metric='products' then
    select jsonb_build_object('branch_id',p_branch_id,'rows',coalesce(jsonb_agg(jsonb_build_object('product',q.product,'name',q.name,'units_sold',q.units,'orders',q.orders,'sales',q.sales) order by q.sales desc),'[]'::jsonb)) into v_result
    from (select i.payload->>'product' product,i.payload->>'name' name,sum((i.payload->>'quantity')::int) units,count(distinct i.payload->>'order') orders,sum((i.payload->>'line_total')::numeric)::numeric(10,2) sales from ai_eval.records i join ai_eval.records o on o.run_id=i.run_id and o.id=(i.payload->>'order')::uuid and o.record_type='order' where i.run_id=p_run_id and i.branch_id=p_branch_id and i.record_type='item' and o.payload->>'status'='completed' group by i.payload->>'product',i.payload->>'name') q;
  elsif p_metric='inventory' then
    select jsonb_build_object('branch_id',p_branch_id,'rows',coalesce(jsonb_agg(jsonb_build_object('product',s.payload->>'product','tracked',(s.payload->>'tracked')::boolean,'quantity_on_hand',s.payload->'on_hand','quantity_reserved',(s.payload->>'reserved')::int,'available_quantity',case when (s.payload->>'tracked')::boolean then (s.payload->>'on_hand')::int-(s.payload->>'reserved')::int else null end,'movements',coalesce(m.movements,0)) order by s.payload->>'product'),'[]'::jsonb)) into v_result
    from ai_eval.records s left join lateral (select count(*) movements from ai_eval.records x where x.run_id=s.run_id and x.branch_id=s.branch_id and x.record_type='movement' and x.payload->>'product'=s.payload->>'product') m on true where s.run_id=p_run_id and s.branch_id=p_branch_id and s.record_type='stock';
  elsif p_metric='payments' then
    select jsonb_build_object('branch_id',p_branch_id,'rows',coalesce(jsonb_agg(jsonb_build_object('kind',q.kind,'status',q.status,'events',q.events,'amount',q.amount) order by q.kind,q.status),'[]'::jsonb)) into v_result from (select payload->>'kind' kind,payload->>'status' status,count(*)::int events,sum((payload->>'amount')::numeric)::numeric(10,2) amount from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='payment' group by payload->>'kind',payload->>'status') q;
  elsif p_metric='coupons' then
    select jsonb_build_object('branch_id',p_branch_id,'rows',coalesce(jsonb_agg(jsonb_build_object('code',c.payload->>'code','redemptions',q.redemptions,'discount_total',q.amount) order by c.payload->>'code'),'[]'::jsonb)) into v_result from ai_eval.records c join (select payload->>'coupon' coupon,count(*)::int redemptions,sum((payload->>'amount')::numeric)::numeric(10,2) amount from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='redemption' group by payload->>'coupon') q on q.coupon=c.payload->>'key' where c.run_id=p_run_id and c.record_type='coupon';
  elsif p_metric='loyalty' then
    select jsonb_build_object(
      'branch_id',p_branch_id,
      'events',(select count(*) from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='loyalty'),
      'points_delta',(select coalesce(sum((payload->>'points')::int),0) from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='loyalty'),
      'by_type',coalesce((select jsonb_object_agg(q.kind,q.points) from (select payload->>'type' kind,sum((payload->>'points')::int)::int points from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='loyalty' group by payload->>'type') q),'{}'::jsonb)
    ) into v_result;
  elsif p_metric='subscriptions' then
    select jsonb_build_object('branch_id',p_branch_id,'subscriptions',count(*),'active',count(*) filter(where payload->>'status'='active'),'expired',count(*) filter(where payload->>'status'='expired'),'usage_units',(select coalesce(sum((u.payload->>'units')::int),0) from ai_eval.records u where u.run_id=p_run_id and u.branch_id=p_branch_id and u.record_type='usage'),'usage_events',(select count(*) from ai_eval.records u where u.run_id=p_run_id and u.branch_id=p_branch_id and u.record_type='usage')) into v_result from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='subscription';
  else
    select jsonb_build_object('branch_id',p_branch_id,'windows',coalesce(jsonb_agg(jsonb_build_object('weekday',(payload->>'weekday')::int,'opens',payload->>'opens','closes',payload->>'closes','slot_minutes',(payload->>'slot_minutes')::int,'capacity',(payload->>'capacity')::int,'enabled',(payload->>'enabled')::boolean) order by (payload->>'weekday')::int),'[]'::jsonb)) into v_result from ai_eval.records where run_id=p_run_id and branch_id=p_branch_id and record_type='pickup';
  end if;
  return coalesce(v_result,'{}'::jsonb);
end;
$function$;
create or replace function public.admin_assistant_eval_customer_catalog_scoped(p_run_id uuid,p_branch_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $function$
declare v_result jsonb;
begin
  perform ai_eval.assert_identity_scope(p_run_id,p_branch_id,'customer.catalog');
  select jsonb_build_object('branch_id',p_branch_id,'products',coalesce(jsonb_agg(jsonb_build_object('product_id',p.id,'sku',p.payload->>'sku','name_ar',p.payload->>'ar','name_en',p.payload->>'en','category_key',p.payload->>'category','effective_price',(price.payload->>'price')::numeric,'available',(price.payload->>'available')::boolean,'stock_tracked',coalesce((stock.payload->>'tracked')::boolean,false),'physical_stock',case when (stock.payload->>'tracked')::boolean then (stock.payload->>'on_hand')::int else null end,'ingredients',p.payload->'ingredients','allergens',p.payload->'allergens','knowledge_status',p.payload->>'knowledge_status','options',coalesce((select jsonb_agg(jsonb_build_object('group_key',g.payload->>'key','name_ar',g.payload->>'ar','name_en',g.payload->>'en','required',(g.payload->>'min')::int>0,'min_select',(g.payload->>'min')::int,'max_select',(g.payload->>'max')::int,'choices',coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'name_ar',o.payload->>'ar','name_en',o.payload->>'en','price_delta',(o.payload->>'price_delta')::numeric) order by o.payload->>'en') from ai_eval.records o where o.run_id=p_run_id and o.record_type='option' and o.payload->>'group'=g.payload->>'key'),'[]'::jsonb)) order by g.payload->>'key') from ai_eval.records g where g.run_id=p_run_id and g.record_type='option_group' and g.payload->>'product'=p.payload->>'key'),'[]'::jsonb)) order by p.payload->>'sku'),'[]'::jsonb)) into v_result
  from ai_eval.records p join ai_eval.records price on price.run_id=p.run_id and price.record_type='price' and price.branch_id=p_branch_id and price.payload->>'product'=p.payload->>'key' left join ai_eval.records stock on stock.run_id=p.run_id and stock.record_type='stock' and stock.branch_id=p_branch_id and stock.payload->>'product'=p.payload->>'key' where p.run_id=p_run_id and p.record_type='product';
  return coalesce(v_result,'{}'::jsonb);
end;
$function$;
create or replace function public.admin_assistant_eval_validate_options_scoped(p_run_id uuid,p_branch_id uuid,p_product_key text,p_option_ids uuid[] default '{}')
returns jsonb language plpgsql stable security definer set search_path = '' as $function$
declare v_errors jsonb := '[]'::jsonb; v_count integer;
begin
  perform ai_eval.assert_identity_scope(p_run_id,p_branch_id,'customer.options');
  if not exists(select 1 from ai_eval.records where run_id=p_run_id and record_type='product' and payload->>'key'=p_product_key) then raise exception 'synthetic product not found' using errcode='22023'; end if;
  select count(*) into v_count from unnest(coalesce(p_option_ids,'{}'::uuid[])) x;
  if v_count<>(select count(distinct x) from unnest(coalesce(p_option_ids,'{}'::uuid[])) x) then v_errors:=v_errors||jsonb_build_array('duplicate_option'); end if;
  if exists(select 1 from unnest(coalesce(p_option_ids,'{}'::uuid[])) x where not exists(select 1 from ai_eval.records o join ai_eval.records g on g.run_id=o.run_id and g.record_type='option_group' and g.payload->>'key'=o.payload->>'group' where o.run_id=p_run_id and o.id=x and o.record_type='option' and g.payload->>'product'=p_product_key)) then v_errors:=v_errors||jsonb_build_array('option_not_available_for_product'); end if;
  if exists(select 1 from ai_eval.records g where g.run_id=p_run_id and g.record_type='option_group' and g.payload->>'product'=p_product_key and (select count(*) from ai_eval.records o where o.run_id=p_run_id and o.record_type='option' and o.payload->>'group'=g.payload->>'key' and o.id=any(coalesce(p_option_ids,'{}'::uuid[]))) not between (g.payload->>'min')::int and (g.payload->>'max')::int) then v_errors:=v_errors||jsonb_build_array('required_or_cardinality_rule_failed'); end if;
  return jsonb_build_object('valid',v_errors='[]'::jsonb,'errors',v_errors);
end;
$function$;
revoke all on function public.admin_assistant_eval_metrics(uuid,uuid,text) from public,anon,authenticated;
revoke all on function public.admin_assistant_eval_customer_catalog(uuid,uuid) from public,anon,authenticated;
revoke all on function public.admin_assistant_eval_validate_options(uuid,uuid,text,uuid[]) from public,anon,authenticated;
revoke all on function public.admin_assistant_eval_metrics_scoped(uuid,uuid,text) from public,anon;
revoke all on function public.admin_assistant_eval_customer_catalog_scoped(uuid,uuid) from public,anon;
revoke all on function public.admin_assistant_eval_validate_options_scoped(uuid,uuid,text,uuid[]) from public,anon;
grant execute on function public.admin_assistant_eval_metrics_scoped(uuid,uuid,text) to authenticated;
grant execute on function public.admin_assistant_eval_customer_catalog_scoped(uuid,uuid) to authenticated;
grant execute on function public.admin_assistant_eval_validate_options_scoped(uuid,uuid,text,uuid[]) to authenticated;
commit;
