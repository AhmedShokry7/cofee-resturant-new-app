-- Minimal stand-ins for the app schemas. No production data.
create role authenticated;
create role anon;
create role service_role;
create schema orders;
create schema auth;
create schema identity;
create schema payments;
create schema core;
create schema catalog;
create table orders.invoices(id uuid primary key,branch_id uuid,issued_at timestamptz default now(),invoice_number text,invoice_type text,test_only boolean default false,snapshot jsonb,zatca_status text default 'not_submitted',
order_id uuid,status text default 'issued',test_run_id uuid,currency_code text default 'SAR',snapshot_sha256 text);
create table orders.invoice_adjustments(id uuid primary key,invoice_id uuid,issued_at timestamptz default now(),adjustment_number text,adjustment_type text,currency_code text,amount numeric,vat_amount numeric,reason text);
create table orders.invoice_documents(invoice_id uuid,status text);
alter table orders.invoices enable row level security;
create table orders.orders(id uuid,user_id uuid,branch_id uuid,payment_status text,seller_snapshot jsonb,vat_amount numeric,taxable_base numeric,tax_rate_snapshot numeric,subtotal numeric,product_discount_total numeric,discount_total numeric,tax_registration_status_snapshot text,tax_included_snapshot boolean,tax_total numeric default 0,grand_total numeric default 0,delivery_fee numeric default 0,placed_at timestamptz default now(),tax_treatment_snapshot text,tax_configuration_version_snapshot integer,tax_calculated_at timestamptz,delivery_fee_taxable_snapshot boolean);
create table core.branches(id uuid primary key,name_ar text,name_en text,legal_name text,vat_number text,address_ar text,address_en text,address text,phone text,
 code text,is_active boolean default true,updated_at timestamptz default now());
create table core.brands(id uuid primary key,tax_registration_status text,tax_rate numeric,tax_included boolean default true,delivery_fee_taxable boolean default false,created_at timestamptz default now());
create table catalog.products(id uuid primary key,sku text,name_ar text,name_en text);
create table orders.order_items(id uuid primary key default gen_random_uuid(),order_id uuid not null,product_id uuid,product_name_ar text default '',product_name_en text default '',sku_snapshot text default '',option_group_name_ar text default '',option_group_name_en text default '',unit_price numeric default 0,quantity integer default 1,line_total numeric default 0,product_discount_total numeric default 0,created_at timestamptz default now());
create function orders.snapshot_order_tax() returns trigger language plpgsql security definer set search_path='' as $$
declare v_brand core.brands%rowtype;
begin
  select * into v_brand from core.brands order by created_at limit 1;
  return new;
end $$;
create function orders.issue_invoice_for_order(uuid) returns uuid language sql as $$select $1$$;
create function auth.uid() returns uuid language sql as $$select nullif(current_setting('test.uid',true),'')::uuid$$;
create function identity.is_staff() returns boolean language sql as $$select true$$;
create function identity.has_permission(text) returns boolean language sql as $$select true$$;
create function identity.manages_all_branches() returns boolean language sql as $$select true$$;
create function identity.can_manage_branch(uuid) returns boolean language sql as $$select $1=auth.uid()$$;
create schema extensions;
create extension pgcrypto with schema extensions;
alter table orders.orders add column order_number text;
create table payments.payment_refunds(
  id uuid primary key default extensions.gen_random_uuid(),
  payment_transaction_id uuid,
  order_id uuid,
  provider text not null default 'moyasar',
  provider_refund_id text,
  idempotency_key text not null default 'fixture',
  requested_amount numeric not null default 0,
  confirmed_amount numeric,
  currency_code text not null default 'SAR',
  reason text not null default 'fixture',
  status text not null default 'pending',
  requested_by uuid,
  requested_at timestamptz not null default now(),
  completed_at timestamptz,
  provider_metadata jsonb not null default '{}'::jsonb
);
alter table orders.invoice_adjustments alter column id set default gen_random_uuid(),
 add column payment_refund_id uuid unique,add column snapshot jsonb,add column snapshot_sha256 text,add column created_by uuid;
alter table orders.invoice_adjustments enable row level security;
create sequence orders.adjustment_number_seq;
create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select null::void$$;
create table identity.staff_members(id uuid primary key,user_id uuid,status text);
create table identity.roles(id uuid primary key,code text);
create table identity.staff_roles(staff_id uuid,role_id uuid);
-- Only the checkout dependency is substituted. Use a fixture snapshot as the order input.
create function public.admin_pos_place_table_order(uuid,jsonb,text,uuid,text,uuid,text,uuid,jsonb)
returns jsonb language plpgsql as $$
begin
 if not exists(select 1 from orders.orders where id=$5::uuid) then
  insert into orders.orders(id,user_id,branch_id,payment_status,seller_snapshot,vat_amount,tax_registration_status_snapshot)
  values($5::uuid,$1,$1,'paid',$2->'seller',15,'registered');
  insert into orders.invoices(id,order_id,branch_id,invoice_number,invoice_type,snapshot)
  values($5::uuid,$5::uuid,$1,'TEST-'||left($5,8),'simplified',$2);
 end if;
 return payments.pos_invoice_summary($5::uuid)||jsonb_build_object('order_id',$5);
end $$;
