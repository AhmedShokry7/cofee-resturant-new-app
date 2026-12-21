-- Phase 3.2 synthetic evaluation fixture. All synthetic business-like facts
-- live in ai_eval and are only reachable through explicit, permission-scoped RPCs.
begin;

create schema if not exists ai_eval;
revoke all on schema ai_eval from public, anon, authenticated;
grant usage on schema ai_eval to service_role;

create table ai_eval.runs (
  id uuid primary key,
  fixture_key text not null unique check (fixture_key = 'phase3_2_customer_admin_v1'),
  status text not null check (status in ('ready','disabled')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  check (expires_at > created_at)
);

create table ai_eval.branches (
  id uuid primary key,
  run_id uuid not null references ai_eval.runs(id) on delete cascade,
  scope_branch_id uuid not null references core.branches(id) on delete restrict,
  code text not null check (code in ('A','B')),
  name_ar text not null,
  name_en text not null,
  unique (run_id, code),
  unique (run_id, scope_branch_id)
);

create table ai_eval.records (
  id uuid primary key,
  run_id uuid not null references ai_eval.runs(id) on delete cascade,
  branch_id uuid references ai_eval.branches(id) on delete cascade,
  record_type text not null check (record_type in (
    'period','category','product','price','option_group','option','stock','movement',
    'coupon','order','item','payment','redemption','loyalty','subscription','usage','pickup'
  )),
  payload jsonb not null check (jsonb_typeof(payload)='object'),
  unique (run_id, id)
);

alter table ai_eval.runs enable row level security;
alter table ai_eval.branches enable row level security;
alter table ai_eval.records enable row level security;
revoke all on ai_eval.runs,ai_eval.branches,ai_eval.records from public,anon,authenticated;

create or replace function ai_eval.reset_phase3_2_fixture()
returns void language plpgsql security definer set search_path = '' as $function$
begin
  delete from ai_eval.runs where id='3c2e0000-0000-4000-8000-000000000001'::uuid;
end;
$function$;

create or replace function ai_eval.create_phase3_2_fixture()
returns void language plpgsql security definer set search_path = '' as $function$
declare v_branch_a uuid; v_branch_b uuid; v_run uuid := '3c2e0000-0000-4000-8000-000000000001'::uuid;
begin
  perform ai_eval.reset_phase3_2_fixture();
  if (select count(*) from core.branches where code in ('1','2') and is_active)=2 then
    select id into v_branch_a from core.branches where code='1' and is_active;
    select id into v_branch_b from core.branches where code='2' and is_active;
  else
    raise exception 'fixture requires the verified active branch codes 1 and 2';
  end if;
  insert into ai_eval.runs(id,fixture_key,status,expires_at)
  values(v_run,'phase3_2_customer_admin_v1','ready',now()+interval '90 days');
  insert into ai_eval.branches(id,run_id,scope_branch_id,code,name_ar,name_en) values
    ('3c2e0000-0000-4000-8000-000000000011',v_run,v_branch_a,'A','فرع اختبار اصطناعي A','TEST ONLY Branch A'),
    ('3c2e0000-0000-4000-8000-000000000012',v_run,v_branch_b,'B','فرع اختبار اصطناعي B','TEST ONLY Branch B');

  insert into ai_eval.records(id,run_id,branch_id,record_type,payload)
  select x.id,v_run,x.branch_id,x.kind,x.payload from (values
    ('3c2e0000-0000-4000-8000-000000000020'::uuid,null::uuid,'period',jsonb_build_object('key','previous','start','2026-11-01T00:00:00+03:00','end','2026-11-08T00:00:00+03:00')),
    ('3c2e0000-0000-4000-8000-000000000021'::uuid,null::uuid,'period',jsonb_build_object('key','current','start','2026-12-01T00:00:00+03:00','end','2026-12-08T00:00:00+03:00')),
    ('3c2e0000-0000-4000-8000-000000000022'::uuid,null::uuid,'category',jsonb_build_object('key','drink','ar','مشروبات اختبارية','en','TEST ONLY Drinks')),
    ('3c2e0000-0000-4000-8000-000000000023'::uuid,null::uuid,'category',jsonb_build_object('key','bakery','ar','مخبوزات اختبارية','en','TEST ONLY Bakery')),
    ('3c2e0000-0000-4000-8000-000000000024'::uuid,null::uuid,'product',jsonb_build_object('key','espresso','category','drink','sku','TEST-P3-ESP','ar','إسبريسو اختباري','en','TEST ONLY Espresso','base_price',12,'knowledge_status','unknown','ingredients',null,'allergens',null)),
    ('3c2e0000-0000-4000-8000-000000000025'::uuid,null::uuid,'product',jsonb_build_object('key','latte','category','drink','sku','TEST-P3-LAT','ar','لاتيه اختباري','en','TEST ONLY Latte','base_price',18,'knowledge_status','unknown','ingredients',null,'allergens',null)),
    ('3c2e0000-0000-4000-8000-000000000026'::uuid,null::uuid,'product',jsonb_build_object('key','croissant','category','bakery','sku','TEST-P3-CRS','ar','كرواسون اختباري','en','TEST ONLY Croissant','base_price',9,'knowledge_status','unknown','ingredients',null,'allergens',null)),
    ('3c2e0000-0000-4000-8000-000000000027'::uuid,null::uuid,'option_group',jsonb_build_object('key','latte_size','product','latte','ar','حجم','en','TEST ONLY Size','min',1,'max',1)),
    ('3c2e0000-0000-4000-8000-000000000028'::uuid,null::uuid,'option_group',jsonb_build_object('key','latte_milk','product','latte','ar','حليب','en','TEST ONLY Milk','min',0,'max',1)),
    ('3c2e0000-0000-4000-8000-000000000029'::uuid,null::uuid,'option',jsonb_build_object('key','small','group','latte_size','ar','صغير','en','TEST ONLY Small','price_delta',0)),
    ('3c2e0000-0000-4000-8000-000000000030'::uuid,null::uuid,'option',jsonb_build_object('key','large','group','latte_size','ar','كبير','en','TEST ONLY Large','price_delta',3)),
    ('3c2e0000-0000-4000-8000-000000000031'::uuid,null::uuid,'option',jsonb_build_object('key','oat','group','latte_milk','ar','شوفان','en','TEST ONLY Oat Milk','price_delta',2)),
    ('3c2e0000-0000-4000-8000-000000000032'::uuid,null::uuid,'option',jsonb_build_object('key','regular','group','latte_milk','ar','عادي','en','TEST ONLY Regular Milk','price_delta',0)),
    ('3c2e0000-0000-4000-8000-000000000040'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'price',jsonb_build_object('product','espresso','price',12,'available',true)),
    ('3c2e0000-0000-4000-8000-000000000041'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'price',jsonb_build_object('product','espresso','price',13,'available',true)),
    ('3c2e0000-0000-4000-8000-000000000042'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'price',jsonb_build_object('product','latte','price',18,'available',true)),
    ('3c2e0000-0000-4000-8000-000000000043'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'price',jsonb_build_object('product','latte','price',19,'available',true)),
    ('3c2e0000-0000-4000-8000-000000000044'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'price',jsonb_build_object('product','croissant','price',9,'available',true)),
    ('3c2e0000-0000-4000-8000-000000000045'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'price',jsonb_build_object('product','croissant','price',9,'available',false)),
    ('3c2e0000-0000-4000-8000-000000000046'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'stock',jsonb_build_object('product','espresso','tracked',true,'on_hand',12,'reserved',2)),
    ('3c2e0000-0000-4000-8000-000000000047'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'stock',jsonb_build_object('product','espresso','tracked',false,'on_hand',null,'reserved',0)),
    ('3c2e0000-0000-4000-8000-000000000048'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'stock',jsonb_build_object('product','latte','tracked',true,'on_hand',8,'reserved',1)),
    ('3c2e0000-0000-4000-8000-000000000049'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'stock',jsonb_build_object('product','latte','tracked',true,'on_hand',5,'reserved',0)),
    ('3c2e0000-0000-4000-8000-000000000050'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'stock',jsonb_build_object('product','croissant','tracked',false,'on_hand',null,'reserved',0)),
    ('3c2e0000-0000-4000-8000-000000000051'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'stock',jsonb_build_object('product','croissant','tracked',false,'on_hand',null,'reserved',0)),
    ('3c2e0000-0000-4000-8000-000000000052'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'movement',jsonb_build_object('product','espresso','type','received','delta',20,'at','2026-12-02T09:00:00+03:00')),
    ('3c2e0000-0000-4000-8000-000000000053'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'movement',jsonb_build_object('product','espresso','type','sale','delta',-8,'at','2026-12-03T10:00:00+03:00')),
    ('3c2e0000-0000-4000-8000-000000000054'::uuid,null::uuid,'coupon',jsonb_build_object('key','coffee5','code','TEST ONLY COFFEE5','type','fixed','value',5)),
    ('3c2e0000-0000-4000-8000-000000000055'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'order',jsonb_build_object('period','previous','customer','TEST ONLY Customer A1','at','2026-11-02T10:00:00+03:00','status','completed','fulfillment','pickup','subtotal',30,'discount',0,'tax',0,'total',30)),
    ('3c2e0000-0000-4000-8000-000000000056'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'order',jsonb_build_object('period','previous','customer','TEST ONLY Customer A2','at','2026-11-05T12:00:00+03:00','status','completed','fulfillment','dine_in','subtotal',40,'discount',0,'tax',0,'total',40)),
    ('3c2e0000-0000-4000-8000-000000000057'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'order',jsonb_build_object('period','current','customer','TEST ONLY Customer A1','at','2026-12-02T10:00:00+03:00','status','completed','fulfillment','pickup','subtotal',30,'discount',5,'tax',0,'total',25,'coupon','coffee5')),
    ('3c2e0000-0000-4000-8000-000000000058'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'order',jsonb_build_object('period','current','customer','TEST ONLY Customer A3','at','2026-12-05T12:00:00+03:00','status','completed','fulfillment','dine_in','subtotal',35,'discount',0,'tax',0,'total',35)),
    ('3c2e0000-0000-4000-8000-000000000059'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'order',jsonb_build_object('period','current','customer','TEST ONLY Customer A4','at','2026-12-06T12:00:00+03:00','status','pending','fulfillment','pickup','subtotal',99,'discount',0,'tax',0,'total',99)),
    ('3c2e0000-0000-4000-8000-000000000060'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'order',jsonb_build_object('period','previous','customer','TEST ONLY Customer B1','at','2026-11-03T09:00:00+03:00','status','completed','fulfillment','pickup','subtotal',32,'discount',0,'tax',0,'total',32)),
    ('3c2e0000-0000-4000-8000-000000000061'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'order',jsonb_build_object('period','previous','customer','TEST ONLY Customer B2','at','2026-11-06T12:00:00+03:00','status','completed','fulfillment','dine_in','subtotal',28,'discount',0,'tax',0,'total',28)),
    ('3c2e0000-0000-4000-8000-000000000062'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'order',jsonb_build_object('period','current','customer','TEST ONLY Customer B1','at','2026-12-03T09:00:00+03:00','status','completed','fulfillment','pickup','subtotal',36,'discount',0,'tax',0,'total',36)),
    ('3c2e0000-0000-4000-8000-000000000063'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'order',jsonb_build_object('period','current','customer','TEST ONLY Customer B3','at','2026-12-06T12:00:00+03:00','status','completed','fulfillment','dine_in','subtotal',34,'discount',0,'tax',0,'total',34)),
    ('3c2e0000-0000-4000-8000-000000000064'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000055','product','espresso','name','TEST ONLY Espresso','quantity',2,'unit_price',12,'line_total',24)),
    ('3c2e0000-0000-4000-8000-000000000065'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000056','product','latte','name','TEST ONLY Latte','quantity',2,'unit_price',20,'line_total',40)),
    ('3c2e0000-0000-4000-8000-000000000066'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000057','product','espresso','name','TEST ONLY Espresso','quantity',1,'unit_price',12,'line_total',12)),
    ('3c2e0000-0000-4000-8000-000000000067'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000057','product','croissant','name','TEST ONLY Croissant','quantity',2,'unit_price',9,'line_total',18)),
    ('3c2e0000-0000-4000-8000-000000000068'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000058','product','latte','name','TEST ONLY Latte','quantity',1,'unit_price',18,'line_total',18)),
    ('3c2e0000-0000-4000-8000-000000000069'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000060','product','espresso','name','TEST ONLY Espresso','quantity',2,'unit_price',13,'line_total',26)),
    ('3c2e0000-0000-4000-8000-000000000070'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000061','product','latte','name','TEST ONLY Latte','quantity',1,'unit_price',19,'line_total',19)),
    ('3c2e0000-0000-4000-8000-000000000071'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000062','product','espresso','name','TEST ONLY Espresso','quantity',1,'unit_price',13,'line_total',13)),
    ('3c2e0000-0000-4000-8000-000000000072'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'item',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000063','product','latte','name','TEST ONLY Latte','quantity',1,'unit_price',19,'line_total',19)),
    ('3c2e0000-0000-4000-8000-000000000073'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000055','kind','payment','status','succeeded','amount',30)),
    ('3c2e0000-0000-4000-8000-000000000074'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000056','kind','payment','status','succeeded','amount',40)),
    ('3c2e0000-0000-4000-8000-000000000075'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000057','kind','payment','status','succeeded','amount',25)),
    ('3c2e0000-0000-4000-8000-000000000076'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000057','kind','refund','status','succeeded','amount',5)),
    ('3c2e0000-0000-4000-8000-000000000077'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000058','kind','payment','status','succeeded','amount',35)),
    ('3c2e0000-0000-4000-8000-000000000078'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000060','kind','payment','status','succeeded','amount',32)),
    ('3c2e0000-0000-4000-8000-000000000079'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000061','kind','payment','status','succeeded','amount',28)),
    ('3c2e0000-0000-4000-8000-000000000080'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000062','kind','payment','status','succeeded','amount',36)),
    ('3c2e0000-0000-4000-8000-000000000081'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'payment',jsonb_build_object('order','3c2e0000-0000-4000-8000-000000000063','kind','payment','status','succeeded','amount',34)),
    ('3c2e0000-0000-4000-8000-000000000082'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'redemption',jsonb_build_object('coupon','coffee5','order','3c2e0000-0000-4000-8000-000000000057','amount',5)),
    ('3c2e0000-0000-4000-8000-000000000083'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'loyalty',jsonb_build_object('customer','TEST ONLY Customer A1','order','3c2e0000-0000-4000-8000-000000000055','type','earned','points',3)),
    ('3c2e0000-0000-4000-8000-000000000084'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'loyalty',jsonb_build_object('customer','TEST ONLY Customer A1','order','3c2e0000-0000-4000-8000-000000000057','type','redeemed','points',-5)),
    ('3c2e0000-0000-4000-8000-000000000085'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'loyalty',jsonb_build_object('customer','TEST ONLY Customer B1','order','3c2e0000-0000-4000-8000-000000000062','type','earned','points',4)),
    ('3c2e0000-0000-4000-8000-000000000086'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'subscription',jsonb_build_object('customer','TEST ONLY Subscriber A','product','latte','status','active','entitled',10,'used',3,'start','2026-12-01','end','2027-01-01')),
    ('3c2e0000-0000-4000-8000-000000000087'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'subscription',jsonb_build_object('customer','TEST ONLY Subscriber B','product','espresso','status','expired','entitled',8,'used',8,'start','2026-10-01','end','2026-11-01')),
    ('3c2e0000-0000-4000-8000-000000000088'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'usage',jsonb_build_object('subscription','3c2e0000-0000-4000-8000-000000000086','units',2,'amount',0,'at','2026-12-03T11:00:00+03:00')),
    ('3c2e0000-0000-4000-8000-000000000089'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'usage',jsonb_build_object('subscription','3c2e0000-0000-4000-8000-000000000087','units',2,'amount',0,'at','2026-10-12T11:00:00+03:00')),
    ('3c2e0000-0000-4000-8000-000000000090'::uuid,'3c2e0000-0000-4000-8000-000000000011'::uuid,'pickup',jsonb_build_object('weekday',1,'opens','08:00','closes','18:00','slot_minutes',15,'capacity',8,'enabled',true)),
    ('3c2e0000-0000-4000-8000-000000000091'::uuid,'3c2e0000-0000-4000-8000-000000000012'::uuid,'pickup',jsonb_build_object('weekday',1,'opens','09:00','closes','17:00','slot_minutes',30,'capacity',6,'enabled',true))
  ) as x(id,branch_id,kind,payload);

  if (select count(*) from ai_eval.records where run_id=v_run) <> 65 then
    raise exception 'fixture row count does not match the Phase 3.2 contract';
  end if;
end;
$function$;

create or replace function public.admin_assistant_eval_metrics(p_run_id uuid,p_branch_id uuid,p_metric text)
returns jsonb language plpgsql stable security definer set search_path = '' as $function$
declare v_scope_branch uuid; v_permission text; v_result jsonb;
begin
  if p_metric is null or p_metric not in ('sales','products','inventory','payments','coupons','loyalty','subscriptions','pickup') then raise exception 'unsupported synthetic evaluation metric' using errcode='22023'; end if;
  v_permission := case p_metric when 'sales' then 'orders.read' when 'products' then 'orders.read' when 'inventory' then 'inventory.read' when 'payments' then 'payments.read' when 'coupons' then 'coupons.read' when 'loyalty' then 'loyalty.read' when 'subscriptions' then 'subscriptions.manage' else 'settings.write' end;
  if not identity.is_staff() or not identity.has_permission(v_permission) then raise exception 'missing permission for synthetic evaluation metric' using errcode='42501'; end if;
  if not exists(select 1 from ai_eval.runs where id=p_run_id and fixture_key='phase3_2_customer_admin_v1' and status='ready' and expires_at>now()) then raise exception 'synthetic evaluation run is unavailable' using errcode='22023'; end if;
  select scope_branch_id into v_scope_branch from ai_eval.branches where id=p_branch_id and run_id=p_run_id;
  if v_scope_branch is null or not identity.can_manage_branch(v_scope_branch) then raise exception 'synthetic branch is outside caller scope' using errcode='42501'; end if;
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

create or replace function public.admin_assistant_eval_customer_catalog(p_run_id uuid,p_branch_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $function$
declare v_scope_branch uuid; v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('orders.read') then raise exception 'orders.read required for synthetic customer evaluation' using errcode='42501'; end if;
  if not exists(select 1 from ai_eval.runs where id=p_run_id and fixture_key='phase3_2_customer_admin_v1' and status='ready' and expires_at>now()) then raise exception 'synthetic evaluation run is unavailable' using errcode='22023'; end if;
  select scope_branch_id into v_scope_branch from ai_eval.branches where id=p_branch_id and run_id=p_run_id;
  if v_scope_branch is null or not identity.can_manage_branch(v_scope_branch) then raise exception 'synthetic branch is outside caller scope' using errcode='42501'; end if;
  select jsonb_build_object('branch_id',p_branch_id,'products',coalesce(jsonb_agg(jsonb_build_object('product_id',p.id,'sku',p.payload->>'sku','name_ar',p.payload->>'ar','name_en',p.payload->>'en','category_key',p.payload->>'category','effective_price',(price.payload->>'price')::numeric,'available',(price.payload->>'available')::boolean,'stock_tracked',coalesce((stock.payload->>'tracked')::boolean,false),'physical_stock',case when (stock.payload->>'tracked')::boolean then (stock.payload->>'on_hand')::int else null end,'ingredients',p.payload->'ingredients','allergens',p.payload->'allergens','knowledge_status',p.payload->>'knowledge_status','options',coalesce((select jsonb_agg(jsonb_build_object('group_key',g.payload->>'key','name_ar',g.payload->>'ar','name_en',g.payload->>'en','required',(g.payload->>'min')::int>0,'min_select',(g.payload->>'min')::int,'max_select',(g.payload->>'max')::int,'choices',coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'name_ar',o.payload->>'ar','name_en',o.payload->>'en','price_delta',(o.payload->>'price_delta')::numeric) order by o.payload->>'en') from ai_eval.records o where o.run_id=p_run_id and o.record_type='option' and o.payload->>'group'=g.payload->>'key'),'[]'::jsonb)) order by g.payload->>'key') from ai_eval.records g where g.run_id=p_run_id and g.record_type='option_group' and g.payload->>'product'=p.payload->>'key'),'[]'::jsonb)) order by p.payload->>'sku'),'[]'::jsonb)) into v_result
  from ai_eval.records p join ai_eval.records price on price.run_id=p.run_id and price.record_type='price' and price.branch_id=p_branch_id and price.payload->>'product'=p.payload->>'key' left join ai_eval.records stock on stock.run_id=p.run_id and stock.record_type='stock' and stock.branch_id=p_branch_id and stock.payload->>'product'=p.payload->>'key' where p.run_id=p_run_id and p.record_type='product';
  return coalesce(v_result,'{}'::jsonb);
end;
$function$;

create or replace function public.admin_assistant_eval_validate_options(p_run_id uuid,p_branch_id uuid,p_product_key text,p_option_ids uuid[] default '{}')
returns jsonb language plpgsql stable security definer set search_path = '' as $function$
declare v_scope_branch uuid; v_errors jsonb := '[]'::jsonb; v_count integer;
begin
  if not identity.is_staff() or not identity.has_permission('orders.read') then raise exception 'orders.read required for synthetic option evaluation' using errcode='42501'; end if;
  if not exists(select 1 from ai_eval.runs where id=p_run_id and fixture_key='phase3_2_customer_admin_v1' and status='ready' and expires_at>now()) then raise exception 'synthetic evaluation run is unavailable' using errcode='22023'; end if;
  select scope_branch_id into v_scope_branch from ai_eval.branches where id=p_branch_id and run_id=p_run_id;
  if v_scope_branch is null or not identity.can_manage_branch(v_scope_branch) then raise exception 'synthetic branch is outside caller scope' using errcode='42501'; end if;
  if not exists(select 1 from ai_eval.records where run_id=p_run_id and record_type='product' and payload->>'key'=p_product_key) then raise exception 'synthetic product not found' using errcode='22023'; end if;
  select count(*) into v_count from unnest(coalesce(p_option_ids,'{}'::uuid[])) x;
  if v_count<>(select count(distinct x) from unnest(coalesce(p_option_ids,'{}'::uuid[])) x) then v_errors:=v_errors||jsonb_build_array('duplicate_option'); end if;
  if exists(select 1 from unnest(coalesce(p_option_ids,'{}'::uuid[])) x where not exists(select 1 from ai_eval.records o join ai_eval.records g on g.run_id=o.run_id and g.record_type='option_group' and g.payload->>'key'=o.payload->>'group' where o.run_id=p_run_id and o.id=x and o.record_type='option' and g.payload->>'product'=p_product_key)) then v_errors:=v_errors||jsonb_build_array('option_not_available_for_product'); end if;
  if exists(select 1 from ai_eval.records g where g.run_id=p_run_id and g.record_type='option_group' and g.payload->>'product'=p_product_key and (select count(*) from ai_eval.records o where o.run_id=p_run_id and o.record_type='option' and o.payload->>'group'=g.payload->>'key' and o.id=any(coalesce(p_option_ids,'{}'::uuid[]))) not between (g.payload->>'min')::int and (g.payload->>'max')::int) then v_errors:=v_errors||jsonb_build_array('required_or_cardinality_rule_failed'); end if;
  return jsonb_build_object('valid',v_errors='[]'::jsonb,'errors',v_errors);
end;
$function$;

revoke all on function ai_eval.reset_phase3_2_fixture() from public,anon,authenticated;
revoke all on function ai_eval.create_phase3_2_fixture() from public,anon,authenticated;
grant execute on function ai_eval.reset_phase3_2_fixture() to service_role;
grant execute on function ai_eval.create_phase3_2_fixture() to service_role;
revoke all on function public.admin_assistant_eval_metrics(uuid,uuid,text) from public,anon;
revoke all on function public.admin_assistant_eval_customer_catalog(uuid,uuid) from public,anon;
revoke all on function public.admin_assistant_eval_validate_options(uuid,uuid,text,uuid[]) from public,anon;
grant execute on function public.admin_assistant_eval_metrics(uuid,uuid,text) to authenticated;
grant execute on function public.admin_assistant_eval_customer_catalog(uuid,uuid) to authenticated;
grant execute on function public.admin_assistant_eval_validate_options(uuid,uuid,text,uuid[]) to authenticated;

select ai_eval.create_phase3_2_fixture();
commit;
