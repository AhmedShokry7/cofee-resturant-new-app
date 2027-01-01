-- Effective-dated product tax classifications and a single exact-cent engine
-- shared by checkout quotes, persisted orders and fiscal invoice snapshots.
begin;

create table if not exists catalog.sa_vat_category_reasons (
  code text primary key,
  category_code text not null check (category_code in ('Z','E','O')),
  reason_en text not null,
  reason_ar text not null,
  requires_free_text boolean not null default false
);

insert into catalog.sa_vat_category_reasons(code,category_code,reason_en,reason_ar,requires_free_text) values
 ('VATEX-SA-29','E','Financial services mentioned in Article 29 of the VAT Regulations','الخدمات المالية',false),
 ('VATEX-SA-29-7','E','Life insurance services mentioned in Article 29 of the VAT Regulations','عقد تأمين على الحياة',false),
 ('VATEX-SA-30','E','Real estate transactions mentioned in Article 30 of the VAT Regulations','التوريدات العقارية المعفاة من الضريبة',false),
 ('VATEX-SA-32','Z','Export of goods','صادرات السلع من المملكة',false),
 ('VATEX-SA-33','Z','Export of services','صادرات الخدمات من المملكة',false),
 ('VATEX-SA-34-1','Z','The international transport of goods','النقل الدولي للسلع',false),
 ('VATEX-SA-34-2','Z','International transport of passengers','النقل الدولي للركاب',false),
 ('VATEX-SA-34-3','Z','Services directly connected and incidental to a supply of international passenger transport','الخدمات المرتبطة مباشرة أو عرضياً بتوريد النقل الدولي للركاب',false),
 ('VATEX-SA-34-4','Z','Supply of a qualifying means of transport','توريد وسائل النقل المؤهلة',false),
 ('VATEX-SA-34-5','Z','Services relating to goods or passenger transportation as defined in Article 25 of the VAT Regulations','الخدمات ذات الصلة بنقل السلع أو الركاب وفقاً للمادة الخامسة والعشرين من اللائحة التنفيذية',false),
 ('VATEX-SA-35','Z','Medicines and medical equipment','الأدوية والمعدات الطبية',false),
 ('VATEX-SA-36','Z','Qualifying metals','المعادن المؤهلة',false),
 ('VATEX-SA-EDU','Z','Private education to citizen','الخدمات التعليمية الخاصة للمواطنين',false),
 ('VATEX-SA-HEA','Z','Private healthcare to citizen','الخدمات الصحية الخاصة للمواطنين',false),
 ('VATEX-SA-MLTRY','Z','Supply of qualified military goods','توريد السلع العسكرية المؤهلة',false),
 ('VATEX-SA-OOS','O','Outside the scope of VAT; taxpayer must provide a case-specific reason','غير خاضع للضريبة؛ يقدّم المكلف السبب لكل حالة',true)
on conflict (code) do update set category_code=excluded.category_code,
  reason_en=excluded.reason_en,reason_ar=excluded.reason_ar,
  requires_free_text=excluded.requires_free_text;

create table if not exists catalog.product_tax_assignments (
  id uuid primary key default extensions.gen_random_uuid(),
  product_id uuid not null references catalog.products(id) on delete restrict,
  category_code text not null check (category_code in ('S','Z','E','O')),
  rate numeric(5,2) not null check (rate between 0 and 100),
  reason_code text references catalog.sa_vat_category_reasons(code) on delete restrict,
  reason_text text,
  effective_at timestamptz not null,
  created_by uuid,
  created_at timestamptz not null default now(),
  unique(product_id,effective_at),
  check ((category_code='S' and rate>0 and reason_code is null and reason_text is null)
      or (category_code in ('Z','E','O') and rate=0 and reason_code is not null
          and length(btrim(coalesce(reason_text,''))) between 1 and 500))
);

create index if not exists ix_product_tax_assignments_effective
  on catalog.product_tax_assignments(product_id,effective_at desc);
alter table catalog.product_tax_assignments enable row level security;
revoke all on catalog.product_tax_assignments from public,anon,authenticated;
grant select,insert on catalog.product_tax_assignments to service_role;

create table if not exists catalog.product_tax_assignment_audit (
  id bigint generated always as identity primary key,
  product_id uuid not null references catalog.products(id) on delete restrict,
  assignment_id uuid not null references catalog.product_tax_assignments(id) on delete restrict,
  prior_assignment jsonb,
  new_assignment jsonb not null,
  actor_id uuid,
  created_at timestamptz not null default now()
);
alter table catalog.product_tax_assignment_audit enable row level security;
revoke all on catalog.product_tax_assignment_audit from public,anon,authenticated;
grant select,insert on catalog.product_tax_assignment_audit to service_role;

create table if not exists catalog.tax_charge_assignments (
  id uuid primary key default extensions.gen_random_uuid(),
  charge_code text not null check (charge_code ~ '^[a-z][a-z0-9_]{1,63}$'),
  category_code text not null check (category_code in ('S','Z','E','O')),
  rate numeric(5,2) not null check (rate between 0 and 100),
  reason_code text references catalog.sa_vat_category_reasons(code) on delete restrict,
  reason_text text,
  effective_at timestamptz not null,
  created_by uuid,
  created_at timestamptz not null default now(),
  unique(charge_code,effective_at),
  check ((category_code='S' and rate>0 and reason_code is null and reason_text is null)
      or (category_code in ('Z','E','O') and rate=0 and reason_code is not null
          and length(btrim(coalesce(reason_text,''))) between 1 and 500))
);
create index if not exists ix_tax_charge_assignments_effective
  on catalog.tax_charge_assignments(charge_code,effective_at desc);
alter table catalog.tax_charge_assignments enable row level security;
revoke all on catalog.tax_charge_assignments from public,anon,authenticated;
grant select,insert on catalog.tax_charge_assignments to service_role;

create or replace function catalog.reject_tax_history_mutation()
returns trigger language plpgsql set search_path=''
as $fn$
begin
  raise exception 'tax_configuration_history_is_immutable' using errcode='23514';
