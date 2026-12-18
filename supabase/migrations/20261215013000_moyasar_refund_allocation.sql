begin;
set local lock_timeout='2s';
set local statement_timeout='15s';

-- New intents receive an item-level accounting breakdown inside the existing
-- signed checkout snapshot. Existing snapshots remain byte-for-byte intact.
create or replace function payments.currency_minor_digits(p_currency text)
returns smallint language sql immutable set search_path='' as $fn$
 select case upper(p_currency)
   when 'BHD' then 3 when 'IQD' then 3 when 'JOD' then 3 when 'KWD' then 3
   when 'LYD' then 3 when 'OMR' then 3 when 'TND' then 3
   when 'BIF' then 0 when 'CLP' then 0 when 'DJF' then 0 when 'GNF' then 0
   when 'ISK' then 0 when 'JPY' then 0 when 'KMF' then 0 when 'KRW' then 0
   when 'PYG' then 0 when 'RWF' then 0 when 'UGX' then 0 when 'VND' then 0
   when 'VUV' then 0 when 'XAF' then 0 when 'XOF' then 0 when 'XPF' then 0
   else 2 end::smallint
$fn$;
revoke all on function payments.currency_minor_digits(text) from public,anon,authenticated,service_role;

create or replace function payments.to_minor(p_amount numeric,p_currency text)
returns bigint language plpgsql immutable set search_path='' as $fn$
declare digits integer:=payments.currency_minor_digits(p_currency); scale numeric;
begin
 if p_amount is null or p_currency !~ '^[A-Z]{3}$' then
   raise exception 'invalid currency amount' using errcode='22023'; end if;
 scale:=power(10::numeric,digits);
 if p_amount<>round(p_amount,digits) then
   raise exception 'currency amount exceeds minor-unit precision' using errcode='22023'; end if;
 return (p_amount*scale)::bigint;
end $fn$;
revoke all on function payments.to_minor(numeric,text) from public,anon,authenticated,service_role;