end
$fn$;
drop trigger if exists product_tax_assignment_immutable on catalog.product_tax_assignments;
create trigger product_tax_assignment_immutable before update or delete
on catalog.product_tax_assignments for each row execute function catalog.reject_tax_history_mutation();
drop trigger if exists product_tax_assignment_audit_immutable on catalog.product_tax_assignment_audit;
create trigger product_tax_assignment_audit_immutable before update or delete
on catalog.product_tax_assignment_audit for each row execute function catalog.reject_tax_history_mutation();
drop trigger if exists tax_charge_assignment_immutable on catalog.tax_charge_assignments;
create trigger tax_charge_assignment_immutable before update or delete
on catalog.tax_charge_assignments for each row execute function catalog.reject_tax_history_mutation();
revoke all on function catalog.reject_tax_history_mutation() from public,anon,authenticated;

create or replace function catalog.p_ids_filter(p_id uuid,p_ids uuid[])
returns boolean language sql immutable set search_path=''
as $$ select p_ids is null or cardinality(p_ids)=0 or p_id=any(p_ids) $$;
revoke all on function catalog.p_ids_filter(uuid,uuid[]) from public,anon,authenticated;

alter table orders.order_items
  add column if not exists tax_snapshot jsonb;
alter table orders.orders
  add column if not exists product_tax_breakdown_snapshot jsonb;

-- The initial classification reproduces the existing registered-business 15%
-- treatment. It does not infer a zero-rated or exempt status for any product.
insert into catalog.product_tax_assignments(
  product_id,category_code,rate,effective_at
)
select p.id,'S',15.00,now()
from catalog.products p
where not exists(select 1 from catalog.product_tax_assignments a where a.product_id=p.id);

-- Existing explicit "delivery taxable" configuration maps to standard-rated.
-- A non-taxable delivery charge needs a reviewed category and legal reason
-- before a registered-business delivery quote can include it.
insert into catalog.tax_charge_assignments(
  charge_code,category_code,rate,effective_at
)
select 'delivery_fee','S',coalesce(nullif(b.tax_rate,0),15),now()
from core.brands b where b.delivery_fee_taxable
  and not exists(select 1 from catalog.tax_charge_assignments a
                 where a.charge_code='delivery_fee');

create or replace function catalog.product_tax_at(p_product_id uuid,p_at timestamptz)
returns jsonb
language plpgsql stable security definer set search_path=''
as $fn$
declare result jsonb;
begin
  select jsonb_build_object('assignment_id',a.id,'category_code',a.category_code,
    'rate',a.rate,'reason_code',a.reason_code,'reason_text',a.reason_text,
    'effective_at',a.effective_at)
    into result
    from catalog.product_tax_assignments a
   where a.product_id=p_product_id and a.effective_at<=p_at
   order by a.effective_at desc,a.id desc limit 1;
  if result is null then raise exception 'product_tax_configuration_missing' using errcode='55000'; end if;
  return result;
end
$fn$;
revoke all on function catalog.product_tax_at(uuid,timestamptz) from public,anon,authenticated;

create or replace function catalog.tax_charge_at(p_charge_code text,p_at timestamptz)
returns jsonb
language sql stable security definer set search_path=''
as $fn$
  select jsonb_build_object('assignment_id',a.id,'category_code',a.category_code,
    'rate',a.rate,'reason_code',a.reason_code,'reason_text',a.reason_text,
    'effective_at',a.effective_at)
  from catalog.tax_charge_assignments a
  where a.charge_code=p_charge_code and a.effective_at<=p_at
  order by a.effective_at desc,a.id desc limit 1
$fn$;
revoke all on function catalog.tax_charge_at(text,timestamptz) from public,anon,authenticated;

create or replace function catalog.default_product_tax_assignment()
returns trigger language plpgsql security definer set search_path=''
as $fn$
begin
  insert into catalog.product_tax_assignments(product_id,category_code,rate,effective_at)
  values(new.id,'S',15.00,now());
  return new;
end
$fn$;
drop trigger if exists tr_products_default_tax_assignment on catalog.products;
create trigger tr_products_default_tax_assignment after insert on catalog.products
for each row execute function catalog.default_product_tax_assignment();
revoke all on function catalog.default_product_tax_assignment() from public,anon,authenticated;

create or replace function catalog.sync_standard_rate_tax_assignments()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_effective_at timestamptz:=coalesce(new.tax_effective_at,now()); v_product uuid;
  v_prior jsonb; v_new catalog.product_tax_assignments%rowtype;
begin
  if new.tax_rate is not distinct from old.tax_rate or new.tax_rate<=0 then return new; end if;
  for v_product in select p.id from catalog.products p
    join lateral (select a.* from catalog.product_tax_assignments a
      where a.product_id=p.id and a.effective_at<=now()
      order by a.effective_at desc,a.id desc limit 1) current_tax on true
    where current_tax.category_code='S'
  loop
    if exists(select 1 from catalog.product_tax_assignments a
      where a.product_id=v_product and a.effective_at>v_effective_at) then
      raise exception 'future_product_tax_assignment_requires_review' using errcode='23514';
    end if;
    select jsonb_build_object('category_code',a.category_code,'rate',a.rate,
      'reason_code',a.reason_code,'reason_text',a.reason_text,'effective_at',a.effective_at)
      into v_prior from catalog.product_tax_assignments a
      where a.product_id=v_product and a.effective_at<=now()
      order by a.effective_at desc,a.id desc limit 1;
    insert into catalog.product_tax_assignments(product_id,category_code,rate,effective_at,created_by)
    values(v_product,'S',new.tax_rate,v_effective_at,auth.uid()) returning * into v_new;
    insert into catalog.product_tax_assignment_audit(product_id,assignment_id,prior_assignment,new_assignment,actor_id)
    values(v_product,v_new.id,v_prior,jsonb_build_object('category_code','S','rate',new.tax_rate,
      'effective_at',v_effective_at,'source','establishment_tax_rate_change'),auth.uid());
  end loop;
  if new.delivery_fee_taxable then
    if exists(select 1 from catalog.tax_charge_assignments a where a.charge_code='delivery_fee'
      and a.effective_at>v_effective_at) then
      raise exception 'future_delivery_tax_assignment_requires_review' using errcode='23514';
    end if;
    insert into catalog.tax_charge_assignments(charge_code,category_code,rate,effective_at,created_by)
    select 'delivery_fee','S',new.tax_rate,v_effective_at,auth.uid()
    where not exists(select 1 from catalog.tax_charge_assignments a
      where a.charge_code='delivery_fee' and a.effective_at=v_effective_at);
  end if;
  return new;
end
$fn$;
drop trigger if exists tr_brands_sync_product_tax_rate on core.brands;
create trigger tr_brands_sync_product_tax_rate after update of tax_rate on core.brands
for each row execute function catalog.sync_standard_rate_tax_assignments();
revoke all on function catalog.sync_standard_rate_tax_assignments() from public,anon,authenticated;

create or replace function orders.calculate_tax_breakdown(
  p_lines jsonb,
  p_invoice_discount numeric default 0,
  p_charges jsonb default '[]'::jsonb,
  p_tax_included boolean default true,
  p_effective_at timestamptz default now()
)
returns jsonb
language plpgsql stable security definer set search_path=''
as $fn$
declare
  v_discount numeric;
  v_total_weight numeric;
  v_line_count integer;
  v_charge_count integer;
  v_lines jsonb;
  v_breakdown jsonb;
  v_subtotal numeric;
  v_line_discount numeric;
  v_charge_total numeric;
  v_taxable numeric;
  v_vat numeric;
  v_grand numeric;
begin
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines)=0
     or jsonb_typeof(coalesce(p_charges,'[]'::jsonb)) is distinct from 'array'
     or p_effective_at is null or p_tax_included is null
     or p_invoice_discount is null or p_invoice_discount<0
     or p_invoice_discount<>round(p_invoice_discount,2) then
    raise exception 'invalid_tax_calculation_input' using errcode='22023';
  end if;
  if exists(
    select 1 from jsonb_array_elements(p_lines) e(line)
    where jsonb_typeof(e.line) is distinct from 'object'
       or coalesce(e.line->>'product_id','') !~* '^[0-9a-f-]{36}$'
       or coalesce(e.line->>'line_total',e.line->>'amount','') !~ '^([0-9]{1,10})(\.[0-9]{1,2})?$'
       or coalesce(e.line->>'line_discount','0') !~ '^([0-9]{1,10})(\.[0-9]{1,2})?$'
  ) then raise exception 'invalid_tax_calculation_line' using errcode='22023'; end if;
  if exists(
    select 1 from jsonb_array_elements(p_lines) e(line)
    where coalesce((e.line->>'line_discount')::numeric,0)>
      coalesce((e.line->>'line_total')::numeric,(e.line->>'amount')::numeric)
  ) then raise exception 'line_discount_exceeds_line_total' using errcode='22023'; end if;
  if exists(
    select 1 from jsonb_array_elements(p_lines) e(line)
    left join lateral (select catalog.product_tax_at((e.line->>'product_id')::uuid,p_effective_at) t) x on true
    where x.t is null
  ) then raise exception 'product_tax_configuration_missing' using errcode='55000'; end if;
  if exists(
    select 1 from jsonb_array_elements(coalesce(p_charges,'[]'::jsonb)) e(charge)
    where jsonb_typeof(e.charge) is distinct from 'object'
       or coalesce(e.charge->>'code','') !~ '^[a-z][a-z0-9_]{1,63}$'
       or coalesce(e.charge->>'amount','') !~ '^([0-9]{1,10})(\.[0-9]{1,2})?$'
       or catalog.tax_charge_at(e.charge->>'code',p_effective_at) is null
  ) then raise exception 'charge_tax_configuration_missing' using errcode='55000'; end if;

  with raw as (
    select e.ordinality::bigint as ord,
      e.line->>'order_item_id' as order_item_id,
      (e.line->>'product_id')::uuid as product_id,
      round(coalesce((e.line->>'line_total')::numeric,(e.line->>'amount')::numeric)*100)::numeric as amount_cents,
      round(coalesce((e.line->>'line_discount')::numeric,0)*100)::numeric as line_discount_cents,
      catalog.product_tax_at((e.line->>'product_id')::uuid,p_effective_at) as tax
    from jsonb_array_elements(p_lines) with ordinality e(line,ordinality)
  ), weighted as (
    select *, amount_cents-line_discount_cents as weight_cents,
      sum(amount_cents-line_discount_cents) over() as all_weight_cents,
      sum(amount_cents-line_discount_cents) over(order by ord) as running_weight_cents
    from raw
  ), allocated as (
    select *,
      coalesce(round((least(round(p_invoice_discount*100),all_weight_cents)*running_weight_cents)
        / nullif(all_weight_cents,0),0),0)
      - coalesce(round((least(round(p_invoice_discount*100),all_weight_cents)*
        (running_weight_cents-weight_cents))/nullif(all_weight_cents,0),0),0) as invoice_discount_cents
    from weighted
  ), net_lines as (
    select *,weight_cents-invoice_discount_cents as remaining_cents,
      tax->>'category_code' as category_code,
      (tax->>'rate')::numeric as rate,
      tax->>'reason_code' as reason_code,
      tax->>'reason_text' as reason_text
    from allocated
  ), charge_raw as (
    select e.ordinality::bigint as ord,e.charge->>'code' as charge_code,
      round((e.charge->>'amount')::numeric*100)::numeric as amount_cents,
      catalog.tax_charge_at(e.charge->>'code',p_effective_at) as tax
    from jsonb_array_elements(coalesce(p_charges,'[]'::jsonb)) with ordinality e(charge,ordinality)
  ), item_rows as (
    select 'item'::text as row_type,ord,order_item_id,product_id,null::text as charge_code,
      tax->>'assignment_id' as assignment_id,tax->>'effective_at' as effective_at,
      amount_cents,line_discount_cents,invoice_discount_cents,
      category_code,rate,reason_code,reason_text,remaining_cents as input_cents
    from net_lines
  ), charge_rows as (
    select 'charge'::text as row_type,ord,null::text as order_item_id,null::uuid as product_id,
      charge_code,null::text as assignment_id,null::text as effective_at,
      amount_cents,0::numeric as line_discount_cents,0::numeric as invoice_discount_cents,
      tax->>'category_code' as category_code,(tax->>'rate')::numeric as rate,
      tax->>'reason_code' as reason_code,tax->>'reason_text' as reason_text,
      amount_cents as input_cents
    from charge_raw
  ), all_rows as (
    select * from item_rows union all select * from charge_rows
  ), category_totals as (
    select category_code,rate,reason_code,reason_text,sum(input_cents) as category_input_cents
    from all_rows group by category_code,rate,reason_code,reason_text
  ), category_targets as (
    select *,
      case when category_code='S' and rate>0 and p_tax_included
        then round(category_input_cents*100/(100+rate),0)
        else category_input_cents end as category_taxable_cents,
      case when category_code<>'S' or rate=0 then 0::numeric
        when p_tax_included then round(
          round(category_input_cents*100/(100+rate),0)*rate/100,0)
        else round(category_input_cents*rate/100,0) end as category_vat_cents
    from category_totals
  ), numbered as (
    select r.*,t.category_taxable_cents,t.category_vat_cents,
      sum(r.input_cents) over(partition by r.category_code,r.rate,r.reason_code,r.reason_text
        order by r.row_type,r.ord rows between unbounded preceding and current row) as running_input_cents,
      sum(r.input_cents) over(partition by r.category_code,r.rate,r.reason_code,r.reason_text) as total_input_cents
    from all_rows r join category_targets t
      on r.category_code=t.category_code and r.rate=t.rate
      and r.reason_code is not distinct from t.reason_code
      and r.reason_text is not distinct from t.reason_text
  ), row_allocations as (
    select *,
      case when category_code='S' and rate>0 and not p_tax_included
        then category_vat_cents else category_taxable_cents end as allocation_target_cents,
      coalesce(round((case when category_code='S' and rate>0 and not p_tax_included
          then category_vat_cents else category_taxable_cents end)*running_input_cents/
          nullif(total_input_cents,0),0),0)
      - coalesce(round((case when category_code='S' and rate>0 and not p_tax_included
          then category_vat_cents else category_taxable_cents end)*
          (running_input_cents-input_cents)/nullif(total_input_cents,0),0),0) as allocated_cents,
      coalesce(round(category_vat_cents*running_input_cents/
          nullif(total_input_cents,0),0),0)
      - coalesce(round(category_vat_cents*(running_input_cents-input_cents)/
          nullif(total_input_cents,0),0),0) as allocated_vat_cents
    from numbered
  ), valued as (
    select *,
      case when category_code='S' and rate>0 and p_tax_included then allocated_cents
        else input_cents end as taxable_cents,
      case when category_code<>'S' or rate=0 then 0::numeric
        else allocated_vat_cents end as vat_cents,
      case when p_tax_included then input_cents else input_cents+
        case when category_code='S' and rate>0 then allocated_vat_cents else 0::numeric end end as gross_cents
    from row_allocations
  ), item_json as (
    select ord,order_item_id,product_id,category_code,rate,reason_code,reason_text,
      assignment_id,effective_at,amount_cents/100 as amount,
      line_discount_cents/100 as line_discount,
      invoice_discount_cents/100 as invoice_discount,
      (line_discount_cents+invoice_discount_cents)/100 as discount,
      taxable_cents/100 as taxable_base,
      (case when category_code='S' and rate>0
        then round(taxable_cents*rate/100,0) else 0::numeric end)/100 as vat_amount,
      (case when p_tax_included then input_cents else taxable_cents+
        case when category_code='S' and rate>0
          then round(taxable_cents*rate/100,0) else 0::numeric end end)/100 as gross_total
    from valued where row_type='item'
  ), groups as (
    select category_code,rate,reason_code,reason_text,
      sum(taxable_cents)/100 taxable_base,sum(vat_cents)/100 vat_amount,
      sum(gross_cents)/100 gross_total
    from valued group by category_code,rate,reason_code,reason_text
  )
  select
    (select jsonb_agg(jsonb_build_object('ord',ord,'order_item_id',order_item_id,
      'product_id',product_id,'category_code',category_code,'rate',rate,
      'reason_code',reason_code,'reason_text',reason_text,'assignment_id',assignment_id,
      'effective_at',effective_at,'amount',amount,
      'line_discount',line_discount,'invoice_discount',invoice_discount,'discount',discount,
      'taxable_base',taxable_base,'vat_amount',vat_amount,'gross_total',gross_total)
      order by ord) from item_json),
    (select jsonb_agg(jsonb_build_object('category_code',category_code,'rate',rate,
      'reason_code',reason_code,'reason_text',reason_text,'taxable_base',taxable_base,
      'vat_amount',vat_amount,'gross_total',gross_total)
      order by category_code,rate,reason_code) from groups),
    (select coalesce(sum(amount),0) from item_json),
    (select coalesce(sum(line_discount+invoice_discount),0) from item_json),
    (select coalesce(sum(gross_cents)/100,0) from valued where row_type='charge'),
    (select coalesce(sum(taxable_cents)/100,0) from valued),
    (select coalesce(sum(vat_cents)/100,0) from valued),
    (select coalesce(sum(gross_cents)/100,0) from valued)
  into v_lines,v_breakdown,v_subtotal,v_line_discount,v_charge_total,v_taxable,v_vat,v_grand;

  if round(p_invoice_discount,2) > v_subtotal then
    raise exception 'invoice_discount_exceeds_subtotal' using errcode='23514';
  end if;
  return jsonb_build_object('currency_code','SAR','tax_included',p_tax_included,
    'subtotal',v_subtotal,'discount_total',v_line_discount,
    'charge_total',v_charge_total,'taxable_base',v_taxable,'vat_amount',v_vat,
    'tax_total',case when p_tax_included then 0 else v_vat end,
    'rounding_amount',case when p_tax_included then v_grand-v_taxable-v_vat else 0 end,
    'grand_total',v_grand,'lines',coalesce(v_lines,'[]'::jsonb),
    'breakdown',coalesce(v_breakdown,'[]'::jsonb));