create or replace function payments.build_refund_financial_snapshot(p_snapshot jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare
 v_cart_id uuid:=(p_snapshot->>'cart_id')::uuid;
 v_currency text:=upper(p_snapshot->>'currency_code');
 v_digits integer;
 v_discount numeric:=coalesce((p_snapshot->>'discount_total')::numeric,0);
 v_tax numeric:=coalesce((p_snapshot->>'vat_amount')::numeric,0);
 v_delivery numeric:=coalesce((p_snapshot->>'delivery_fee')::numeric,0);
 v_total bigint; v_discount_minor bigint; v_tax_minor bigint; v_delivery_minor bigint;
 v_taxable_delivery boolean:=coalesce((p_snapshot->'pricing_context'->'tax_configuration'->>'delivery_fee_taxable')::boolean,false);
 v_tax_included boolean:=coalesce((p_snapshot->'pricing_context'->'tax_configuration'->>'tax_included')::boolean,false);
 v_coupon_id uuid:=nullif(p_snapshot->>'coupon_id','')::uuid;
 v_weight bigint; v_line_count integer; v_financial_lines jsonb; v_delivery_vat bigint:=0;
 v_paid bigint; v_product_discount bigint; v_coupon bigint;
begin
 if v_cart_id is null or v_currency !~ '^[A-Z]{3}$' or jsonb_typeof(p_snapshot->'lines')<>'array' then
   raise exception 'authoritative checkout line snapshot required' using errcode='23514'; end if;
 v_digits:=payments.currency_minor_digits(v_currency);
 v_total:=payments.to_minor((p_snapshot->>'amount')::numeric,v_currency);
 v_discount_minor:=payments.to_minor(v_discount,v_currency);
 v_tax_minor:=payments.to_minor(v_tax,v_currency);
 v_delivery_minor:=payments.to_minor(v_delivery,v_currency);

 if (select count(*) from orders.cart_items ci where ci.cart_id=v_cart_id)
    <> jsonb_array_length(p_snapshot->'lines') then
   raise exception 'checkout lines changed before refund snapshot' using errcode='23514'; end if;

 with line_base as (
   select ci.id as cart_item_id,ci.product_id,ci.quantity,ci.note,ci.bundle_id,
     ci.unit_price,ci.line_total,
     (select bi.quantity from catalog.bundle_items bi where bi.bundle_id=ci.bundle_id and bi.product_id=ci.product_id) as bundle_component_quantity,
     payments.to_minor(ci.unit_price,v_currency) as unit_price_minor,
     payments.to_minor(ci.line_total,v_currency) as line_total_minor,
     payments.to_minor(coalesce(orders.cart_line_product_discount(ci.id,ci.unit_price,ci.quantity),0),v_currency) as product_discount_minor,
     payments.to_minor(coalesce(a.discount,0),v_currency) as coupon_discount_minor,
     coalesce((select jsonb_agg(jsonb_build_object(
       'option_value_id',cio.option_value_id,'name_ar',cio.option_name_ar,
       'name_en',cio.option_name_en,'price_delta_minor',payments.to_minor(cio.price_delta,v_currency)
     ) order by cio.option_value_id) from orders.cart_item_options cio where cio.cart_item_id=ci.id),'[]'::jsonb) as options,
     coalesce((select jsonb_agg(jsonb_build_object(
       'product_id',bi.product_id,'quantity_per_bundle',bi.quantity,
       'name_ar',bp.name_ar,'name_en',bp.name_en
     ) order by bi.sort_order,bi.product_id)
     from catalog.bundle_items bi join catalog.products bp on bp.id=bi.product_id
       where bi.bundle_id=ci.bundle_id),'[]'::jsonb) as bundle_components
   from orders.cart_items ci
   left join lateral (
     select a.discount from marketing.allocate_coupon_discount(v_coupon_id,v_cart_id,v_discount) a
      where a.cart_item_id=ci.id
   ) a on true
   where ci.cart_id=v_cart_id
 ), weighed as (
   select b.*, greatest(b.line_total_minor-b.coupon_discount_minor,0)::bigint as net_minor,
     sum(greatest(b.line_total_minor-b.coupon_discount_minor,0)) over(order by b.cart_item_id) as cumulative_weight,
     sum(greatest(b.line_total_minor-b.coupon_discount_minor,0)) over() as total_line_weight
   from line_base b
 ), taxable as (
   select w.*, w.total_line_weight+case when v_taxable_delivery then v_delivery_minor else 0 end as total_weight,
     round(v_tax_minor::numeric*w.cumulative_weight/nullif(w.total_line_weight+case when v_taxable_delivery then v_delivery_minor else 0 end,0))::bigint as vat_target
   from weighed w
 ), with_vat as (
   select t.*, (t.vat_target-coalesce(lag(t.vat_target) over(order by t.cart_item_id),0))::bigint as vat_minor
   from taxable t
 ), line_units as (
   select w.*, n.unit_index,
     (round(w.line_total_minor::numeric*n.unit_index/w.quantity)-round(w.line_total_minor::numeric*(n.unit_index-1)/w.quantity))::bigint as unit_line_minor,
     (round(w.product_discount_minor::numeric*n.unit_index/w.quantity)-round(w.product_discount_minor::numeric*(n.unit_index-1)/w.quantity))::bigint as unit_product_discount_minor,
     (round(w.coupon_discount_minor::numeric*n.unit_index/w.quantity)-round(w.coupon_discount_minor::numeric*(n.unit_index-1)/w.quantity))::bigint as unit_coupon_minor,
     (round(w.vat_minor::numeric*n.unit_index/w.quantity)-round(w.vat_minor::numeric*(n.unit_index-1)/w.quantity))::bigint as unit_vat_minor
   from with_vat w cross join lateral generate_series(1,w.quantity) n(unit_index)
 ), line_json as (
   select cart_item_id,product_id,quantity,note,bundle_id,bundle_component_quantity,unit_price_minor,
     line_total_minor,product_discount_minor,coupon_discount_minor,vat_minor,
     (net_minor-coalesce(vat_minor,0)*case when v_tax_included then 1 else 0 end)::bigint as taxable_base_minor,
     (net_minor+coalesce(vat_minor,0)*case when v_tax_included then 0 else 1 end)::bigint as paid_minor,
     options,bundle_components,
     jsonb_agg(jsonb_build_object(
       'unit_index',unit_index,'line_minor',unit_line_minor,
       'product_discount_minor',unit_product_discount_minor,
       'coupon_discount_minor',unit_coupon_minor,'vat_minor',unit_vat_minor,
       'taxable_base_minor',(unit_line_minor-unit_coupon_minor-coalesce(unit_vat_minor,0)*case when v_tax_included then 1 else 0 end),
       'paid_minor',(unit_line_minor-unit_coupon_minor+coalesce(unit_vat_minor,0)*case when v_tax_included then 0 else 1 end)
     ) order by unit_index) as units
   from line_units group by cart_item_id,product_id,quantity,note,bundle_id,bundle_component_quantity,unit_price_minor,
     line_total_minor,product_discount_minor,coupon_discount_minor,vat_minor,net_minor,options,bundle_components
 )
 select count(*)::integer,
   coalesce(sum(product_discount_minor),0)::bigint,
   coalesce(sum(coupon_discount_minor),0)::bigint,
   coalesce(sum(paid_minor),0)::bigint,
   coalesce(jsonb_agg(jsonb_build_object(
     'cart_item_id',cart_item_id,'product_id',product_id,'quantity',quantity,'note',note,
     'bundle_id',bundle_id,'bundle_component_quantity',bundle_component_quantity,
     'unit_price_minor',unit_price_minor,'line_total_minor',line_total_minor,
     'product_discount_minor',product_discount_minor,'coupon_discount_minor',coupon_discount_minor,
     'vat_minor',vat_minor,'taxable_base_minor',taxable_base_minor,'paid_minor',paid_minor,
     'options',options,'bundle_components',bundle_components,'units',units
   ) order by cart_item_id),'[]'::jsonb)
 into v_line_count,v_product_discount,v_coupon,v_paid,v_financial_lines from line_json;

 if v_line_count<>jsonb_array_length(p_snapshot->'lines') or v_coupon<>v_discount_minor or
    v_product_discount<>payments.to_minor((p_snapshot->>'product_discount_total')::numeric,v_currency) then
   raise exception 'checkout discount allocations do not reconcile' using errcode='23514'; end if;
 v_delivery_vat:=case when v_taxable_delivery and (v_paid+v_delivery_minor)>0 then
   v_tax_minor-coalesce((select sum((x->>'vat_minor')::bigint) from jsonb_array_elements(v_financial_lines) x),0)
   else 0 end;
 v_paid:=v_paid+v_delivery_minor+case when v_tax_included then 0 else v_delivery_vat end;
 if v_paid<>v_total then
   raise exception 'item-level refund snapshot does not equal captured amount' using errcode='23514',detail=format('allocated=%s captured=%s',v_paid,v_total); end if;
 return jsonb_build_object(
   'version',1,'currency_code',v_currency,'currency_minor_digits',v_digits,
   'total_minor',v_total,'subtotal_minor',payments.to_minor((p_snapshot->>'subtotal')::numeric,v_currency),
   'product_discount_minor',v_product_discount,'coupon_discount_minor',v_coupon,
   'delivery_minor',v_delivery_minor,'delivery_vat_minor',v_delivery_vat,
   'vat_minor',v_tax_minor,'tax_included',v_tax_included,
   'tax_rate',p_snapshot->'pricing_context'->'tax_configuration'->>'tax_rate',
   'tax_configuration_version',p_snapshot->'pricing_context'->'tax_configuration'->>'tax_configuration_version',
   'rounding_adjustment_minor',v_total-(coalesce((select sum((x->>'paid_minor')::bigint) from jsonb_array_elements(v_financial_lines) x),0)+v_delivery_minor+case when v_tax_included then 0 else v_delivery_vat end),
   'coupon_id',v_coupon_id,'lines',v_financial_lines,
   'delivery',jsonb_build_object('amount_minor',v_delivery_minor,'vat_minor',v_delivery_vat,
      'paid_minor',v_delivery_minor+case when v_tax_included then 0 else v_delivery_vat end,
      'taxable',v_taxable_delivery)
 );
end $fn$;
revoke all on function payments.build_refund_financial_snapshot(jsonb) from public,anon,authenticated,service_role;

create or replace function payments.attach_refund_financial_snapshot()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 if new.checkout_snapshot is null or new.checkout_snapshot ? 'refund_financials' then return new; end if;
 new.checkout_snapshot:=new.checkout_snapshot||jsonb_build_object(
   'refund_financials',payments.build_refund_financial_snapshot(new.checkout_snapshot));
 new.checkout_snapshot_sha256:=encode(extensions.digest(convert_to(new.checkout_snapshot::text,'UTF8'),'sha256'),'hex');
 return new;
end $fn$;
revoke all on function payments.attach_refund_financial_snapshot() from public,anon,authenticated,service_role;
drop trigger if exists tr_aa_moyasar_refund_snapshot on public.moyasar_checkout_intents;
create trigger tr_aa_moyasar_refund_snapshot before insert on public.moyasar_checkout_intents
for each row execute function payments.attach_refund_financial_snapshot();

create table payments.moyasar_order_refund_snapshots (
 order_id uuid primary key references orders.orders(id) on delete restrict,
 transaction_id uuid not null unique references payments.payment_transactions(id) on delete restrict,
 version integer not null check(version=1), currency_code text not null check(currency_code~'^[A-Z]{3}$'),
 snapshot jsonb not null check(jsonb_typeof(snapshot)='object'),
 sha256 text not null check(sha256~'^[0-9a-f]{64}$'),
 captured_at timestamptz not null default clock_timestamp()
);
alter table payments.moyasar_order_refund_snapshots enable row level security;
revoke all on payments.moyasar_order_refund_snapshots from public,anon,authenticated,service_role;

create or replace function payments.guard_refund_snapshot_immutable()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 if tg_op<>'INSERT' then raise exception 'financial refund snapshots are immutable' using errcode='55000'; end if;
 if new.sha256 is distinct from encode(extensions.digest(convert_to(new.snapshot::text,'UTF8'),'sha256'),'hex') then
   raise exception 'refund snapshot fingerprint mismatch' using errcode='23514'; end if;
 return new;
end $fn$;
revoke all on function payments.guard_refund_snapshot_immutable() from public,anon,authenticated,service_role;
create trigger tr_refund_snapshot_immutable before update or delete on payments.moyasar_order_refund_snapshots
for each row execute function payments.guard_refund_snapshot_immutable();

create or replace function payments.capture_moyasar_refund_snapshot()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_payment_id uuid; v_intent public.moyasar_checkout_intents%rowtype; v_financial jsonb;
        v_line jsonb; v_item orders.order_items%rowtype; v_opts uuid[]; v_ids uuid[]; v_count integer;
        v_lines jsonb:='[]'::jsonb; v_doc jsonb; v_order orders.orders%rowtype;
begin
 if new.provider<>'moyasar' or new.order_id is null then return new; end if;
 begin v_payment_id:=new.provider_reference::uuid; exception when invalid_text_representation then return new; end;
 select * into v_intent from public.moyasar_checkout_intents where payment_id=v_payment_id;
 if not found or v_intent.checkout_snapshot is null then return new; end if;
 v_financial:=v_intent.checkout_snapshot->'refund_financials';
 if v_financial is null then return new; end if;
 select * into strict v_order from orders.orders where id=new.order_id;
 if v_financial->>'currency_code' is distinct from v_order.currency_code or
    (v_financial->>'total_minor')::bigint<>payments.to_minor(new.amount,new.currency_code) then
   raise exception 'refund financial snapshot does not bind to paid order' using errcode='23514'; end if;
 for v_line in select value from jsonb_array_elements(v_financial->'lines') loop
   select coalesce(array_agg((o->>'option_value_id')::uuid order by (o->>'option_value_id')::uuid),'{}'::uuid[])
     into v_ids from jsonb_array_elements(coalesce(v_line->'options','[]'::jsonb)) o;
   select count(*)::integer,(array_agg(oi.id))[1] into v_count,v_item.id
   from orders.order_items oi
   where oi.order_id=new.order_id and oi.product_id=(v_line->>'product_id')::uuid
     and oi.quantity=(v_line->>'quantity')::integer and oi.note=coalesce(v_line->>'note','')
     and oi.bundle_id is not distinct from nullif(v_line->>'bundle_id','')::uuid
     and not (oi.id=any(coalesce((select array_agg((x->>'order_item_id')::uuid) from jsonb_array_elements(v_lines) x),'{}'::uuid[])))
     and coalesce((select array_agg(oio.option_value_id order by oio.option_value_id)
       from orders.order_item_options oio where oio.order_item_id=oi.id),'{}'::uuid[])=v_ids;
   if v_count<>1 then raise exception 'could not bind a unique paid order item to refund snapshot' using errcode='23514'; end if;
   update orders.order_items set source_cart_item_id=(v_line->>'cart_item_id')::uuid where id=v_item.id;
   v_lines:=v_lines||jsonb_build_array(v_line||jsonb_build_object('order_item_id',v_item.id));
 end loop;
 if jsonb_array_length(v_lines)<>(select count(*) from orders.order_items where order_id=new.order_id) then
   raise exception 'refund snapshot does not cover all paid order items' using errcode='23514'; end if;
 v_doc:=v_financial||jsonb_build_object('lines',v_lines,'order_id',new.order_id,
   'transaction_id',new.id,'customer_id',v_order.user_id,'branch_id',v_order.branch_id,
   'points_earned',v_order.loyalty_points_earned,'points_redeemed',v_order.loyalty_points_redeemed,
   'order_discount_minor',payments.to_minor(v_order.discount_total,v_order.currency_code),
   'final_paid_minor',payments.to_minor(v_order.grand_total,v_order.currency_code));
 insert into payments.moyasar_order_refund_snapshots(order_id,transaction_id,version,currency_code,snapshot,sha256)
 values(new.order_id,new.id,1,v_order.currency_code,v_doc,encode(extensions.digest(convert_to(v_doc::text,'UTF8'),'sha256'),'hex'));
 return new;
end $fn$;
revoke all on function payments.capture_moyasar_refund_snapshot() from public,anon,authenticated,service_role;
create trigger tr_capture_moyasar_refund_snapshot after insert on payments.payment_transactions
for each row execute function payments.capture_moyasar_refund_snapshot();

-- Absence of a row is an explicit, fail-closed unconfigured allocation policy.
create table payments.refund_allocation_policies (
 branch_id uuid primary key references core.branches(id) on delete restrict,
 version bigint not null default 1 check(version>0),
 enabled boolean not null default false,
 allow_full boolean not null,
 allow_partial boolean not null,
 allow_product_level boolean not null,
 allow_quantity boolean not null,
 bundle_mode text not null check(bundle_mode='whole_bundle'),
 discount_treatment text not null check(discount_treatment='refund_actual_paid'),
 coupon_treatment text not null check(coupon_treatment='refund_as_paid'),
 delivery_refundable boolean not null,
 vat_treatment text not null check(vat_treatment='snapshot_exact'),
 loyalty_earned_treatment text not null check(loyalty_earned_treatment in ('reverse_proportionally','retain')),
 loyalty_redeemed_treatment text not null check(loyalty_redeemed_treatment in ('restore_proportionally','retain')),
 inventory_restoration text not null check(inventory_restoration in ('after_return_confirmation','no_restock')),
 maximum_minor bigint check(maximum_minor is null or maximum_minor>0),
 approval_minor bigint not null check(approval_minor>=0),
 required_reason boolean not null default true check(required_reason),
 updated_by uuid not null references auth.users(id) on delete restrict,
 updated_at timestamptz not null default clock_timestamp()
);
alter table payments.refund_allocation_policies enable row level security;
revoke all on payments.refund_allocation_policies from public,anon,authenticated,service_role;

create table payments.refund_allocation_plans (
 review_id uuid primary key references payments.refund_reviews(id) on delete restrict,
 request_key uuid not null unique,
 order_id uuid not null references orders.orders(id) on delete restrict,
 transaction_id uuid not null references payments.payment_transactions(id) on delete restrict,
 snapshot_sha256 text not null check(snapshot_sha256~'^[0-9a-f]{64}$'),
 policy_version bigint not null check(policy_version>0),
 policy_snapshot jsonb not null check(jsonb_typeof(policy_snapshot)='object'),
 request_fingerprint text not null check(request_fingerprint~'^[0-9a-f]{64}$'),
 amount_minor bigint not null check(amount_minor>0),
 include_delivery boolean not null,
 allocations jsonb not null check(jsonb_typeof(allocations)='array'),
 refund_id uuid unique references payments.payment_refunds(id) on delete restrict,
 created_at timestamptz not null default clock_timestamp()
);
create index ix_refund_allocation_plans_order on payments.refund_allocation_plans(order_id,created_at desc);
alter table payments.refund_allocation_plans enable row level security;
revoke all on payments.refund_allocation_plans from public,anon,authenticated,service_role;

create table payments.refund_allocation_units (
 id bigint generated always as identity primary key,
 review_id uuid not null references payments.refund_allocation_plans(review_id) on delete restrict
   deferrable initially deferred,
 order_id uuid not null references orders.orders(id) on delete restrict,
 order_item_id uuid references orders.order_items(id) on delete restrict,
 component text not null check(component in ('product','delivery')),
 unit_index integer not null check(unit_index>=0),
 charged_minor bigint not null check(charged_minor>=0),
 allocation jsonb not null check(jsonb_typeof(allocation)='object'),
 return_confirmed boolean not null default false,
 state text not null default 'reserved' check(state in ('reserved','pending','unknown','succeeded','released')),
 refund_id uuid references payments.payment_refunds(id) on delete restrict,
 created_at timestamptz not null default clock_timestamp(),
 check((component='product' and order_item_id is not null and unit_index>0)
    or (component='delivery' and order_item_id is null and unit_index=0))
);
create unique index uq_refund_unit_active on payments.refund_allocation_units(order_item_id,unit_index)
 where component='product' and state in ('reserved','pending','unknown','succeeded');
create unique index uq_refund_delivery_active on payments.refund_allocation_units(order_id)
 where component='delivery' and state in ('reserved','pending','unknown','succeeded');
create index ix_refund_allocation_units_review on payments.refund_allocation_units(review_id,state);
alter table payments.refund_allocation_units enable row level security;
revoke all on payments.refund_allocation_units from public,anon,authenticated,service_role;

create table payments.refund_allocation_inventory_effects (
 allocation_unit_id bigint primary key references payments.refund_allocation_units(id) on delete restrict,
 refund_id uuid not null references payments.payment_refunds(id) on delete restrict,
 order_id uuid not null references orders.orders(id) on delete restrict,
 product_id uuid references catalog.products(id) on delete restrict,
 state text not null check(state in ('applied','not_confirmed','not_tracked','not_required')),
 movement_id bigint references inventory.stock_movements(id) on delete restrict,
 recorded_at timestamptz not null default clock_timestamp()
);
alter table payments.refund_allocation_inventory_effects enable row level security;
revoke all on payments.refund_allocation_inventory_effects from public,anon,authenticated,service_role;

create table payments.refund_allocation_loyalty_effects (
 refund_id uuid primary key references payments.payment_refunds(id) on delete restrict,
 order_id uuid not null references orders.orders(id) on delete restrict,
 user_id uuid references auth.users(id) on delete restrict,
 earned_points_delta integer not null default 0,
 redeemed_points_delta integer not null default 0,
 earned_state text not null check(earned_state in ('retained','pending','applied','review_required')),
 redeemed_state text not null check(redeemed_state in ('retained','pending','applied','review_required')),
 last_sqlstate text,
 recorded_at timestamptz not null default clock_timestamp(),
 updated_at timestamptz not null default clock_timestamp()
);
alter table payments.refund_allocation_loyalty_effects enable row level security;
revoke all on payments.refund_allocation_loyalty_effects from public,anon,authenticated,service_role;

create table payments.refund_allocation_effects (
 refund_id uuid primary key references payments.payment_refunds(id) on delete restrict,
 review_id uuid not null references payments.refund_reviews(id) on delete restrict,
 order_id uuid not null references orders.orders(id) on delete restrict,
 policy_version bigint not null,
 status text not null check(status in ('pending','complete','review_required','legacy_handled')),
 updated_at timestamptz not null default clock_timestamp()
);
alter table payments.refund_allocation_effects enable row level security;
revoke all on payments.refund_allocation_effects from public,anon,authenticated,service_role;

create table payments.refund_allocation_audit (
 id bigint generated always as identity primary key,
 review_id uuid not null references payments.refund_allocation_plans(review_id) on delete restrict,
 action text not null check(action in ('policy_updated','previewed','requested','approved','rejected','provider_pending','provider_unknown','provider_failed','provider_succeeded','effects_applied','effects_review_required','legacy_manual_review')),
 actor_id uuid references auth.users(id) on delete restrict,
 amount_minor bigint,
 policy_version bigint,
 detail jsonb not null default '{}'::jsonb,
 recorded_at timestamptz not null default clock_timestamp()
);
alter table payments.refund_allocation_audit enable row level security;
revoke all on payments.refund_allocation_audit from public,anon,authenticated,service_role;

-- A completed provider refund gets one immutable line-level adjustment per
-- reserved unit. Existing payment/refund aggregates remain the sole gross
-- refund totals, so reports can join these details without double counting.
create table payments.refund_financial_adjustments (
 id bigint generated always as identity primary key,
 refund_id uuid not null references payments.payment_refunds(id) on delete restrict,
 review_id uuid not null references payments.refund_reviews(id) on delete restrict,
 allocation_unit_id bigint not null references payments.refund_allocation_units(id) on delete restrict,
 order_id uuid not null references orders.orders(id) on delete restrict,
 currency_code text not null check(currency_code~'^[A-Z]{3}$'),
 amount_minor bigint not null check(amount_minor>=0),
 product_discount_minor bigint not null default 0,
 coupon_discount_minor bigint not null default 0,
 vat_minor bigint not null default 0,
 taxable_base_minor bigint not null default 0,
 allocation jsonb not null check(jsonb_typeof(allocation)='object'),
 recorded_at timestamptz not null default clock_timestamp(),
 unique(refund_id,allocation_unit_id)
);
alter table payments.refund_financial_adjustments enable row level security;
revoke all on payments.refund_financial_adjustments from public,anon,authenticated,service_role;
create or replace function payments.guard_refund_financial_adjustment()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin raise exception 'refund financial adjustments are immutable' using errcode='55000'; end $fn$;
revoke all on function payments.guard_refund_financial_adjustment() from public,anon,authenticated,service_role;
create trigger tr_refund_financial_adjustment_immutable before update or delete on payments.refund_financial_adjustments
for each row execute function payments.guard_refund_financial_adjustment();

create or replace function payments.sync_refund_allocation_review()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_plan payments.refund_allocation_plans%rowtype;
begin
 select * into v_plan from payments.refund_allocation_plans where review_id=new.id for update;
 if not found then return new; end if;
 if new.decision='rejected' and old.decision is distinct from new.decision then
   update payments.refund_allocation_units set state='released'
    where review_id=new.id and state='reserved';
   insert into payments.refund_allocation_audit(review_id,action,actor_id,amount_minor,policy_version,detail)
   values(new.id,'rejected',new.decided_by,v_plan.amount_minor,v_plan.policy_version,'{}'::jsonb);
 elsif new.refund_id is not null and old.refund_id is distinct from new.refund_id then
   update payments.refund_allocation_plans set refund_id=new.refund_id where review_id=new.id;
   update payments.refund_allocation_units set refund_id=new.refund_id,state='pending'
    where review_id=new.id and state='reserved';
 end if;
 if new.decision='approved' and old.decision is distinct from new.decision then
   insert into payments.refund_allocation_audit(review_id,action,actor_id,amount_minor,policy_version,detail)
   values(new.id,'approved',new.decided_by,v_plan.amount_minor,v_plan.policy_version,'{}'::jsonb);
 end if;
 return new;
end $fn$;
revoke all on function payments.sync_refund_allocation_review() from public,anon,authenticated,service_role;
create trigger tr_sync_refund_allocation_review after update of decision,refund_id on payments.refund_reviews
for each row execute function payments.sync_refund_allocation_review();

create or replace function payments.sync_refund_allocation_result()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_plan payments.refund_allocation_plans%rowtype; v_review payments.refund_reviews%rowtype;
        v_currency text; v_action text;
begin
 if new.status is not distinct from old.status then return new; end if;
 select p.* into v_plan from payments.refund_allocation_plans p
  join payments.refund_reviews r on r.id=p.review_id where r.refund_id=new.id for update of p;
 if not found then return new; end if;
 select * into v_review from payments.refund_reviews where id=v_plan.review_id;
 select currency_code into v_currency from payments.payment_transactions where id=v_plan.transaction_id;
 if new.status='succeeded' then
   update payments.refund_allocation_units set state='succeeded',refund_id=new.id
    where review_id=v_plan.review_id and state in ('pending','unknown','reserved');
   insert into payments.refund_financial_adjustments(refund_id,review_id,allocation_unit_id,order_id,
      currency_code,amount_minor,product_discount_minor,coupon_discount_minor,vat_minor,taxable_base_minor,allocation)
   select new.id,u.review_id,u.id,u.order_id,v_currency,u.charged_minor,
      coalesce((u.allocation->>'product_discount_minor')::bigint,0),
      coalesce((u.allocation->>'coupon_discount_minor')::bigint,0),
      coalesce((u.allocation->>'vat_minor')::bigint,0),
      coalesce((u.allocation->>'taxable_base_minor')::bigint,0),u.allocation
    from payments.refund_allocation_units u where u.review_id=v_plan.review_id
   on conflict(refund_id,allocation_unit_id) do nothing;
   v_action:='provider_succeeded';
 elsif new.status='unknown' then
   update payments.refund_allocation_units set state='unknown',refund_id=new.id
    where review_id=v_plan.review_id and state in ('pending','reserved','unknown');
   v_action:='provider_unknown';
 elsif new.status='failed' then
   update payments.refund_allocation_units set state='released',refund_id=null
    where review_id=v_plan.review_id and state in ('pending','reserved');
   v_action:='provider_failed';
 else
   update payments.refund_allocation_units set state='pending',refund_id=new.id
    where review_id=v_plan.review_id and state in ('reserved','pending','unknown');
   v_action:='provider_pending';
 end if;
 insert into payments.refund_allocation_audit(review_id,action,actor_id,amount_minor,policy_version,detail)
 values(v_plan.review_id,v_action,new.requested_by,v_plan.amount_minor,v_plan.policy_version,
   jsonb_build_object('refund_id',new.id,'status',new.status));
 return new;
end $fn$;
revoke all on function payments.sync_refund_allocation_result() from public,anon,authenticated,service_role;
create trigger tr_sync_refund_allocation_result after insert or update of status on payments.payment_refunds
for each row execute function payments.sync_refund_allocation_result();

-- A later full cancellation restores only the stock that has not already been
-- returned under a successful item refund.
create or replace function orders.cancel_order(p_order_id uuid,p_reason text default null)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare v_order orders.orders%rowtype; v_uid uuid:=auth.uid(); v_line record; v_quantity integer;
begin
 select * into v_order from orders.orders where id=p_order_id for update;
 if not found then raise exception 'order % not found',p_order_id using errcode='P0002'; end if;
 if v_order.user_id<>v_uid and not identity.has_permission('orders.cancel') then
   raise exception 'not permitted to cancel this order' using errcode='42501'; end if;
 if v_order.status in ('completed','cancelled') then
   raise exception 'order is already %',v_order.status using errcode='23514'; end if;
 if not exists(select from orders.status_transitions t where t.from_status=v_order.status
      and t.to_status='cancelled' and t.is_allowed) then
   raise exception 'an order in status % can no longer be cancelled',v_order.status using errcode='23514'; end if;
 if v_order.payment_status in ('paid','authorized') then
   raise exception 'this order was paid: it has to be refunded before it can be cancelled' using errcode='23514'; end if;
 update orders.orders set status='cancelled',cancelled_at=now(),cancel_reason=p_reason where id=p_order_id;
 for v_line in
   select sm.product_id,sum(sm.quantity_delta)::integer as quantity
    from inventory.stock_movements sm
    where sm.reference_type='order' and sm.reference_id=p_order_id
      and sm.reason in ('sale','return')
    group by sm.product_id
 loop
   if v_line.quantity>0 then
     raise exception 'returned stock exceeds recorded sale for product %',v_line.product_id using errcode='23514';
   end if;
   v_quantity:=-v_line.quantity;
   if v_quantity=0 then continue; end if;
   update inventory.branch_stock set quantity_on_hand=quantity_on_hand+v_quantity,updated_at=now()
    where branch_id=v_order.branch_id and product_id=v_line.product_id
      and variant_key='00000000-0000-0000-0000-000000000000'::uuid;
   if not found then continue; end if;
   insert into inventory.stock_movements(branch_id,product_id,variant_key,quantity_delta,reason,
     reference_type,reference_id,actor_user_id,note)
   values(v_order.branch_id,v_line.product_id,'00000000-0000-0000-0000-000000000000'::uuid,
     v_quantity,'cancellation','order',p_order_id,v_uid,p_reason)
   on conflict do nothing;
 end loop;
 if v_order.loyalty_points_earned>0 then
   perform loyalty.apply_points(v_order.user_id,-v_order.loyalty_points_earned,
     'refund','order',p_order_id,'points reversed on cancellation');
 end if;
 insert into orders.order_status_history(order_id,from_status,to_status,changed_by,note)
 values(p_order_id,v_order.status,'cancelled',v_uid,p_reason);
 return true;
end $fn$;
revoke all on function orders.cancel_order(uuid,text) from public,anon;
grant execute on function orders.cancel_order(uuid,text) to authenticated,service_role;

create or replace function public.admin_apply_moyasar_refund_effects(p_refund_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare r payments.payment_refunds%rowtype; rv payments.refund_reviews%rowtype;
        pl payments.refund_allocation_plans%rowtype; o orders.orders%rowtype;
        t payments.payment_transactions%rowtype; s payments.moyasar_order_refund_snapshots%rowtype;
        e payments.refund_allocation_effects%rowtype; le payments.refund_allocation_loyalty_effects%rowtype;
        u payments.refund_allocation_units%rowtype; prod uuid; sold integer; returned integer;
        movement bigint; total_minor bigint; cumulative_minor bigint; earned_target integer; redeemed_target integer;
        earned_before integer; redeemed_before integer; earned_delta integer; redeemed_delta integer;
        v_earned_state text; v_redeemed_state text; inventory_pending boolean; status_value text;
begin
 if auth.uid() is null or identity.is_staff() is not true then
   raise exception 'staff authentication required' using errcode='42501'; end if;
 select * into r from payments.payment_refunds where id=p_refund_id for update;
 if not found or r.status<>'succeeded' then raise exception 'confirmed successful refund required' using errcode='23514'; end if;
 select * into t from payments.payment_transactions where id=r.payment_transaction_id for update;
 select * into rv from payments.refund_reviews where refund_id=p_refund_id;
 if not found then return jsonb_build_object('status','legacy_no_allocation'); end if;
 select * into o from orders.orders where id=r.order_id;
 if identity.can_manage_branch(o.branch_id) is not true or
    (identity.has_permission('payments.refund.approve') is not true and
     identity.has_permission('orders.cancel') is not true) then
   raise exception 'refund effects access denied' using errcode='42501'; end if;
 select * into pl from payments.refund_allocation_plans where review_id=rv.id for update;
 if not found then return jsonb_build_object('status','legacy_no_allocation'); end if;
 -- Allocation-backed refunds always use their captured per-unit policy, even
 -- when this refund consumes the final remaining minor units and is_full is
 -- true. Legacy refunds returned above because they have no allocation plan.
 select * into t from payments.payment_transactions where id=r.payment_transaction_id for update;
 insert into payments.refund_allocation_effects(refund_id,review_id,order_id,policy_version,status)
 values(p_refund_id,rv.id,o.id,pl.policy_version,'pending') on conflict(refund_id) do nothing;
 select * into e from payments.refund_allocation_effects where refund_id=p_refund_id for update;
 if e.status='complete' then return jsonb_build_object('status','complete','reused',true); end if;

 for u in select * from payments.refund_allocation_units where review_id=rv.id and component='product' order by id for update loop
   if exists(select from payments.refund_allocation_inventory_effects where allocation_unit_id=u.id) then continue; end if;
   select product_id into prod from orders.order_items where id=u.order_item_id;
   if pl.policy_snapshot->>'inventory_restoration'<>'after_return_confirmation' then
     insert into payments.refund_allocation_inventory_effects(allocation_unit_id,refund_id,order_id,product_id,state)
     values(u.id,p_refund_id,o.id,prod,'not_required');
     continue;
   elsif prod is null or u.return_confirmed is not true then
     insert into payments.refund_allocation_inventory_effects(allocation_unit_id,refund_id,order_id,product_id,state)
     values(u.id,p_refund_id,o.id,prod,
       case when prod is null then 'not_tracked' else 'not_confirmed' end);
     continue;
   end if;
   perform 1 from inventory.branch_stock where branch_id=o.branch_id and product_id=prod
     and variant_key='00000000-0000-0000-0000-000000000000'::uuid for update;
   if not found then
     insert into payments.refund_allocation_inventory_effects(allocation_unit_id,refund_id,order_id,product_id,state)
     values(u.id,p_refund_id,o.id,prod,'not_tracked'); continue;
   end if;
   select coalesce(-sum(quantity_delta),0)::integer into sold from inventory.stock_movements
     where reference_type='order' and reference_id=o.id and product_id=prod and reason='sale';
   select coalesce(sum(quantity_delta),0)::integer into returned from inventory.stock_movements
     where reference_type='order' and reference_id=o.id and product_id=prod and reason='return';
   if sold<=returned then
     insert into payments.refund_allocation_inventory_effects(allocation_unit_id,refund_id,order_id,product_id,state)
     values(u.id,p_refund_id,o.id,prod,'not_tracked'); continue;
   end if;
   update inventory.branch_stock set quantity_on_hand=quantity_on_hand+1,updated_at=clock_timestamp()
    where branch_id=o.branch_id and product_id=prod and variant_key='00000000-0000-0000-0000-000000000000'::uuid;
   insert into inventory.stock_movements(branch_id,product_id,variant_key,quantity_delta,reason,
    reference_type,reference_id,actor_user_id,note)
   values(o.branch_id,prod,'00000000-0000-0000-0000-000000000000'::uuid,1,'return','order',o.id,auth.uid(),
    'Moyasar refund '||p_refund_id::text) returning id into movement;
   insert into payments.refund_allocation_inventory_effects(allocation_unit_id,refund_id,order_id,product_id,state,movement_id)
   values(u.id,p_refund_id,o.id,prod,'applied',movement);
 end loop;

 select * into s from payments.moyasar_order_refund_snapshots where order_id=o.id;
 total_minor:=payments.to_minor(t.amount,t.currency_code);
 cumulative_minor:=least(total_minor,rv.prior_minor+payments.to_minor(r.confirmed_amount,r.currency_code));
 earned_target:=round(coalesce((s.snapshot->>'points_earned')::numeric,0)*cumulative_minor/nullif(total_minor,0))::integer;
 redeemed_target:=round(coalesce((s.snapshot->>'points_redeemed')::numeric,0)*cumulative_minor/nullif(total_minor,0))::integer;
 select coalesce(sum(-earned_points_delta) filter(where earned_state='applied'),0)::integer,
        coalesce(sum(redeemed_points_delta) filter(where redeemed_state='applied'),0)::integer
   into earned_before,redeemed_before from payments.refund_allocation_loyalty_effects where order_id=o.id;
 earned_delta:=case when pl.policy_snapshot->>'loyalty_earned_treatment'='reverse_proportionally'
   then -(earned_target-earned_before) else 0 end;
 redeemed_delta:=case when pl.policy_snapshot->>'loyalty_redeemed_treatment'='restore_proportionally'
   then redeemed_target-redeemed_before else 0 end;
 insert into payments.refund_allocation_loyalty_effects(refund_id,order_id,user_id,earned_points_delta,
   redeemed_points_delta,earned_state,redeemed_state)
 values(p_refund_id,o.id,o.user_id,earned_delta,redeemed_delta,
   case when earned_delta=0 then 'retained' else 'pending' end,
   case when redeemed_delta=0 then 'retained' else 'pending' end)
 on conflict(refund_id) do nothing;
 select * into le from payments.refund_allocation_loyalty_effects where refund_id=p_refund_id for update;
 v_earned_state:=le.earned_state; v_redeemed_state:=le.redeemed_state;
 if v_earned_state in ('pending','review_required') then
   begin
     perform loyalty.apply_points(o.user_id,le.earned_points_delta,'refund','order',o.id,'Moyasar earned points refund');
     v_earned_state:='applied';
   exception when others then
     v_earned_state:='review_required';
     update payments.refund_allocation_loyalty_effects set last_sqlstate=sqlstate,updated_at=clock_timestamp() where refund_id=p_refund_id;
   end;
   update payments.refund_allocation_loyalty_effects set earned_state=v_earned_state,updated_at=clock_timestamp() where refund_id=p_refund_id;
 end if;
 if v_redeemed_state in ('pending','review_required') then
   begin
     perform loyalty.apply_points(o.user_id,le.redeemed_points_delta,'refund','order',o.id,'Moyasar redeemed points restoration');
     v_redeemed_state:='applied';
   exception when others then
     v_redeemed_state:='review_required';
     update payments.refund_allocation_loyalty_effects set last_sqlstate=sqlstate,updated_at=clock_timestamp() where refund_id=p_refund_id;
   end;
   update payments.refund_allocation_loyalty_effects set redeemed_state=v_redeemed_state,updated_at=clock_timestamp() where refund_id=p_refund_id;
 end if;
 inventory_pending:=exists(select from payments.refund_allocation_units alloc_unit
   where alloc_unit.review_id=rv.id and alloc_unit.component='product'
   and not exists(select from payments.refund_allocation_inventory_effects i
     where i.allocation_unit_id=alloc_unit.id));
 status_value:=case when v_earned_state='review_required' or v_redeemed_state='review_required' then 'review_required'
   when inventory_pending then 'pending' else 'complete' end;
 update payments.refund_allocation_effects set status=status_value,updated_at=clock_timestamp() where refund_id=p_refund_id;
 insert into payments.refund_allocation_audit(review_id,action,actor_id,amount_minor,policy_version,detail)
 values(rv.id,case when status_value='review_required' then 'effects_review_required' else 'effects_applied' end,
   auth.uid(),pl.amount_minor,pl.policy_version,jsonb_build_object(
   'refund_id',p_refund_id,'effects_state',status_value,'earned_points_delta',le.earned_points_delta,
   'redeemed_points_delta',le.redeemed_points_delta));
 return jsonb_build_object('status',status_value,'earned_points_state',v_earned_state,
   'redeemed_points_state',v_redeemed_state,'reused',false);
end $fn$;
revoke all on function public.admin_apply_moyasar_refund_effects(uuid) from public,anon;
grant execute on function public.admin_apply_moyasar_refund_effects(uuid) to authenticated;

create or replace function payments.deny_refund_allocation_audit_mutation()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin raise exception 'refund allocation audit is append-only' using errcode='55000'; end $fn$;
revoke all on function payments.deny_refund_allocation_audit_mutation() from public,anon,authenticated,service_role;
create trigger tr_refund_allocation_audit_append_only before update or delete on payments.refund_allocation_audit
for each row execute function payments.deny_refund_allocation_audit_mutation();

create or replace function public.admin_refund_allocation_policy(p_branch uuid,p_policy jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare current_policy payments.refund_allocation_policies%rowtype; expected_version bigint;
begin
 if identity.is_staff() is not true or identity.can_manage_branch(p_branch) is not true or
   (identity.manages_all_branches() is not true and identity.has_permission('payments.refund.configure') is not true) then
   raise exception 'refund allocation policy access denied' using errcode='42501'; end if;
 select * into current_policy from payments.refund_allocation_policies where branch_id=p_branch for update;
 if p_policy is not null then
   if jsonb_typeof(p_policy)<>'object' then raise exception 'policy object required' using errcode='22023'; end if;
   expected_version:=coalesce((p_policy->>'version')::bigint,0);
   if expected_version<>coalesce(current_policy.version,0) then raise exception 'reload refund allocation policy' using errcode='PT409'; end if;
   if jsonb_typeof(p_policy->'enabled')<>'boolean' or jsonb_typeof(p_policy->'allow_full')<>'boolean' or
     jsonb_typeof(p_policy->'allow_partial')<>'boolean' or jsonb_typeof(p_policy->'allow_product_level')<>'boolean' or
     jsonb_typeof(p_policy->'allow_quantity')<>'boolean' or jsonb_typeof(p_policy->'delivery_refundable')<>'boolean' or
     p_policy->>'bundle_mode'<>'whole_bundle' or
     p_policy->>'discount_treatment'<>'refund_actual_paid' or p_policy->>'coupon_treatment'<>'refund_as_paid' or
     p_policy->>'vat_treatment'<>'snapshot_exact' or
     p_policy->>'loyalty_earned_treatment' not in ('reverse_proportionally','retain') or
     p_policy->>'loyalty_redeemed_treatment' not in ('restore_proportionally','retain') or
     p_policy->>'inventory_restoration' not in ('after_return_confirmation','no_restock') or
     coalesce((p_policy->>'required_reason')::boolean,false) is not true or
     nullif(p_policy->>'approval_minor','') is null then
     raise exception 'complete explicit refund allocation policy required' using errcode='22023'; end if;
   insert into payments.refund_allocation_policies as p(
     branch_id,version,enabled,allow_full,allow_partial,allow_product_level,allow_quantity,bundle_mode,
     discount_treatment,coupon_treatment,delivery_refundable,vat_treatment,loyalty_earned_treatment,
     loyalty_redeemed_treatment,inventory_restoration,maximum_minor,approval_minor,required_reason,updated_by)
   values(p_branch,1,(p_policy->>'enabled')::boolean,(p_policy->>'allow_full')::boolean,
     (p_policy->>'allow_partial')::boolean,(p_policy->>'allow_product_level')::boolean,
     (p_policy->>'allow_quantity')::boolean,p_policy->>'bundle_mode',p_policy->>'discount_treatment',
     p_policy->>'coupon_treatment',(p_policy->>'delivery_refundable')::boolean,p_policy->>'vat_treatment',
     p_policy->>'loyalty_earned_treatment',p_policy->>'loyalty_redeemed_treatment',
     p_policy->>'inventory_restoration',nullif(p_policy->>'maximum_minor','')::bigint,
     (p_policy->>'approval_minor')::bigint,true,auth.uid())
   on conflict(branch_id) do update set version=p.version+1,enabled=excluded.enabled,
     allow_full=excluded.allow_full,allow_partial=excluded.allow_partial,
     allow_product_level=excluded.allow_product_level,allow_quantity=excluded.allow_quantity,
     bundle_mode=excluded.bundle_mode,discount_treatment=excluded.discount_treatment,
     coupon_treatment=excluded.coupon_treatment,delivery_refundable=excluded.delivery_refundable,
     vat_treatment=excluded.vat_treatment,loyalty_earned_treatment=excluded.loyalty_earned_treatment,
     loyalty_redeemed_treatment=excluded.loyalty_redeemed_treatment,
     inventory_restoration=excluded.inventory_restoration,maximum_minor=excluded.maximum_minor,
     approval_minor=excluded.approval_minor,updated_by=excluded.updated_by,updated_at=clock_timestamp()
     where p.version=expected_version returning * into current_policy;
   if not found then raise exception 'reload refund allocation policy' using errcode='PT409'; end if;
   perform identity.audit('payments.refund_allocation_policy_updated','branch',p_branch,null,
     jsonb_build_object('version',current_policy.version,'policy',to_jsonb(current_policy)-'branch_id'-'updated_by'),p_branch);
 end if;
 if current_policy.branch_id is null then return jsonb_build_object('configured',false,'version',0,'enabled',false); end if;
 return jsonb_build_object('configured',true,'version',current_policy.version,'enabled',current_policy.enabled,
   'allow_full',current_policy.allow_full,'allow_partial',current_policy.allow_partial,
   'allow_product_level',current_policy.allow_product_level,'allow_quantity',current_policy.allow_quantity,
   'bundle_mode',current_policy.bundle_mode,'discount_treatment',current_policy.discount_treatment,
   'coupon_treatment',current_policy.coupon_treatment,'delivery_refundable',current_policy.delivery_refundable,
   'vat_treatment',current_policy.vat_treatment,'loyalty_earned_treatment',current_policy.loyalty_earned_treatment,
   'loyalty_redeemed_treatment',current_policy.loyalty_redeemed_treatment,
   'inventory_restoration',current_policy.inventory_restoration,'maximum_minor',current_policy.maximum_minor,
   'approval_minor',current_policy.approval_minor,'required_reason',current_policy.required_reason);
end $fn$;
revoke all on function public.admin_refund_allocation_policy(uuid,jsonb) from public,anon;
grant execute on function public.admin_refund_allocation_policy(uuid,jsonb) to authenticated;

create or replace function public.admin_moyasar_refund_preview(p_order_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v_order orders.orders%rowtype; v_tx payments.payment_transactions%rowtype;
        v_snapshot payments.moyasar_order_refund_snapshots%rowtype; p payments.refund_allocation_policies%rowtype;
        v_lines jsonb; v_prior bigint; v_pending boolean; v_unallocated_prior boolean;
begin
 if identity.is_staff() is not true or not (
   identity.has_permission('payments.read') or
   identity.has_permission('payments.refund.approve') or
   identity.has_permission('orders.cancel')) then
   raise exception 'payment or refund permission required' using errcode='42501'; end if;
 select * into v_order from orders.orders where id=p_order_id;
 if not found or identity.can_manage_branch(v_order.branch_id) is not true then
   raise exception 'order access denied' using errcode='42501'; end if;
 select * into v_tx from payments.payment_transactions where order_id=p_order_id and provider='moyasar'
   and status in ('captured','refunded') order by created_at desc limit 1;
 if not found then return jsonb_build_object('compatibility','unsupported','reason','captured_moyasar_payment_required'); end if;
 select coalesce(sum(payments.to_minor(confirmed_amount,currency_code)),0)::bigint into v_prior
   from payments.payment_refunds where payment_transaction_id=v_tx.id and status='succeeded';
 select exists(select from payments.payment_refunds f
   where f.payment_transaction_id=v_tx.id and f.status='succeeded'
     and not exists(select from payments.refund_reviews r
       join payments.refund_allocation_plans pl on pl.review_id=r.id where r.refund_id=f.id))
   into v_unallocated_prior;
 select * into v_snapshot from payments.moyasar_order_refund_snapshots where order_id=p_order_id;
 if not found then return jsonb_build_object('compatibility','legacy_manual_review','reason','historical_item_allocations_unavailable',
   'currency_code',v_order.currency_code,'remaining_amount_minor',payments.to_minor(v_tx.amount,v_tx.currency_code)-v_prior); end if;
 if v_snapshot.sha256 is distinct from encode(extensions.digest(convert_to(v_snapshot.snapshot::text,'UTF8'),'sha256'),'hex') then
   raise exception 'refund snapshot fingerprint mismatch' using errcode='23514'; end if;
 if v_unallocated_prior then return jsonb_build_object('compatibility','legacy_manual_review',
   'reason','unallocated_prior_refund','currency_code',v_tx.currency_code,
   'remaining_amount_minor',payments.to_minor(v_tx.amount,v_tx.currency_code)-v_prior); end if;
 select * into p from payments.refund_allocation_policies where branch_id=v_order.branch_id;
 select exists(select from payments.payment_refunds where payment_transaction_id=v_tx.id and status in ('pending','unknown')) into v_pending;
 select coalesce(jsonb_agg((l.value||jsonb_build_object('available_units',coalesce(a.available_units,0),
       'previously_refunded_units',coalesce(a.refunded_units,0))) order by l.ordinality),'[]'::jsonb)
   into v_lines
 from jsonb_array_elements(v_snapshot.snapshot->'lines') with ordinality l(value,ordinality)
 left join lateral (
   select count(*) filter(where exists(select from payments.refund_allocation_units u
       where u.order_item_id=(l.value->>'order_item_id')::uuid
         and u.unit_index=(unit.value->>'unit_index')::integer
         and u.state in ('reserved','pending','unknown','succeeded'))) as refunded_units,
     count(*) filter(where not exists(select from payments.refund_allocation_units u
       where u.order_item_id=(l.value->>'order_item_id')::uuid
         and u.unit_index=(unit.value->>'unit_index')::integer
         and u.state in ('reserved','pending','unknown','succeeded'))) as available_units
   from jsonb_array_elements(l.value->'units') unit(value)
 ) a on true;
 return jsonb_build_object('compatibility','snapshot_v1','order_id',p_order_id,
   'snapshot_version',v_snapshot.version,'snapshot_sha256',v_snapshot.sha256,
   'currency_code',v_snapshot.currency_code,'total_minor',v_snapshot.snapshot->>'final_paid_minor',
   'remaining_minor',payments.to_minor(v_tx.amount,v_tx.currency_code)-v_prior,
   'prior_refunded_minor',v_prior,'unresolved_provider_refund',v_pending,
   'policy',case when p.branch_id is null then jsonb_build_object('configured',false)
     else to_jsonb(p)-'branch_id'-'updated_by' end,
   'product_discount_minor',v_snapshot.snapshot->>'product_discount_minor',
   'coupon_discount_minor',v_snapshot.snapshot->>'coupon_discount_minor',
   'vat_minor',v_snapshot.snapshot->>'vat_minor','delivery',v_snapshot.snapshot->'delivery',
   'points_earned',v_snapshot.snapshot->>'points_earned','points_redeemed',v_snapshot.snapshot->>'points_redeemed',
   'approved_request',(select jsonb_build_object('review_id',r.id,'amount_minor',pl.amount_minor,
       'decision',r.decision,'is_full',r.is_full,'reason',r.reason,'request_key',pl.request_key)
     from payments.refund_allocation_plans pl join payments.refund_reviews r on r.id=pl.review_id
     where pl.order_id=p_order_id and r.requested_by=auth.uid() and r.refund_id is null
       and r.decision in ('approved','automatic') order by r.requested_at desc limit 1),
   'pending_effects',(select coalesce(jsonb_agg(jsonb_build_object('refund_id',r.id,'status',coalesce(e.status,'pending'),
       'amount_minor',pl.amount_minor) order by r.requested_at),'[]'::jsonb)
     from payments.refund_allocation_plans pl join payments.refund_reviews r on r.id=pl.review_id
     join payments.payment_refunds f on f.id=r.refund_id
     left join payments.refund_allocation_effects e on e.refund_id=f.id
     where pl.order_id=p_order_id and f.status='succeeded' and coalesce(e.status,'pending') not in ('complete','legacy_handled')),
   'lines',v_lines);
end $fn$;
revoke all on function public.admin_moyasar_refund_preview(uuid) from public,anon;
grant execute on function public.admin_moyasar_refund_preview(uuid) to authenticated;

create or replace function public.admin_request_moyasar_refund_allocation(
 p_order_id uuid,p_selections jsonb,p_include_delivery boolean,p_reason text,
 p_request_key uuid,p_expected_policy_version bigint
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v_order orders.orders%rowtype; v_tx payments.payment_transactions%rowtype;
        v_snapshot payments.moyasar_order_refund_snapshots%rowtype;
        p payments.refund_allocation_policies%rowtype; base_policy payments.refund_policy%rowtype;
        v_existing payments.refund_allocation_plans%rowtype; v_review payments.refund_reviews%rowtype;
        v_selection jsonb; v_line jsonb; v_unit jsonb; v_units jsonb:='[]'::jsonb;
        v_allocations jsonb:='[]'::jsonb; v_fingerprint text; v_expected text;
        v_amount bigint:=0; v_prior bigint; v_remaining bigint; v_available integer;
        v_qty integer; v_selected integer; v_item_id uuid; v_delivery_paid bigint;
        v_full boolean; v_threshold bigint; v_maximum bigint; v_status text;
        v_return_confirmed boolean; v_bundle uuid; v_component_qty integer;
        v_instances integer; v_other jsonb; v_other_qty integer;
begin
 if auth.uid() is null or identity.is_staff() is not true or
   (identity.has_permission('orders.cancel') is not true and identity.has_permission('payments.refund.approve') is not true) or
   jsonb_typeof(p_selections)<>'array' or jsonb_array_length(p_selections)>100 or
   (jsonb_array_length(p_selections)=0 and coalesce(p_include_delivery,false) is not true) or
   p_request_key is null or p_expected_policy_version is null or
   p_reason is null or length(btrim(p_reason)) not between 1 and 500 then
   raise exception 'invalid or unauthorized refund allocation request' using errcode='42501'; end if;
 select * into v_order from orders.orders where id=p_order_id for update;
 if not found or identity.can_manage_branch(v_order.branch_id) is not true then
   raise exception 'refund order out of branch scope' using errcode='42501'; end if;
 select * into v_tx from payments.payment_transactions where order_id=p_order_id and provider='moyasar'
   and status in ('captured','refunded') order by created_at desc limit 1 for update;
 if not found then raise exception 'captured Moyasar payment required' using errcode='23514'; end if;
 select * into v_snapshot from payments.moyasar_order_refund_snapshots where order_id=p_order_id for share;
 if not found then return jsonb_build_object('decision','legacy_manual_review','reason','historical_item_allocations_unavailable'); end if;
 if v_snapshot.sha256 is distinct from encode(extensions.digest(convert_to(v_snapshot.snapshot::text,'UTF8'),'sha256'),'hex') then
   raise exception 'refund snapshot fingerprint mismatch' using errcode='23514'; end if;
 if exists(select from payments.payment_refunds f
   where f.payment_transaction_id=v_tx.id and f.status='succeeded'
     and not exists(select from payments.refund_reviews r
       join payments.refund_allocation_plans pl on pl.review_id=r.id where r.refund_id=f.id)) then
   raise exception 'prior refund has no item allocation; manual financial review required' using errcode='PT409'; end if;
 select * into p from payments.refund_allocation_policies where branch_id=v_order.branch_id for share;
 if not found or p.enabled is not true then return jsonb_build_object('decision','unconfigured_policy'); end if;
 if p.version<>p_expected_policy_version then raise exception 'refund policy changed; reload preview' using errcode='PT409'; end if;
 select * into base_policy from payments.refund_policy where branch_id=v_order.branch_id for share;
 if not found then return jsonb_build_object('decision','unconfigured_policy'); end if;
 if p.allow_product_level is not true then raise exception 'product-level refunds are disabled by branch policy' using errcode='42501'; end if;
 if exists(select from payments.payment_refunds where payment_transaction_id=v_tx.id and status in ('pending','unknown')) or
    exists(select from payments.payment_refunds f join payments.refund_reviews r on r.refund_id=f.id
      left join payments.refund_allocation_effects e on e.refund_id=f.id
      where f.payment_transaction_id=v_tx.id and f.status='succeeded' and r.is_full is not true
       and coalesce(e.status,'pending') not in ('complete','legacy_handled')) or
    exists(select from payments.refund_reviews r where r.transaction_id=v_tx.id and r.refund_id is null
      and r.decision in ('pending','approved','automatic')
      and not exists(select from payments.refund_allocation_plans pl where pl.review_id=r.id and pl.request_key=p_request_key)) then
   raise exception 'an earlier refund is unresolved or awaiting execution' using errcode='PT409'; end if;

 select * into v_existing from payments.refund_allocation_plans where request_key=p_request_key;
 if found then
   v_fingerprint:=encode(extensions.digest(convert_to(jsonb_build_object(
     'order_id',p_order_id,'snapshot_sha256',v_snapshot.sha256,'policy_version',p.version,
     'selections',p_selections,'include_delivery',coalesce(p_include_delivery,false),
     'reason',btrim(p_reason),'requested_by',auth.uid())::text,'UTF8'),'sha256'),'hex');
   if v_existing.request_fingerprint<>v_fingerprint then raise exception 'refund request key reused with different terms' using errcode='PT409'; end if;
   select * into v_review from payments.refund_reviews where id=v_existing.review_id;
   return jsonb_build_object('decision',v_review.decision,'review_id',v_review.id,
     'amount_minor',v_existing.amount_minor,'currency_code',v_snapshot.currency_code,'reused',true);
 end if;

 if (select count(*) from jsonb_array_elements(p_selections))<>
    (select count(distinct value->>'order_item_id') from jsonb_array_elements(p_selections)) then
   raise exception 'refund line selections must be unique' using errcode='22023'; end if;
 v_fingerprint:=encode(extensions.digest(convert_to(jsonb_build_object(
   'order_id',p_order_id,'snapshot_sha256',v_snapshot.sha256,'policy_version',p.version,
   'selections',p_selections,'include_delivery',coalesce(p_include_delivery,false),
   'reason',btrim(p_reason),'requested_by',auth.uid())::text,'UTF8'),'sha256'),'hex');

 for v_selection in select value from jsonb_array_elements(p_selections) order by value->>'order_item_id' loop
   begin v_item_id:=(v_selection->>'order_item_id')::uuid; v_qty:=(v_selection->>'quantity')::integer;
   exception when others then raise exception 'invalid refund line selection' using errcode='22023'; end;
   if v_qty is null or v_qty<=0 then raise exception 'refund quantity must be positive' using errcode='22023'; end if;
   select value into v_line from jsonb_array_elements(v_snapshot.snapshot->'lines') where value->>'order_item_id'=v_item_id::text;
   if v_line is null then raise exception 'refund line is not in the captured snapshot' using errcode='22023'; end if;
   v_component_qty:=nullif(v_line->>'bundle_component_quantity','')::integer;
   if v_line->>'bundle_id' is not null and p.bundle_mode='whole_bundle' then
     if v_component_qty is null or v_qty%v_component_qty<>0 then
       raise exception 'bundle refunds must select complete captured components' using errcode='23514'; end if;
     v_instances:=v_qty/v_component_qty; v_bundle:=(v_line->>'bundle_id')::uuid;
     for v_other in select value from jsonb_array_elements(v_snapshot.snapshot->'lines')
       where value->>'bundle_id'=v_bundle::text loop
       v_other_qty:=0;
       select coalesce((x.value->>'quantity')::integer,0) into v_other_qty
         from jsonb_array_elements(p_selections) x(value) where x.value->>'order_item_id'=v_other->>'order_item_id';
       if coalesce(v_other_qty,0)<>v_instances*coalesce((v_other->>'bundle_component_quantity')::integer,0) then
         raise exception 'bundle policy requires all bundle components for the same instance count' using errcode='23514'; end if;
     end loop;
   end if;
   select count(*)::integer into v_available from jsonb_array_elements(v_line->'units') u(value)
    where not exists(select from payments.refund_allocation_units a where a.order_item_id=v_item_id
      and a.unit_index=(u.value->>'unit_index')::integer and a.state in ('reserved','pending','unknown','succeeded'));
   if v_qty>v_available then raise exception 'selected quantity exceeds the refundable line quantity' using errcode='PT409'; end if;
   if p.allow_quantity is not true and v_qty<>v_available then
     raise exception 'quantity-based refunds are disabled by branch policy' using errcode='42501'; end if;
   if p.inventory_restoration='after_return_confirmation' and
      (jsonb_typeof(v_selection->'return_confirmed')<>'boolean' or
       coalesce((v_selection->>'return_confirmed')::boolean,false) is not true) then
     raise exception 'confirm return of each selected product before submitting its refund' using errcode='23514'; end if;
   v_return_confirmed:=coalesce((v_selection->>'return_confirmed')::boolean,false);
   v_selected:=0;
   for v_unit in select u.value from jsonb_array_elements(v_line->'units') u(value)
     where not exists(select from payments.refund_allocation_units a where a.order_item_id=v_item_id
       and a.unit_index=(u.value->>'unit_index')::integer and a.state in ('reserved','pending','unknown','succeeded'))
     order by (u.value->>'unit_index')::integer limit v_qty loop
     insert into payments.refund_allocation_units(review_id,order_id,order_item_id,component,unit_index,
       charged_minor,allocation,return_confirmed,state)
     values('00000000-0000-0000-0000-000000000000',p_order_id,v_item_id,'product',
       (v_unit->>'unit_index')::integer,(v_unit->>'paid_minor')::bigint,v_unit,v_return_confirmed,'reserved');
     v_selected:=v_selected+1; v_amount:=v_amount+(v_unit->>'paid_minor')::bigint;
     v_units:=v_units||jsonb_build_array(v_unit||jsonb_build_object('order_item_id',v_item_id,'return_confirmed',v_return_confirmed));
   end loop;
   if v_selected<>v_qty then raise exception 'refundable units changed during reservation' using errcode='PT409'; end if;
   v_allocations:=v_allocations||jsonb_build_array(jsonb_build_object('order_item_id',v_item_id,
     'quantity',v_qty,'return_confirmed',v_return_confirmed));
 end loop;

 if coalesce(p_include_delivery,false) then
   if p.delivery_refundable is not true then raise exception 'delivery fee is non-refundable under branch policy' using errcode='42501'; end if;
   if exists(select from payments.refund_allocation_units where order_id=p_order_id and component='delivery'
      and state in ('reserved','pending','unknown','succeeded')) then
     raise exception 'delivery fee was already refunded or reserved' using errcode='PT409'; end if;
   v_delivery_paid:=(v_snapshot.snapshot->'delivery'->>'paid_minor')::bigint;
   if v_delivery_paid>0 then
     insert into payments.refund_allocation_units(review_id,order_id,component,unit_index,charged_minor,allocation,state)
     values('00000000-0000-0000-0000-000000000000',p_order_id,'delivery',0,v_delivery_paid,
       v_snapshot.snapshot->'delivery','reserved');
     v_amount:=v_amount+v_delivery_paid;
     v_allocations:=v_allocations||jsonb_build_array(jsonb_build_object('component','delivery','paid_minor',v_delivery_paid));
   end if;
 end if;
 if v_amount<=0 then raise exception 'selected allocation has no refundable amount' using errcode='22023'; end if;
 select coalesce(sum(payments.to_minor(f.confirmed_amount,f.currency_code)),0)::bigint into v_prior
   from payments.payment_refunds f where f.payment_transaction_id=v_tx.id and f.status='succeeded';
 v_remaining:=payments.to_minor(v_tx.amount,v_tx.currency_code)-v_prior;
 if v_amount>v_remaining or (base_policy.maximum_minor is not null and v_amount>base_policy.maximum_minor) or
    (p.maximum_minor is not null and v_amount>p.maximum_minor) then
   raise exception 'refund allocation exceeds remaining or configured maximum' using errcode='PT409'; end if;
 v_full:=v_amount=v_remaining;
 if (v_full and (p.allow_full is not true or base_policy.allow_full is not true)) or
    (not v_full and (p.allow_partial is not true or base_policy.allow_partial is not true)) then
   raise exception 'refund type is disabled by branch policy' using errcode='42501'; end if;
 v_threshold:=p.approval_minor;
 if base_policy.approval_minor is not null then v_threshold:=least(v_threshold,base_policy.approval_minor); end if;
 v_status:=case when v_amount>=v_threshold then 'pending' else 'automatic' end;
 insert into payments.refund_reviews(branch_id,order_id,transaction_id,amount_minor,prior_minor,
   is_full,reason,requested_by,policy_version,decision)
 values(v_order.branch_id,p_order_id,v_tx.id,v_amount,v_prior,v_full,btrim(p_reason),auth.uid(),base_policy.version,v_status)
 returning * into v_review;
 insert into payments.refund_allocation_plans(review_id,request_key,order_id,transaction_id,snapshot_sha256,
   policy_version,policy_snapshot,request_fingerprint,amount_minor,include_delivery,allocations)
 values(v_review.id,p_request_key,p_order_id,v_tx.id,v_snapshot.sha256,p.version,
   to_jsonb(p)-'branch_id'-'updated_by',v_fingerprint,v_amount,
   coalesce(p_include_delivery,false),v_allocations);
 update payments.refund_allocation_units set review_id=v_review.id where review_id='00000000-0000-0000-0000-000000000000';
 insert into payments.refund_allocation_audit(review_id,action,actor_id,amount_minor,policy_version,detail)
 values(v_review.id,'requested',auth.uid(),v_amount,p.version,jsonb_build_object('allocations',v_allocations,
   'snapshot_sha256',v_snapshot.sha256,'is_full',v_full));
 perform identity.audit('payments.refund_allocation_requested','refund_review',v_review.id,null,
   jsonb_build_object('amount_minor',v_amount,'decision',v_status,'snapshot_sha256',v_snapshot.sha256),v_order.branch_id);
 return jsonb_build_object('decision',v_status,'review_id',v_review.id,'amount_minor',v_amount,
   'currency_code',v_snapshot.currency_code,'policy_version',p.version,'is_full',v_full,'reused',false);
end $fn$;
revoke all on function public.admin_request_moyasar_refund_allocation(uuid,jsonb,boolean,text,uuid,bigint) from public,anon;
grant execute on function public.admin_request_moyasar_refund_allocation(uuid,jsonb,boolean,text,uuid,bigint) to authenticated;

notify pgrst, 'reload schema';
commit;