end
$fn$;
revoke all on function orders.calculate_tax_breakdown(jsonb,numeric,jsonb,boolean,timestamptz)
  from public,anon,authenticated;
grant execute on function orders.calculate_tax_breakdown(jsonb,numeric,jsonb,boolean,timestamptz)
  to service_role;

create or replace function public.admin_product_tax_workspace(p_product_ids uuid[] default null)
returns jsonb language plpgsql stable security definer set search_path=''
as $fn$
declare result jsonb;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.manages_all_branches() then
    raise exception 'tax_configuration_permission_required' using errcode='42501';
  end if;
  select jsonb_build_object(
    'categories',jsonb_build_array(
      jsonb_build_object('code','S','rate_required',true,'reason_required',false),
      jsonb_build_object('code','Z','rate_required',false,'reason_required',true),
      jsonb_build_object('code','E','rate_required',false,'reason_required',true),
      jsonb_build_object('code','O','rate_required',false,'reason_required',true)),
    'reasons',coalesce((select jsonb_agg(jsonb_build_object('code',r.code,
      'category_code',r.category_code,'reason_en',r.reason_en,'reason_ar',r.reason_ar,
      'requires_free_text',r.requires_free_text) order by r.category_code,r.code)
      from catalog.sa_vat_category_reasons r),'[]'::jsonb),
    'products',coalesce((select jsonb_agg(x.document order by x.name_en)
      from (select jsonb_build_object('id',p.id,'sku',p.sku,'name_ar',p.name_ar,
        'name_en',p.name_en,'category_code',a.category_code,'rate',a.rate,
        'reason_code',a.reason_code,'reason_text',a.reason_text,
        'effective_at',a.effective_at,'assignment_id',a.id) document,p.name_en
        from catalog.products p
        left join lateral (select * from catalog.product_tax_assignments a
          where a.product_id=p.id and a.effective_at<=now()
          order by a.effective_at desc,a.id desc limit 1) a on true
        where p_ids_filter(p.id,p_product_ids)) x),'[]'::jsonb),
    'delivery_fee',catalog.tax_charge_at('delivery_fee',now())) into result;
  return result;
end
$fn$;

create or replace function catalog.tax_preview_hash(
  p_product_ids uuid[],p_category_code text,p_rate numeric,p_reason_code text,
  p_reason_text text,p_effective_at timestamptz
)
returns text language sql immutable set search_path=''
as $fn$
  select encode(extensions.digest(convert_to(jsonb_build_object(
    'products',to_jsonb(array(select x::text from unnest(p_product_ids) x order by x::text)),
    'category',p_category_code,'rate',p_rate,'reason_code',p_reason_code,
    'reason_text',p_reason_text,'effective_at',p_effective_at)::text,'UTF8'),'sha256'),'hex')
$fn$;
revoke all on function catalog.tax_preview_hash(uuid[],text,numeric,text,text,timestamptz)
  from public,anon,authenticated;

create or replace function catalog.validate_tax_assignment(
  p_category_code text,p_rate numeric,p_reason_code text,p_reason_text text
)
returns void language plpgsql stable security definer set search_path=''
as $fn$
declare v_reason catalog.sa_vat_category_reasons%rowtype; v_business_rate numeric;
begin
  if p_category_code not in ('S','Z','E','O') or p_rate is null
     or p_rate<0 or p_rate>100 or p_rate<>round(p_rate,2) then
    raise exception 'invalid_tax_assignment' using errcode='22023';
  end if;
  if p_category_code='S' then
    if p_rate<=0 or p_reason_code is not null or p_reason_text is not null then
      raise exception 'standard_rate_requires_positive_rate_and_no_exemption_reason' using errcode='22023';
    end if;
    select tax_rate into v_business_rate from core.brands order by created_at limit 1;
    if v_business_rate is not null and v_business_rate>0 and p_rate<>v_business_rate then
      raise exception 'standard_rate_must_match_establishment_vat_rate' using errcode='23514';
    end if;
    return;
  end if;
  if p_rate<>0 or p_reason_code is null then
    raise exception 'zero_rate_category_requires_zero_rate_and_legal_reason' using errcode='22023';
  end if;
  select * into v_reason from catalog.sa_vat_category_reasons where code=p_reason_code;
  if not found or v_reason.category_code<>p_category_code
     or length(btrim(coalesce(p_reason_text,'')))<1
     or length(btrim(coalesce(p_reason_text,'')))>500 then
    raise exception 'invalid_tax_exemption_or_exception_reason' using errcode='22023';
  end if;
end
$fn$;
revoke all on function catalog.validate_tax_assignment(text,numeric,text,text) from public,anon,authenticated;

create or replace function public.admin_preview_product_tax_assignment(
  p_product_ids uuid[],p_category_code text,p_rate numeric,p_reason_code text default null,
  p_reason_text text default null,p_effective_at timestamptz default now()
)
returns jsonb language plpgsql stable security definer set search_path=''
as $fn$
declare v_hash text; v_products jsonb; v_count integer;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.manages_all_branches() then
    raise exception 'tax_configuration_permission_required' using errcode='42501';
  end if;
  perform catalog.validate_tax_assignment(p_category_code,p_rate,p_reason_code,p_reason_text);
  if p_product_ids is null or cardinality(p_product_ids) not between 1 and 500
     or p_effective_at is null or p_effective_at<now()-interval '1 minute'
     or cardinality(p_product_ids)<>(select count(distinct x) from unnest(p_product_ids) x) then
    raise exception 'invalid_tax_assignment_preview' using errcode='22023';
  end if;
  if p_category_code<>'S' and not exists(
    select 1 from identity.staff_members sm join identity.staff_roles sr on sr.staff_id=sm.id
    join identity.roles r on r.id=sr.role_id
    where sm.user_id=auth.uid() and sm.status='active' and r.code='owner'
  ) then raise exception 'owner_tax_classification_approval_required' using errcode='42501'; end if;
  select count(*) into v_count from catalog.products p where p.id=any(p_product_ids);
  if v_count<>cardinality(p_product_ids) then
    raise exception 'tax_assignment_product_not_found' using errcode='P0002';
  end if;
  if exists(select 1 from unnest(p_product_ids) x cross join lateral
      (select max(a.effective_at) last_at from catalog.product_tax_assignments a where a.product_id=x) m
    where m.last_at is not null and p_effective_at<=m.last_at) then
    raise exception 'tax_assignment_effective_date_must_follow_existing_history' using errcode='23514';
  end if;
  v_hash:=catalog.tax_preview_hash(p_product_ids,p_category_code,p_rate,p_reason_code,p_reason_text,p_effective_at);
  select jsonb_agg(jsonb_build_object('id',p.id,'sku',p.sku,'name_ar',p.name_ar,'name_en',p.name_en,
    'current_category',a.category_code,'current_rate',a.rate,'current_reason_code',a.reason_code,
    'current_effective_at',a.effective_at,'new_category',p_category_code,'new_rate',p_rate,
    'new_reason_code',p_reason_code,'effective_at',p_effective_at) order by p.name_en)
    into v_products
    from catalog.products p join lateral (select * from catalog.product_tax_assignments a
      where a.product_id=p.id and a.effective_at<=now() order by a.effective_at desc limit 1) a on true
    where p.id=any(p_product_ids);
  return jsonb_build_object('count',v_count,'products',coalesce(v_products,'[]'::jsonb),
    'preview_sha256',v_hash,'effective_at',p_effective_at,
    'requires_owner_approval',p_category_code<>'S');
end
$fn$;

create or replace function public.admin_confirm_product_tax_assignment(
  p_product_ids uuid[],p_category_code text,p_rate numeric,p_reason_code text,
  p_reason_text text,p_effective_at timestamptz,p_preview_sha256 text
)
returns integer language plpgsql security definer set search_path=''
as $fn$
declare p_id uuid; v_previous jsonb; v_assignment catalog.product_tax_assignments%rowtype;
  v_hash text; v_prior_at timestamptz; v_count integer:=0;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.manages_all_branches() then
    raise exception 'tax_configuration_permission_required' using errcode='42501';
  end if;
  perform catalog.validate_tax_assignment(p_category_code,p_rate,p_reason_code,p_reason_text);
  if p_product_ids is null or cardinality(p_product_ids) not between 1 and 500
     or p_effective_at is null or p_effective_at<now()-interval '1 minute'
     or cardinality(p_product_ids)<>(select count(distinct x) from unnest(p_product_ids) x) then
    raise exception 'invalid_tax_assignment_confirmation' using errcode='22023';
  end if;
  if p_category_code<>'S' and not exists(
    select 1 from identity.staff_members sm join identity.staff_roles sr on sr.staff_id=sm.id
    join identity.roles r on r.id=sr.role_id
    where sm.user_id=auth.uid() and sm.status='active' and r.code='owner'
  ) then raise exception 'owner_tax_classification_approval_required' using errcode='42501'; end if;
  v_hash:=catalog.tax_preview_hash(p_product_ids,p_category_code,p_rate,p_reason_code,p_reason_text,p_effective_at);
  if p_preview_sha256 is distinct from v_hash then
    raise exception 'tax_assignment_preview_changed' using errcode='40001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('product-tax:'||array_to_string(
    array(select x::text from unnest(p_product_ids) x order by x::text),','),0));
  foreach p_id in array p_product_ids loop
    if not exists(select 1 from catalog.products where id=p_id) then
      raise exception 'tax_assignment_product_not_found' using errcode='P0002';
    end if;
    select max(a.effective_at) into v_prior_at from catalog.product_tax_assignments a where a.product_id=p_id;
    if v_prior_at is not null and p_effective_at<=v_prior_at then
      raise exception 'tax_assignment_effective_date_must_follow_existing_history' using errcode='23514';
    end if;
    select jsonb_build_object('category_code',a.category_code,'rate',a.rate,
      'reason_code',a.reason_code,'reason_text',a.reason_text,'effective_at',a.effective_at)
      into v_previous from catalog.product_tax_assignments a
      where a.product_id=p_id and a.effective_at<=now()
      order by a.effective_at desc limit 1;
    insert into catalog.product_tax_assignments(product_id,category_code,rate,reason_code,
      reason_text,effective_at,created_by)
    values(p_id,p_category_code,p_rate,p_reason_code,nullif(btrim(p_reason_text),''),p_effective_at,auth.uid())
    returning * into v_assignment;
    insert into catalog.product_tax_assignment_audit(product_id,assignment_id,prior_assignment,
      new_assignment,actor_id)
    values(p_id,v_assignment.id,v_previous,jsonb_build_object('category_code',p_category_code,
      'rate',p_rate,'reason_code',p_reason_code,'reason_text',nullif(btrim(p_reason_text),''),
      'effective_at',p_effective_at),auth.uid());
    v_count:=v_count+1;
  end loop;
  return v_count;
end
$fn$;

create or replace function public.admin_save_tax_charge_assignment(
  p_charge_code text,p_category_code text,p_rate numeric,p_reason_code text,
  p_reason_text text,p_effective_at timestamptz default now()
)
returns jsonb language plpgsql security definer set search_path=''
as $fn$
declare result jsonb; v_last timestamptz; v_id uuid;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.manages_all_branches() then
    raise exception 'tax_configuration_permission_required' using errcode='42501';
  end if;
  if p_charge_code is null or p_charge_code !~ '^[a-z][a-z0-9_]{1,63}$'
     or p_effective_at is null or p_effective_at<now()-interval '1 minute' then
    raise exception 'invalid_tax_charge_assignment' using errcode='22023';
  end if;
  perform catalog.validate_tax_assignment(p_category_code,p_rate,p_reason_code,p_reason_text);
  if p_category_code<>'S' and not exists(
    select 1 from identity.staff_members sm join identity.staff_roles sr on sr.staff_id=sm.id
    join identity.roles r on r.id=sr.role_id
    where sm.user_id=auth.uid() and sm.status='active' and r.code='owner'
  ) then raise exception 'owner_tax_classification_approval_required' using errcode='42501'; end if;
  perform pg_advisory_xact_lock(hashtextextended('charge-tax:'||p_charge_code,0));
  select max(a.effective_at) into v_last from catalog.tax_charge_assignments a where a.charge_code=p_charge_code;
  if v_last is not null and p_effective_at<=v_last then
    raise exception 'tax_assignment_effective_date_must_follow_existing_history' using errcode='23514';
  end if;
  insert into catalog.tax_charge_assignments(charge_code,category_code,rate,reason_code,
    reason_text,effective_at,created_by)
  values(p_charge_code,p_category_code,p_rate,p_reason_code,nullif(btrim(p_reason_text),''),p_effective_at,auth.uid())
  returning id into v_id;
  select catalog.tax_charge_at(p_charge_code,p_effective_at) into result;
  perform identity.audit('catalog.tax_charge_assignment.create','tax_charge',v_id,null,result,null);
  return result;
end
$fn$;

revoke all on function public.admin_product_tax_workspace(uuid[]) from public,anon;
revoke all on function public.admin_preview_product_tax_assignment(uuid[],text,numeric,text,text,timestamptz) from public,anon;
revoke all on function public.admin_confirm_product_tax_assignment(uuid[],text,numeric,text,text,timestamptz,text) from public,anon;
revoke all on function public.admin_save_tax_charge_assignment(text,text,numeric,text,text,timestamptz) from public,anon;
grant execute on function public.admin_product_tax_workspace(uuid[]) to authenticated;
grant execute on function public.admin_preview_product_tax_assignment(uuid[],text,numeric,text,text,timestamptz) to authenticated;
grant execute on function public.admin_confirm_product_tax_assignment(uuid[],text,numeric,text,text,timestamptz,text) to authenticated;
grant execute on function public.admin_save_tax_charge_assignment(text,text,numeric,text,text,timestamptz) to authenticated;

create or replace function orders.snapshot_order_item_tax()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_at timestamptz;
begin
  if new.product_id is null then
    raise exception 'product_tax_assignment_required_for_order_line' using errcode='23514';
  end if;
  select o.placed_at into v_at from orders.orders o where o.id=new.order_id;
  if v_at is null then raise exception 'order_tax_snapshot_missing' using errcode='23514'; end if;
  new.tax_snapshot:=catalog.product_tax_at(new.product_id,v_at);
  return new;
end
$fn$;
drop trigger if exists tr_order_items_snapshot_tax on orders.order_items;
create trigger tr_order_items_snapshot_tax before insert on orders.order_items
for each row execute function orders.snapshot_order_item_tax();
revoke all on function orders.snapshot_order_item_tax() from public,anon,authenticated;

create or replace function orders.protect_order_item_tax_snapshot()
returns trigger language plpgsql set search_path=''
as $fn$
begin
  if old.tax_snapshot is distinct from new.tax_snapshot
     and current_setting('app.product_tax_engine',true) is distinct from 'on' then
    raise exception 'order_item_tax_snapshot_is_immutable' using errcode='23514';
  end if;
  return new;
end
$fn$;
drop trigger if exists tr_order_items_tax_snapshot_immutable on orders.order_items;
create trigger tr_order_items_tax_snapshot_immutable before update on orders.order_items
for each row execute function orders.protect_order_item_tax_snapshot();

create or replace function orders.apply_order_product_tax(p_order_id uuid)
returns void language plpgsql security definer set search_path=''
as $fn$
declare
  v_order orders.orders%rowtype;
  v_brand core.brands%rowtype;
  v_lines jsonb;
  v_charges jsonb:='[]'::jsonb;
  v_tax jsonb;
  v_charge_tax jsonb;
  v_prior_guc text;
  v_rate numeric;
  v_line jsonb;
  v_item_id uuid;
begin
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found then return; end if;
  select * into v_brand from core.brands order by created_at limit 1;
  if not found or v_brand.tax_registration_status<>'registered' then return; end if;
  select jsonb_agg(jsonb_build_object('order_item_id',oi.id,'product_id',oi.product_id,
      'line_total',oi.line_total,'line_discount',0) order by oi.created_at,oi.id)
    into v_lines from orders.order_items oi where oi.order_id=p_order_id;
  if coalesce(jsonb_array_length(v_lines),0)=0 then
    raise exception 'order_has_no_taxable_lines' using errcode='23514';
  end if;
  if v_order.delivery_fee>0 then
    v_charge_tax:=catalog.tax_charge_at('delivery_fee',v_order.placed_at);
    if v_charge_tax is null then
      raise exception 'delivery_fee_tax_configuration_required' using errcode='23514';
    end if;
    v_charges:=jsonb_build_array(jsonb_build_object('code','delivery_fee','amount',v_order.delivery_fee));
  end if;
  v_tax:=orders.calculate_tax_breakdown(v_lines,v_order.discount_total,v_charges,
    coalesce(v_order.tax_included_snapshot,v_brand.tax_included),v_order.placed_at);
  v_prior_guc:=current_setting('app.product_tax_engine',true);
  perform set_config('app.product_tax_engine','on',true);
  for v_line in select value from jsonb_array_elements(v_tax->'lines') loop
    v_item_id:=nullif(v_line->>'order_item_id','')::uuid;
    update orders.order_items set tax_snapshot=v_line
     where id=v_item_id and order_id=p_order_id;
  end loop;
  select max((value->>'rate')::numeric) into v_rate
    from jsonb_array_elements(v_tax->'breakdown') where value->>'category_code'='S';
  update orders.orders set
    taxable_base=(v_tax->>'taxable_base')::numeric,
    vat_amount=(v_tax->>'vat_amount')::numeric,
    tax_total=(v_tax->>'tax_total')::numeric,
    grand_total=(v_tax->>'grand_total')::numeric,
    tax_rate_snapshot=v_rate,
    tax_included_snapshot=(v_tax->>'tax_included')::boolean,
    tax_registration_status_snapshot='registered',
    tax_treatment_snapshot='standard',
    product_tax_breakdown_snapshot=v_tax,
    tax_calculated_at=now()
  where id=p_order_id;
  perform set_config('app.product_tax_engine',coalesce(v_prior_guc,''),true);
end
$fn$;
revoke all on function orders.apply_order_product_tax(uuid) from public,anon,authenticated;
grant execute on function orders.apply_order_product_tax(uuid) to service_role;

create or replace function orders.recalculate_tax_after_item_insert()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_order_id uuid;
begin
  if current_setting('app.product_tax_engine',true)='on' then return null; end if;
  for v_order_id in select distinct order_id from inserted_tax_items loop
    perform orders.apply_order_product_tax(v_order_id);
  end loop;
  return null;
end
$fn$;
drop trigger if exists zz_order_items_tax_insert on orders.order_items;
create trigger zz_order_items_tax_insert after insert on orders.order_items
referencing new table as inserted_tax_items for each statement
execute function orders.recalculate_tax_after_item_insert();
revoke all on function orders.recalculate_tax_after_item_insert() from public,anon,authenticated;

create or replace function orders.recalculate_tax_after_item_update()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_order_id uuid;
begin
  if current_setting('app.product_tax_engine',true)='on' then return null; end if;
  for v_order_id in select order_id from old_tax_items union select order_id from new_tax_items loop
    perform orders.apply_order_product_tax(v_order_id);
  end loop;
  return null;
end
$fn$;
drop trigger if exists zz_order_items_tax_update on orders.order_items;
create trigger zz_order_items_tax_update after update on orders.order_items
referencing old table as old_tax_items new table as new_tax_items for each statement
execute function orders.recalculate_tax_after_item_update();
revoke all on function orders.recalculate_tax_after_item_update() from public,anon,authenticated;

create or replace function orders.recalculate_tax_after_item_delete()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_order_id uuid;
begin
  if current_setting('app.product_tax_engine',true)='on' then return null; end if;
  for v_order_id in select distinct order_id from deleted_tax_items loop
    perform orders.apply_order_product_tax(v_order_id);
  end loop;
  return null;
end
$fn$;
drop trigger if exists zz_order_items_tax_delete on orders.order_items;
create trigger zz_order_items_tax_delete after delete on orders.order_items
referencing old table as deleted_tax_items for each statement
execute function orders.recalculate_tax_after_item_delete();
revoke all on function orders.recalculate_tax_after_item_delete() from public,anon,authenticated;

-- Preserve the existing seller/branch snapshots. When the line engine has
-- already built its immutable breakdown, skip the legacy one-rate overwrite.
do $migration$
declare
  src text;
  anchor text:='begin'||chr(10)||
    '  select * into v_brand from core.brands order by created_at limit 1;';
  phase13_anchor text:='begin'||chr(10)||
    '  select * into v_branch from core.branches where id=new.branch_id;';
begin
  src:=pg_get_functiondef('orders.snapshot_order_tax()'::regprocedure);
  if position(anchor in src)>0 then
    src:=replace(src,anchor,'begin'||chr(10)||
      '  if current_setting(''app.product_tax_engine'',true)=''on'' and new.product_tax_breakdown_snapshot is not null then return new; end if;'||chr(10)||
      '  select * into v_brand from core.brands order by created_at limit 1;');
  elsif position(phase13_anchor in src)>0
        and position('payments.phase13_test_seller_profiles%rowtype' in src)>0 then
    -- The Phase 1.3 test-isolation migration adds a dedicated test identity
    -- branch to this trigger. Preserve that path while placing the same
    -- immutable-breakdown guard before any legacy snapshot work.
    src:=replace(src,phase13_anchor,'begin'||chr(10)||
      '  if current_setting(''app.product_tax_engine'',true)=''on'' and new.product_tax_breakdown_snapshot is not null then return new; end if;'||chr(10)||
      '  select * into v_branch from core.branches where id=new.branch_id;');
  else
    raise exception 'Review orders.snapshot_order_tax before installing product tax engine';
  end if;
  execute src;
end
$migration$;

-- The invoice is assembled after payment from frozen order lines. Zip each
-- rendered line with its stored tax snapshot and re-hash the final JSON.
create or replace function orders.attach_invoice_line_tax_snapshot()
returns trigger language plpgsql security definer set search_path=''
as $fn$
declare v_lines jsonb; v_breakdown jsonb;
begin
  if new.order_id is null then return new; end if;
  select o.product_tax_breakdown_snapshot into v_breakdown
    from orders.orders o where o.id=new.order_id;
  if v_breakdown is null then return new; end if;
  if jsonb_array_length(coalesce(new.snapshot->'lines','[]'::jsonb)) <>
     (select count(*) from orders.order_items oi where oi.order_id=new.order_id) then
    raise exception 'invoice_line_tax_snapshot_mismatch' using errcode='23514';
  end if;
  select jsonb_agg(l.line||jsonb_build_object('tax_snapshot',oi.tax_snapshot)
    order by l.ordinality) into v_lines
  from jsonb_array_elements(new.snapshot->'lines') with ordinality l(line,ordinality)
  join (select row_number() over(order by oi.created_at,oi.id) ord,oi.tax_snapshot
        from orders.order_items oi where oi.order_id=new.order_id) oi
    on oi.ord=l.ordinality;
  new.snapshot:=jsonb_set(new.snapshot,'{lines}',coalesce(v_lines,'[]'::jsonb),true);
  new.snapshot:=new.snapshot||jsonb_build_object('tax_breakdown',v_breakdown);
  new.snapshot_sha256:=encode(extensions.digest(convert_to(new.snapshot::text,'UTF8'),'sha256'),'hex');
  return new;
end
$fn$;
drop trigger if exists zzz_invoice_attach_tax_snapshot on orders.invoices;
create trigger zzz_invoice_attach_tax_snapshot before insert on orders.invoices
for each row execute function orders.attach_invoice_line_tax_snapshot();
revoke all on function orders.attach_invoice_line_tax_snapshot() from public,anon,authenticated;

-- The legacy quote remains responsible for cart repricing, coupons, delivery
-- coverage and minimums. Replace only the single-rate total with this engine.
create or replace function public.quote_checkout(
  p_branch_id uuid,p_lines jsonb,p_fulfillment_type text,
  p_delivery_zone_id uuid default null,p_coupon_code text default null,
  p_address_id uuid default null
)
returns table(subtotal numeric,discount_total numeric,delivery_fee numeric,
  tax_total numeric,grand_total numeric,currency_code text,product_discount_total numeric)
language plpgsql security definer set search_path=''
as $fn$
declare
  v_quote record;
  v_cart_id uuid;
  v_brand core.brands%rowtype;
  v_lines jsonb;
  v_charges jsonb:='[]'::jsonb;
  v_tax jsonb;
  v_old record;
begin
  select * into v_quote from public.quote_checkout_legacy(
    p_branch_id,p_lines,p_fulfillment_type,p_delivery_zone_id,p_coupon_code,p_address_id);
  select * into v_brand from core.brands order by created_at limit 1;
  if not found or v_brand.tax_registration_status<>'registered' then
    select * into v_old from orders.calculate_vat_amounts(v_quote.subtotal,
      v_quote.discount_total,v_quote.delivery_fee,coalesce(v_brand.tax_rate,0),
      coalesce(v_brand.tax_included,false),coalesce(v_brand.delivery_fee_taxable,false));
    return query select v_quote.subtotal,v_quote.discount_total,v_quote.delivery_fee,
      v_old.vat_amount,v_old.grand_total,v_quote.currency_code,v_quote.product_discount_total;
    return;
  end if;
  select c.id into v_cart_id from orders.carts c
   where c.user_id=auth.uid() and c.branch_id=p_branch_id and c.status='active'
   order by c.created_at desc limit 1;
  if v_cart_id is null then raise exception 'checkout_cart_unavailable' using errcode='40001'; end if;
  select jsonb_agg(jsonb_build_object('product_id',ci.product_id,'line_total',ci.line_total)
    order by ci.created_at,ci.id) into v_lines from orders.cart_items ci where ci.cart_id=v_cart_id;
  if v_quote.delivery_fee>0 then
    if catalog.tax_charge_at('delivery_fee',now()) is null then
      raise exception 'delivery_fee_tax_configuration_required' using errcode='23514';
    end if;
    v_charges:=jsonb_build_array(jsonb_build_object('code','delivery_fee','amount',v_quote.delivery_fee));
  end if;
  v_tax:=orders.calculate_tax_breakdown(v_lines,v_quote.discount_total,v_charges,
    v_brand.tax_included,now());
  return query select v_quote.subtotal,v_quote.discount_total,v_quote.delivery_fee,
    (v_tax->>'vat_amount')::numeric,(v_tax->>'grand_total')::numeric,
    v_quote.currency_code,v_quote.product_discount_total;
end
$fn$;
revoke all on function public.quote_checkout(uuid,jsonb,text,uuid,text,uuid) from public,anon;
grant execute on function public.quote_checkout(uuid,jsonb,text,uuid,text,uuid) to authenticated,service_role;

notify pgrst,'reload schema';
commit;


