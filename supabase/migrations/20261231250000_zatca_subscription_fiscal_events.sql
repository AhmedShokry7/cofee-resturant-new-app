-- Subscription fiscal lifecycle, routed through the existing invoice and EGS
-- queues. Policy and legal treatment stay explicit; no VAT defaults are added.
begin;

alter table subscriptions.subscriptions
  add column if not exists fiscal_branch_id uuid references core.branches(id) on delete restrict,
  add column if not exists fiscal_event_kind text not null default 'initial_purchase'
    check (fiscal_event_kind in ('initial_purchase','renewal','upgrade','downgrade','price_adjustment')),
  add column if not exists fiscal_source_subscription_id uuid
    references subscriptions.subscriptions(id) on delete restrict,
  add column if not exists fiscal_base_amount numeric(12,2)
    check (fiscal_base_amount is null or fiscal_base_amount >= 0),
  add column if not exists fiscal_discount_amount numeric(12,2) not null default 0
    check (fiscal_discount_amount >= 0),
  add column if not exists fiscal_discount_reason text,
  add column if not exists invoice_buyer_snapshot jsonb
    check (invoice_buyer_snapshot is null or jsonb_typeof(invoice_buyer_snapshot)='object');

alter table payments.payment_transactions
  add column if not exists zatca_environment text
    check (zatca_environment is null or zatca_environment in ('sandbox','simulation','production'));

create function public.reserve_moyasar_subscription_attempt(
  p_user_id uuid,p_payment_id uuid,p_subscription_id uuid,p_amount numeric,
  p_currency_code text,p_zatca_environment text
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare owner_id uuid; subscription_status text; tx payments.payment_transactions%rowtype;
begin
  if auth.role()<>'service_role' then raise exception 'service role required' using errcode='42501'; end if;
  if p_user_id is null or p_payment_id is null or p_subscription_id is null or
     p_amount is null or p_amount<=0 or p_currency_code !~ '^[A-Z]{3}$' or
     p_zatca_environment is distinct from 'production' then
    raise exception 'invalid production subscription payment reservation' using errcode='22023'; end if;
  select user_id,status into owner_id,subscription_status
    from subscriptions.subscriptions where id=p_subscription_id for update;
  if owner_id is distinct from p_user_id or subscription_status is distinct from 'pending_payment' then
    raise exception 'subscription is not payable by this customer' using errcode='23514'; end if;
  select * into tx from payments.payment_transactions
    where provider='moyasar' and subscription_id=p_subscription_id
      and status in ('pending','authorized','captured')
    order by created_at asc limit 1 for update;
  if found then
    return jsonb_build_object('payment_id',tx.provider_reference,'status',tx.status,
      'amount',tx.amount,'currency_code',tx.currency_code,'reused',true,
      'same_price',tx.amount=p_amount and tx.currency_code=p_currency_code
        and tx.zatca_environment=p_zatca_environment);
  end if;
  insert into payments.payment_transactions(id,order_id,subscription_id,provider,provider_reference,
      amount,currency_code,status,verified_by_server,zatca_environment)
    values(extensions.gen_random_uuid(),null,p_subscription_id,'moyasar',p_payment_id::text,p_amount,p_currency_code,
      'pending',false,p_zatca_environment);
  return jsonb_build_object('payment_id',p_payment_id,'status','pending','amount',p_amount,
    'currency_code',p_currency_code,'reused',false,'same_price',true);
end $$;
revoke all on function public.reserve_moyasar_subscription_attempt(uuid,uuid,uuid,numeric,text,text)
  from public,anon,authenticated;
grant execute on function public.reserve_moyasar_subscription_attempt(uuid,uuid,uuid,numeric,text,text)
  to service_role;

alter table orders.invoices
  alter column order_id drop not null,
  add column if not exists subscription_id uuid references subscriptions.subscriptions(id) on delete restrict,
  add column if not exists subscription_payment_transaction_id uuid
    references payments.payment_transactions(id) on delete restrict,
  add column if not exists subscription_fiscal_event_id uuid,
  add column if not exists zatca_environment text
    check (zatca_environment is null or zatca_environment in ('sandbox','simulation','production'));

do $invoice_origin_constraint$
begin
  if not exists (select 1 from pg_constraint where conname='invoice_exactly_one_origin'
    and conrelid='orders.invoices'::regclass) then
    alter table orders.invoices add constraint invoice_exactly_one_origin check (
      (order_id is not null and subscription_id is null and subscription_payment_transaction_id is null and subscription_fiscal_event_id is null)
      or (order_id is null and subscription_id is not null and subscription_payment_transaction_id is not null and subscription_fiscal_event_id is not null)
    );
  end if;
end
$invoice_origin_constraint$;
create unique index if not exists uq_subscription_payment_invoice
  on orders.invoices(subscription_payment_transaction_id) where subscription_payment_transaction_id is not null;
create unique index if not exists uq_subscription_fiscal_event_invoice
  on orders.invoices(subscription_fiscal_event_id) where subscription_fiscal_event_id is not null;

create table if not exists einvoice.subscription_tax_policies (
  id uuid primary key default extensions.gen_random_uuid(),
  plan_id uuid not null references subscriptions.plans(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  environment text not null check (environment in ('sandbox','simulation','production')),
  event_kind text not null check (event_kind in ('initial_purchase','renewal','upgrade','downgrade','price_adjustment')),
  category_code text not null check (category_code in ('S','Z','E','O')),
  rate numeric(5,2) not null check (rate between 0 and 100),
  reason_code text,
  reason_text text,
  tax_included boolean not null,
  charge_code text not null unique check (charge_code ~ '^sub_[0-9a-f]{32}$'),
  approval_status text not null default 'draft' check (approval_status in ('draft','approved','rejected')),
  advisor_approval_reference text,
  effective_at timestamptz not null,
  approved_at timestamptz,
  created_by uuid references auth.users(id) on delete set null,
  approved_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  check ((approval_status='approved')=(approved_at is not null and approved_by is not null and advisor_approval_reference is not null))
);
create index if not exists ix_subscription_tax_policy_route
  on einvoice.subscription_tax_policies(plan_id,event_kind,environment,effective_at desc)
  where approval_status='approved';
alter table einvoice.subscription_tax_policies enable row level security;
revoke all on einvoice.subscription_tax_policies from public,anon,authenticated,service_role,zatca_worker;

create table if not exists einvoice.subscription_fiscal_events (
  id uuid primary key default extensions.gen_random_uuid(),
  payment_transaction_id uuid not null unique references payments.payment_transactions(id) on delete restrict,
  subscription_id uuid not null references subscriptions.subscriptions(id) on delete restrict,
  plan_id uuid not null references subscriptions.plans(id) on delete restrict,
  branch_id uuid references core.branches(id) on delete restrict,
  environment text check (environment is null or environment in ('sandbox','simulation','production')),
  event_kind text not null check (event_kind in ('initial_purchase','renewal','upgrade','downgrade','price_adjustment')),
  policy_id uuid references einvoice.subscription_tax_policies(id) on delete restrict,
  status text not null check (status in ('payment_pending','payment_failed','policy_pending','route_pending','seller_pending','buyer_pending','payment_mismatch','issued','review')),
  list_amount numeric(12,2) not null check (list_amount >= 0),
  discount_amount numeric(12,2) not null default 0 check (discount_amount >= 0),
  paid_amount numeric(12,2) not null check (paid_amount > 0),
  invoice_id uuid unique references orders.invoices(id) on delete restrict,
  error_code text,
  snapshot jsonb not null default '{}'::jsonb check (jsonb_typeof(snapshot)='object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (discount_amount <= list_amount),
  check ((status='issued')=(invoice_id is not null))
);
create index if not exists ix_subscription_fiscal_events_branch_time
  on einvoice.subscription_fiscal_events(branch_id,created_at desc);
alter table orders.invoices add constraint invoices_subscription_event_fk
  foreign key(subscription_fiscal_event_id) references einvoice.subscription_fiscal_events(id) on delete restrict;
alter table einvoice.subscription_fiscal_events enable row level security;
revoke all on einvoice.subscription_fiscal_events from public,anon,authenticated,service_role,zatca_worker;

create function einvoice.protect_subscription_fiscal_event()
returns trigger language plpgsql set search_path='' as $$
begin
  if new.payment_transaction_id is distinct from old.payment_transaction_id
    or new.subscription_id is distinct from old.subscription_id
    or new.plan_id is distinct from old.plan_id
    or new.event_kind is distinct from old.event_kind
    or new.list_amount is distinct from old.list_amount
    or new.discount_amount is distinct from old.discount_amount
    or new.paid_amount is distinct from old.paid_amount
    or (old.invoice_id is not null and new.invoice_id is distinct from old.invoice_id)
    or (old.policy_id is not null and new.policy_id is distinct from old.policy_id)
    or (old.snapshot <> '{}'::jsonb and new.snapshot is distinct from old.snapshot) then
    raise exception 'subscription_fiscal_event_identity_is_immutable' using errcode='23514';
  end if;
  new.updated_at:=now();
  return new;
end $$;
create trigger tr_protect_subscription_fiscal_event before update on einvoice.subscription_fiscal_events
for each row execute function einvoice.protect_subscription_fiscal_event();
revoke all on function einvoice.protect_subscription_fiscal_event() from public,anon,authenticated;

-- Let the unified tax calculator process a charge-only document such as a
-- membership service. The same category rounding code still owns the result.
do $charge_only_tax$
declare source text; anchor text;
begin
  source:=pg_get_functiondef('orders.calculate_tax_breakdown(jsonb,numeric,jsonb,boolean,timestamptz)'::regprocedure);
  anchor:='if jsonb_typeof(p_lines) is distinct from ''array'' or jsonb_array_length(p_lines)=0'||chr(10)||
    '     or jsonb_typeof(coalesce(p_charges,''[]''::jsonb)) is distinct from ''array'''||chr(10)||
    '     or p_effective_at is null or p_tax_included is null'||chr(10)||
    '     or p_invoice_discount is null or p_invoice_discount<0'||chr(10)||
    '     or p_invoice_discount<>round(p_invoice_discount,2) then';
  if position(anchor in source)=0 then raise exception 'review unified tax calculator before adding subscription service rows'; end if;
  source:=replace(source,anchor,
    'if jsonb_typeof(p_lines) is distinct from ''array'' or'||chr(10)||
    '     (jsonb_array_length(p_lines)=0 and jsonb_array_length(coalesce(p_charges,''[]''::jsonb))=0)'||chr(10)||
    '     or jsonb_typeof(coalesce(p_charges,''[]''::jsonb)) is distinct from ''array'''||chr(10)||
    '     or p_effective_at is null or p_tax_included is null'||chr(10)||
    '     or p_invoice_discount is null or p_invoice_discount<0'||chr(10)||
    '     or p_invoice_discount<>round(p_invoice_discount,2) then');
  execute source;
end
$charge_only_tax$;

create function public.admin_save_subscription_tax_policy(
  p_plan_id uuid,p_branch_id uuid,p_environment text,p_event_kind text,
  p_category_code text,p_rate numeric,p_reason_code text,p_reason_text text,
  p_tax_included boolean,p_effective_at timestamptz default now()
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare policy_id uuid; route text;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.can_manage_branch(p_branch_id) then
    raise exception 'subscription_tax_policy_permission_required' using errcode='42501';
  end if;
  if p_environment not in ('sandbox','simulation','production') or
     p_event_kind not in ('initial_purchase','renewal','upgrade','downgrade','price_adjustment') or
     p_tax_included is null or p_effective_at is null or p_effective_at<now()-interval '1 minute' then
    raise exception 'invalid_subscription_tax_policy' using errcode='22023';
  end if;
  if not exists(select 1 from subscriptions.plans where id=p_plan_id) then
    raise exception 'subscription_plan_not_found' using errcode='P0002';
  end if;
  perform catalog.validate_tax_assignment(p_category_code,p_rate,p_reason_code,p_reason_text);
  route:='sub_'||replace(extensions.gen_random_uuid()::text,'-','');
  insert into einvoice.subscription_tax_policies(plan_id,branch_id,environment,event_kind,
      category_code,rate,reason_code,reason_text,tax_included,charge_code,effective_at,created_by)
    values(p_plan_id,p_branch_id,p_environment,p_event_kind,p_category_code,p_rate,
      p_reason_code,nullif(btrim(p_reason_text),''),p_tax_included,route,p_effective_at,auth.uid())
    returning id into policy_id;
  perform identity.audit('einvoice.subscription_tax_policy.save','subscription_tax_policy',policy_id,
    null,jsonb_build_object('plan_id',p_plan_id,'branch_id',p_branch_id,'environment',p_environment,
      'event_kind',p_event_kind,'category_code',p_category_code,'rate',p_rate,
      'reason_code',p_reason_code,'tax_included',p_tax_included,'approval_status','draft'),p_branch_id);
  return jsonb_build_object('id',policy_id,'approval_status','draft','requires_tax_advisor_approval',true);
end $$;

create function public.admin_approve_subscription_tax_policy(p_policy_id uuid,p_advisor_approval_reference text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p einvoice.subscription_tax_policies%rowtype; v_effective_at timestamptz;
begin
  select * into p from einvoice.subscription_tax_policies where id=p_policy_id for update;
  if not found then raise exception 'subscription_tax_policy_not_found' using errcode='P0002'; end if;
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('settings.write')
    or not identity.can_manage_branch(p.branch_id) or not einvoice.is_current_owner() then
    raise exception 'owner_tax_policy_approval_required' using errcode='42501';
  end if;
  if nullif(btrim(coalesce(p_advisor_approval_reference,'')),'') is null
     or length(btrim(p_advisor_approval_reference))>240 then
    raise exception 'tax_advisor_approval_reference_required' using errcode='22023';
  end if;
  if p.approval_status='approved' then
    return jsonb_build_object('id',p.id,'approval_status','approved','reused',true);
  end if;
  v_effective_at:=greatest(p.effective_at,now());
  perform catalog.validate_tax_assignment(p.category_code,p.rate,p.reason_code,p.reason_text);
  insert into catalog.tax_charge_assignments(charge_code,category_code,rate,reason_code,
      reason_text,effective_at,created_by)
      values(p.charge_code,p.category_code,p.rate,p.reason_code,p.reason_text,v_effective_at,auth.uid());
  update einvoice.subscription_tax_policies set approval_status='approved',
    effective_at=v_effective_at,
    advisor_approval_reference=left(btrim(p_advisor_approval_reference),240),
    approved_at=now(),approved_by=auth.uid() where id=p.id;
  perform identity.audit('einvoice.subscription_tax_policy.approve','subscription_tax_policy',p.id,
    jsonb_build_object('approval_status',p.approval_status),
    jsonb_build_object('approval_status','approved','advisor_approval_reference',left(btrim(p_advisor_approval_reference),240)),p.branch_id);
  return jsonb_build_object('id',p.id,'approval_status','approved','reused',false);
end $$;

create function public.admin_set_subscription_price_adjustment(
  p_subscription_id uuid,p_base_amount numeric,p_discount_amount numeric,p_reason text
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare s subscriptions.subscriptions%rowtype; plan subscriptions.plans%rowtype; prior jsonb; branch_id uuid;
begin
  select * into s from subscriptions.subscriptions where id=p_subscription_id for update;
  if not found then raise exception 'subscription_not_found' using errcode='P0002'; end if;
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('subscriptions.manage') then
    raise exception 'subscriptions_manage_permission_required' using errcode='42501'; end if;
  branch_id:=s.fiscal_branch_id;
  if branch_id is null or not identity.can_manage_branch(branch_id) then
    raise exception 'subscription_branch_out_of_scope' using errcode='42501'; end if;
  if not exists(select 1 from einvoice.subscription_tax_policies p where p.plan_id=s.plan_id
      and p.branch_id=branch_id and p.event_kind='price_adjustment'
      and p.approval_status='approved' and p.effective_at<=now()) then
    raise exception 'subscription_price_adjustment_tax_policy_pending' using errcode='23514'; end if;
  if s.status<>'pending_payment' or exists(select 1 from payments.payment_transactions t
      where t.subscription_id=s.id and t.status in ('pending','authorized','captured')) then
    raise exception 'subscription_price_is_already_reserved' using errcode='23514'; end if;
  select * into strict plan from subscriptions.plans where id=s.plan_id;
  if p_base_amount is null or p_base_amount<0 or p_base_amount<>round(p_base_amount,2)
     or p_discount_amount is null or p_discount_amount<0 or p_discount_amount>p_base_amount
     or p_discount_amount<>round(p_discount_amount,2)
     or nullif(btrim(coalesce(p_reason,'')),'') is null or length(btrim(p_reason))>500 then
    raise exception 'invalid_subscription_discount' using errcode='22023'; end if;
  prior:=jsonb_build_object('base_amount',s.fiscal_base_amount,'discount_amount',s.fiscal_discount_amount,
    'reason',s.fiscal_discount_reason);
  update subscriptions.subscriptions set fiscal_event_kind='price_adjustment',fiscal_base_amount=p_base_amount,
    fiscal_discount_amount=p_discount_amount,fiscal_discount_reason=left(btrim(p_reason),500)
    where id=s.id;
  insert into subscriptions.subscription_events(subscription_id,user_id,event_type,payload)
    values(s.id,s.user_id,'billing_price_adjusted',jsonb_build_object('base_amount',p_base_amount,
      'discount_amount',p_discount_amount,'reason',left(btrim(p_reason),500),'actor_user_id',auth.uid()));
  perform identity.audit('subscription.billing.price_adjusted','subscription',s.id,prior,
    jsonb_build_object('base_amount',p_base_amount,'discount_amount',p_discount_amount,
      'reason',left(btrim(p_reason),500)),branch_id);
  return jsonb_build_object('subscription_id',s.id,'base_amount',p_base_amount,
    'discount_amount',p_discount_amount,'reused',false);
end $$;

create function public.begin_subscription_fiscal_cycle(
  p_plan_id uuid,p_branch_id uuid,p_event_kind text,p_source_subscription_id uuid,
  p_idempotency_key text,p_auto_renew boolean default false
)
returns uuid language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); result uuid; source subscriptions.subscriptions%rowtype;
  existing subscriptions.subscriptions%rowtype; target subscriptions.plans%rowtype; source_price numeric;
begin
  if uid is null then raise exception 'authentication_required' using errcode='42501'; end if;
  if p_event_kind not in ('initial_purchase','renewal','upgrade','downgrade') or p_branch_id is null or
     nullif(btrim(p_idempotency_key),'') is null or length(p_idempotency_key)>120 then
    raise exception 'invalid_subscription_cycle' using errcode='22023'; end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text||'|'||p_idempotency_key,0));
  if not exists(select 1 from core.branches b where b.id=p_branch_id and b.is_active) then
    raise exception 'subscription_branch_unavailable' using errcode='23514'; end if;
  select * into strict target from subscriptions.plans where id=p_plan_id and is_active and is_for_sale;
  if p_auto_renew and (p_event_kind<>'initial_purchase' or not target.auto_renew_supported) then
    raise exception 'subscription_auto_renew_unavailable' using errcode='23514'; end if;
  select * into existing from subscriptions.subscriptions where user_id=uid and idempotency_key=p_idempotency_key for update;
  if found then
    if existing.plan_id<>p_plan_id or existing.fiscal_branch_id is distinct from p_branch_id or
       existing.fiscal_event_kind<>p_event_kind or existing.fiscal_source_subscription_id is distinct from p_source_subscription_id or
       (p_event_kind='initial_purchase' and existing.auto_renew is distinct from p_auto_renew) then
      raise exception 'subscription_cycle_idempotency_conflict' using errcode='23514'; end if;
    return existing.id;
  end if;
  if p_event_kind='initial_purchase' then
    if p_source_subscription_id is not null then raise exception 'unexpected_source_subscription' using errcode='22023'; end if;
    result:=subscriptions.create_pending_subscription(p_plan_id,p_idempotency_key);
    update subscriptions.subscriptions set fiscal_branch_id=p_branch_id,fiscal_event_kind=p_event_kind,
      fiscal_source_subscription_id=null,auto_renew=p_auto_renew where id=result;
  else
    select * into source from subscriptions.subscriptions where id=p_source_subscription_id and user_id=uid for update;
    if not found or source.status not in ('active','expired') then
      raise exception 'source_subscription_not_available' using errcode='23514'; end if;
    if p_event_kind='renewal' and target.id<>source.plan_id then raise exception 'renewal_plan_must_match_source' using errcode='23514'; end if;
    select coalesce(source.fiscal_base_amount,p.price) into strict source_price
      from subscriptions.plans p where p.id=source.plan_id;
    if p_event_kind='upgrade' and target.price<=source_price then raise exception 'target_plan_is_not_an_upgrade' using errcode='23514'; end if;
    if p_event_kind='downgrade' and target.price>=source_price then raise exception 'target_plan_is_not_a_downgrade' using errcode='23514'; end if;
    result:=subscriptions.create_pending_subscription(p_plan_id,p_idempotency_key);
    update subscriptions.subscriptions set fiscal_branch_id=p_branch_id,fiscal_event_kind=p_event_kind,
      fiscal_source_subscription_id=source.id,invoice_buyer_snapshot=source.invoice_buyer_snapshot,
      auto_renew=source.auto_renew
      where id=result;
  end if;
  if exists(select 1 from subscriptions.subscriptions where id=result and user_id=uid and plan_id=p_plan_id) is not true then
    raise exception 'subscription_cycle_idempotency_conflict' using errcode='23514'; end if;
  return result;
end $$;

create function public.set_subscription_invoice_buyer(p_subscription_id uuid,p_buyer jsonb)
returns void language plpgsql security definer set search_path='' as $$
declare s subscriptions.subscriptions%rowtype; a jsonb;
begin
  select * into s from subscriptions.subscriptions where id=p_subscription_id for update;
  if not found or auth.uid() is null or s.user_id<>auth.uid() then
    raise exception 'subscription_not_found' using errcode='P0002'; end if;
  if s.status<>'pending_payment' or exists(select 1 from payments.payment_transactions t
      where t.subscription_id=s.id and t.status in ('pending','authorized','captured')) then
    raise exception 'subscription_buyer_is_already_locked' using errcode='23514'; end if;
  if p_buyer is null then
    update subscriptions.subscriptions set invoice_buyer_snapshot=null where id=s.id;
    return;
  end if;
  a:=p_buyer->'address';
  if jsonb_typeof(p_buyer) is distinct from 'object' or
     length(btrim(coalesce(p_buyer->>'name',''))) not between 1 and 127 or
     (p_buyer->>'vatNumber') !~ '^3[0-9]{13}3$' or
     a->>'country' is distinct from 'SA' or a->>'buildingNumber' !~ '^[0-9]{4}$' or
     a->>'additionalNumber' !~ '^[0-9]{4}$' or a->>'postalCode' !~ '^[0-9]{5}$' or
     length(btrim(coalesce(a->>'street',''))) not between 1 and 127 or
     length(btrim(coalesce(a->>'district',''))) not between 1 and 127 or
     length(btrim(coalesce(a->>'city',''))) not between 1 and 127 then
    raise exception 'invalid_company_buyer' using errcode='22023'; end if;
  update subscriptions.subscriptions set invoice_buyer_snapshot=jsonb_build_object(
    'name',btrim(p_buyer->>'name'),'vatNumber',p_buyer->>'vatNumber','address',jsonb_build_object(
    'street',btrim(a->>'street'),'district',btrim(a->>'district'),'city',btrim(a->>'city'),
    'buildingNumber',a->>'buildingNumber','additionalNumber',a->>'additionalNumber',
    'postalCode',a->>'postalCode','country','SA')) where id=s.id;
end $$;

create function einvoice.subscription_payment_quote(p_subscription_id uuid,p_environment text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s subscriptions.subscriptions%rowtype; p subscriptions.plans%rowtype;
  policy einvoice.subscription_tax_policies%rowtype; branch core.branches%rowtype;
  calc jsonb; base numeric; unit_count integer;
begin
  if p_environment not in ('sandbox','simulation','production') then
    raise exception 'invalid_subscription_quote_environment' using errcode='22023'; end if;
  select * into s from subscriptions.subscriptions where id=p_subscription_id;
  if not found or (auth.uid() is not null and s.user_id<>auth.uid()) then
    raise exception 'subscription_not_found' using errcode='P0002'; end if;
  select * into strict p from subscriptions.plans where id=s.plan_id;
  select * into policy from einvoice.subscription_tax_policies x where x.plan_id=s.plan_id
    and x.branch_id=s.fiscal_branch_id
    and x.event_kind=s.fiscal_event_kind and x.environment=p_environment
    and x.approval_status='approved' and x.effective_at<=now()
    order by x.effective_at desc,x.created_at desc limit 1;
  if not found then return jsonb_build_object('ready',false,'reason','subscription_tax_policy_pending',
    'base_amount',coalesce(s.fiscal_base_amount,p.price),'currency_code',p.currency_code); end if;
  select * into branch from core.branches b where b.id=policy.branch_id and b.is_active;
  if not found then return jsonb_build_object('ready',false,'reason','issuing_branch_unavailable'); end if;
  select count(*) into unit_count from einvoice.units u where u.branch_id=branch.id
    and u.environment=policy.environment and u.is_active and u.onboarding_status='onboarded'
    and (u.certificate_expires_at is null or u.certificate_expires_at>now());
  if unit_count=0 or (exists(select 1 from einvoice.units u where u.branch_id=branch.id
       and u.environment=policy.environment and u.is_active and u.onboarding_status='onboarded'
       and u.is_default is false) and not exists(select 1 from einvoice.units u where u.branch_id=branch.id
       and u.environment=policy.environment and u.is_active and u.onboarding_status='onboarded' and u.is_default)) then
    return jsonb_build_object('ready',false,'reason','active_egs_unit_unavailable');
  end if;
  if nullif(btrim(branch.legal_name),'') is null or branch.vat_number !~ '^3[0-9]{13}3$' then
    return jsonb_build_object('ready',false,'reason','registered_seller_details_required');
  end if;
  base:=greatest(coalesce(s.fiscal_base_amount,p.price)-s.fiscal_discount_amount,0);
  calc:=orders.calculate_tax_breakdown('[]'::jsonb,0,
    jsonb_build_array(jsonb_build_object('code',policy.charge_code,'amount',base)),
    policy.tax_included,policy.effective_at);
  return jsonb_build_object('ready',true,'policy_id',policy.id,'environment',policy.environment,
    'branch_id',policy.branch_id,'base_amount',coalesce(s.fiscal_base_amount,p.price),
    'discount_amount',s.fiscal_discount_amount,'amount',calc->'grand_total',
    'currency_code',p.currency_code,'tax_included',policy.tax_included,
    'tax_breakdown',calc->'breakdown');
end $$;

create function public.subscription_payment_quote(p_subscription_id uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select einvoice.subscription_payment_quote(p_subscription_id,'production')
$$;

create function einvoice.process_subscription_payment_event(p_transaction_id uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare tx payments.payment_transactions%rowtype; s subscriptions.subscriptions%rowtype;
  plan subscriptions.plans%rowtype; policy einvoice.subscription_tax_policies%rowtype;
  event einvoice.subscription_fiscal_events%rowtype; branch core.branches%rowtype;
  brand core.brands%rowtype; calc jsonb; snap jsonb; line_rows jsonb;
  v_invoice_id uuid; v_invoice_number text; expected numeric; base numeric;
  company_buyer jsonb; unit_count integer;
begin
  select * into tx from payments.payment_transactions where id=p_transaction_id for update;
  if not found or tx.subscription_id is null then return null; end if;
  select * into s from subscriptions.subscriptions where id=tx.subscription_id for update;
  if not found then return null; end if;
  select * into strict plan from subscriptions.plans where id=s.plan_id;
  select * into event from einvoice.subscription_fiscal_events where payment_transaction_id=tx.id for update;
  if not found then
    insert into einvoice.subscription_fiscal_events(payment_transaction_id,subscription_id,plan_id,event_kind,
      status,list_amount,discount_amount,paid_amount)
    values(tx.id,s.id,plan.id,s.fiscal_event_kind,'payment_pending',coalesce(s.fiscal_base_amount,plan.price),
      s.fiscal_discount_amount,tx.amount) returning * into event;
  end if;
  if tx.status='failed' then
    update einvoice.subscription_fiscal_events set status='payment_failed',error_code='payment_failed'
      where id=event.id and einvoice.subscription_fiscal_events.invoice_id is null;
    return null;
  end if;
  if tx.status<>'captured' or tx.verified_by_server is not true then return null; end if;
  if event.invoice_id is not null then return event.invoice_id; end if;
  if tx.zatca_environment is null then
    update einvoice.subscription_fiscal_events set status='route_pending',
      error_code='payment_environment_missing' where id=event.id;
    return null;
  end if;

  select * into policy from einvoice.subscription_tax_policies x where x.plan_id=plan.id
    and x.branch_id=s.fiscal_branch_id
    and x.event_kind=s.fiscal_event_kind and x.environment=tx.zatca_environment
    and x.approval_status='approved' and x.effective_at<=coalesce(tx.paid_at,now())
    order by x.effective_at desc,x.created_at desc limit 1;
  if not found then
    update einvoice.subscription_fiscal_events set status='policy_pending',error_code='subscription_tax_policy_pending'
      where id=event.id;
    return null;
  end if;
  select * into branch from core.branches where id=policy.branch_id and is_active;
  if not found then
    update einvoice.subscription_fiscal_events set status='route_pending',policy_id=policy.id,
      branch_id=policy.branch_id,environment=policy.environment,error_code='issuing_branch_unavailable'
      where id=event.id;
    return null;
  end if;
  select count(*) into unit_count from einvoice.units u where u.branch_id=branch.id
    and u.environment=policy.environment and u.is_active and u.onboarding_status='onboarded'
    and (u.certificate_expires_at is null or u.certificate_expires_at>now());
  if unit_count=0 then
    update einvoice.subscription_fiscal_events set status='route_pending',policy_id=policy.id,
      branch_id=branch.id,environment=policy.environment,error_code='active_egs_unit_unavailable'
      where id=event.id;
    return null;
  end if;
  if nullif(btrim(branch.legal_name),'') is null or branch.vat_number !~ '^3[0-9]{13}3$' then
    update einvoice.subscription_fiscal_events set status='seller_pending',policy_id=policy.id,
      branch_id=branch.id,environment=policy.environment,error_code='registered_seller_details_required'
      where id=event.id;
    return null;
  end if;
  if exists(select 1 from einvoice.units u where u.branch_id=branch.id and u.environment=policy.environment
      and u.is_active and u.onboarding_status='onboarded' and u.is_default is false)
     and not exists(select 1 from einvoice.units u where u.branch_id=branch.id and u.environment=policy.environment
      and u.is_active and u.onboarding_status='onboarded' and u.is_default) then
    update einvoice.subscription_fiscal_events set status='route_pending',policy_id=policy.id,
      branch_id=branch.id,environment=policy.environment,error_code='default_egs_unit_required'
      where id=event.id;
    return null;
  end if;
  base:=greatest(coalesce(s.fiscal_base_amount,plan.price)-s.fiscal_discount_amount,0);
  calc:=orders.calculate_tax_breakdown('[]'::jsonb,0,
    jsonb_build_array(jsonb_build_object('code',policy.charge_code,'amount',base)),
    policy.tax_included,policy.effective_at);
  expected:=(calc->>'grand_total')::numeric;
  if tx.currency_code is distinct from plan.currency_code or tx.amount<>expected then
    update einvoice.subscription_fiscal_events set status='payment_mismatch',policy_id=policy.id,
      branch_id=branch.id,environment=policy.environment,error_code='captured_amount_does_not_match_approved_tax_quote'
      where id=event.id;
    return null;
  end if;
  company_buyer:=s.invoice_buyer_snapshot;
  if company_buyer is not null and company_buyer->>'vatNumber'=branch.vat_number then
    update einvoice.subscription_fiscal_events set status='buyer_pending',policy_id=policy.id,
      branch_id=branch.id,environment=policy.environment,error_code='buyer_and_seller_vat_must_differ'
      where id=event.id;
    return null;
  end if;
  select * into brand from core.brands order by created_at limit 1;
  snap:=jsonb_build_object(
    'invoice_type',case when company_buyer is null then 'simplified' else 'standard' end,
    'issued_at',coalesce(tx.paid_at,now()),'source',jsonb_build_object('subscription_id',s.id,
      'subscription_event_id',event.id,'payment_transaction_id',tx.id,'event_kind',s.fiscal_event_kind,
      'plan_id',plan.id,'plan_code',plan.code),'payments',jsonb_build_array(jsonb_build_object(
      'payment_id',tx.id,'provider',tx.provider,'provider_reference',tx.provider_reference,
      'amount',tx.amount,'currency_code',tx.currency_code,'status',tx.status)),
    'seller',jsonb_build_object('legal_name',branch.legal_name,'vat_number',branch.vat_number,
      'address_ar',branch.address_ar,'address_en',branch.address_en),
    'buyer',company_buyer,'branch',jsonb_build_object('id',branch.id,'code',branch.code,
      'name_ar',branch.name_ar,'name_en',branch.name_en,'address_ar',branch.address_ar,'address_en',branch.address_en),
    'currency_code',plan.currency_code,'subtotal',coalesce(s.fiscal_base_amount,plan.price),
    'discount_total',s.fiscal_discount_amount,'delivery_fee',0,
    'taxable_base',(calc->>'taxable_base')::numeric,'tax_rate',policy.rate,
    'tax_included',policy.tax_included,'vat_amount',(calc->>'vat_amount')::numeric,
    'tax_total',(calc->>'tax_total')::numeric,'rounding_amount',(calc->>'rounding_amount')::numeric,
    'grand_total',(calc->>'grand_total')::numeric,'tax_registration_status','registered',
    'tax_treatment','standard','tax_breakdown',calc,'lines',jsonb_build_array(jsonb_build_object(
      'name_ar',plan.name_ar,'name_en',plan.name_en,'quantity',1,
      'unit_price',(calc->'breakdown'->0->>'taxable_base')::numeric,
      'line_total',(calc->'breakdown'->0->>'gross_total')::numeric,
      'discount',s.fiscal_discount_amount,'tax_snapshot',calc->'breakdown'->0)));
  v_invoice_id:=extensions.gen_random_uuid();
  v_invoice_number:='SUB-'||to_char(coalesce(tx.paid_at,now()),'YYYY')||'-'||
    lpad(nextval('orders.invoice_number_seq')::text,8,'0');
  insert into orders.invoices(id,invoice_number,order_id,branch_id,invoice_type,status,
      issued_at,currency_code,snapshot,snapshot_sha256,subscription_id,
      subscription_payment_transaction_id,subscription_fiscal_event_id,zatca_environment)
    values(v_invoice_id,v_invoice_number,null,branch.id,
      case when company_buyer is null then 'simplified' else 'standard' end,'issued',
      coalesce(tx.paid_at,now()),plan.currency_code,snap,
      encode(extensions.digest(convert_to(snap::text,'UTF8'),'sha256'),'hex'),s.id,tx.id,event.id,policy.environment);
  update einvoice.subscription_fiscal_events set status='issued',policy_id=policy.id,
    branch_id=branch.id,environment=policy.environment,invoice_id=v_invoice_id,error_code=null,snapshot=snap
    where id=event.id;
  insert into einvoice.audit_events(branch_id,event_type,next_state,event_data,actor_id)
    values(branch.id,'subscription_invoice_issued','issued',jsonb_build_object(
      'subscription_id',s.id,'event_id',event.id,'payment_transaction_id',tx.id,
      'invoice_id',v_invoice_id,'environment',policy.environment),auth.uid());
  return v_invoice_id;
end $$;

create function einvoice.capture_subscription_payment_event()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if new.subscription_id is not null then perform einvoice.process_subscription_payment_event(new.id); end if;
  return new;
end $$;
create trigger tr_subscription_fiscal_payment_event after insert or update of status,verified_by_server
  on payments.payment_transactions for each row when (new.subscription_id is not null)
  execute function einvoice.capture_subscription_payment_event();
revoke all on function einvoice.capture_subscription_payment_event() from public,anon,authenticated;

create function einvoice.retry_subscription_fiscal_event(p_event_id uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare e einvoice.subscription_fiscal_events%rowtype; t payments.payment_transactions%rowtype;
  s subscriptions.subscriptions%rowtype; policy einvoice.subscription_tax_policies%rowtype;
begin
  select * into e from einvoice.subscription_fiscal_events where id=p_event_id for update;
  if not found or not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'subscription_fiscal_event_scope_denied' using errcode='42501'; end if;
  select * into s from subscriptions.subscriptions where id=e.subscription_id;
  if not found then raise exception 'subscription_fiscal_event_scope_denied' using errcode='42501'; end if;
  select * into t from payments.payment_transactions where id=e.payment_transaction_id;
  if not found or t.status<>'captured' or not t.verified_by_server then
    raise exception 'verified_subscription_payment_required' using errcode='23514'; end if;
  if e.branch_id is null then
    select * into policy from einvoice.subscription_tax_policies x where x.plan_id=e.plan_id
      and x.branch_id=s.fiscal_branch_id and x.event_kind=e.event_kind
      and x.approval_status='approved' and x.effective_at<=coalesce(t.paid_at,now())
      order by x.effective_at desc,x.created_at desc limit 1;
    if found then update einvoice.subscription_fiscal_events set branch_id=policy.branch_id,
      environment=policy.environment,policy_id=policy.id where id=e.id;
      e.branch_id:=policy.branch_id;
    end if;
  end if;
  if not identity.can_manage_branch(e.branch_id) then
    raise exception 'subscription_fiscal_event_scope_denied' using errcode='42501'; end if;
  return einvoice.process_subscription_payment_event(t.id);
end $$;
revoke all on function einvoice.retry_subscription_fiscal_event(uuid) from public,anon,authenticated,service_role;

create function public.admin_retry_subscription_fiscal_event(p_event_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare invoice_id uuid;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'subscription_fiscal_event_scope_denied' using errcode='42501'; end if;
  invoice_id:=einvoice.retry_subscription_fiscal_event(p_event_id);
  return jsonb_build_object('invoice_id',invoice_id,'issued',invoice_id is not null);
end $$;
revoke all on function public.admin_retry_subscription_fiscal_event(uuid) from public,anon;

create function public.admin_subscription_fiscal_workspace(p_branch_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.read')
    or not identity.can_manage_branch(p_branch_id) then
    raise exception 'subscription_fiscal_workspace_permission_required' using errcode='42501'; end if;
  return jsonb_build_object(
    'policies',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'plan_id',p.plan_id,
      'plan_name_en',sp.name_en,'plan_name_ar',sp.name_ar,'environment',p.environment,
      'event_kind',p.event_kind,'category_code',p.category_code,'rate',p.rate,
      'reason_code',p.reason_code,'reason_text',p.reason_text,'tax_included',p.tax_included,
      'approval_status',p.approval_status,'advisor_approval_reference',p.advisor_approval_reference,
      'effective_at',p.effective_at) order by p.created_at desc)
      from einvoice.subscription_tax_policies p join subscriptions.plans sp on sp.id=p.plan_id
      where p.branch_id=p_branch_id),'[]'::jsonb),
    'events',coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'subscription_id',e.subscription_id,
      'plan_id',e.plan_id,'event_kind',e.event_kind,'environment',e.environment,'status',e.status,
      'error_code',e.error_code,'paid_amount',e.paid_amount,'invoice_id',e.invoice_id,
      'created_at',e.created_at) order by e.created_at desc)
      from einvoice.subscription_fiscal_events e join subscriptions.subscriptions s on s.id=e.subscription_id
      where e.branch_id=p_branch_id or (e.branch_id is null and s.fiscal_branch_id=p_branch_id)),'[]'::jsonb),
    'plans',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'code',p.code,
      'name_en',p.name_en,'name_ar',p.name_ar,'price',p.price,'currency_code',p.currency_code)
      order by p.name_en) from subscriptions.plans p where p.is_active),'[]'::jsonb));
end $$;

create or replace function einvoice.enqueue() returns trigger language plpgsql security definer set search_path='' as $$
declare v orders.invoices%rowtype; v_unit einvoice.units%rowtype;
  v_device_reference text; v_active_count integer; adj uuid;
begin
  if tg_table_name='invoices' then v:=new;
  else
    adj:=new.id;
    select * into strict v from orders.invoices where id=new.invoice_id;
    select unit_id into v_unit.id from einvoice.jobs where id=v.id;
    if not found then return new; end if;
  end if;
  if v.invoice_type not in ('standard','simplified') then return new; end if;
  if v.zatca_environment='simulation' and not v.test_only then
    raise exception 'simulation_environment_rejects_live_fiscal_documents' using errcode='23514'; end if;
  if adj is not null then
    select u.* into v_unit from einvoice.units u where u.id=v_unit.id and u.is_active
      and (v.zatca_environment is null or u.environment=v.zatca_environment) for update;
    if not found then raise exception 'invoice_egs_unit_inactive' using errcode='23514'; end if;
  elsif v.test_only and exists(select 1 from einvoice.units where branch_id=v.branch_id
      and is_active and environment='production') then return new;
  elsif v.zatca_environment is not null then
    select count(*) into v_active_count from einvoice.units u where u.branch_id=v.branch_id
      and u.environment=v.zatca_environment and u.is_active;
    if v_active_count=0 then return new; end if;
    select u.* into v_unit from einvoice.units u where u.branch_id=v.branch_id
      and u.environment=v.zatca_environment and u.is_active and u.is_default for update;
    if not found and v_active_count=1 then
      select u.* into v_unit from einvoice.units u where u.branch_id=v.branch_id
        and u.environment=v.zatca_environment and u.is_active for update;
    elsif not found then raise exception 'egs_unit_selection_required_for_branch_environment' using errcode='23514'; end if;
  else
    select device_reference into v_device_reference from einvoice.sale_context
      where xid=txid_current() and branch_id=v.branch_id;
    if v_device_reference is not null then
      select count(*) into v_active_count from einvoice.pos_device_bindings d join einvoice.units u
        on u.id=d.unit_id and u.branch_id=d.branch_id and u.environment=d.environment
        where d.branch_id=v.branch_id and d.device_reference=v_device_reference and u.is_active;
      if v_active_count<>1 then raise exception 'pos_device_environment_selection_required' using errcode='23514'; end if;
      select u.* into v_unit from einvoice.pos_device_bindings d join einvoice.units u
        on u.id=d.unit_id and u.branch_id=d.branch_id and u.environment=d.environment
        where d.branch_id=v.branch_id and d.device_reference=v_device_reference and u.is_active for update of u;
      if not found then raise exception 'pos_device_not_assigned_to_active_egs_unit' using errcode='23514'; end if;
    else
      select count(*) into v_active_count from einvoice.units u where u.branch_id=v.branch_id and u.is_active;
      select u.* into v_unit from einvoice.units u where u.branch_id=v.branch_id and u.is_active and u.is_default
        and (v_active_count=1 or not exists(select 1 from einvoice.units x where x.branch_id=v.branch_id
          and x.environment<>u.environment and x.is_active)) order by u.environment='production' desc limit 1 for update;
      if not found and v_active_count=1 then
        select u.* into v_unit from einvoice.units u where u.branch_id=v.branch_id and u.is_active for update;
      elsif not found and v_active_count>0 then
        raise exception 'egs_environment_selection_required_for_branch' using errcode='23514';
      end if;
    end if;
  end if;
  if v_unit.id is not null then
    if v.zatca_environment is not null and v_unit.environment<>v.zatca_environment then
      raise exception 'egs_environment_mismatch' using errcode='23514'; end if;
    if v_unit.environment='simulation' and not v.test_only then
      raise exception 'simulation_environment_rejects_live_fiscal_documents' using errcode='23514'; end if;
    insert into einvoice.jobs(id,branch_id,unit_id,invoice_id,adjustment_id,issued_at)
      values(new.id,v.branch_id,v_unit.id,v.id,adj,new.issued_at);
  end if;
  return new;
end $$;

create or replace function public.invoice_document_access(p_invoice_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode='42501'; end if;
  select jsonb_build_object('invoice_id',i.id,'invoice_number',i.invoice_number,
    'invoice_type',i.invoice_type,'status',i.status,'test_only',i.test_only,
    'issued_at',i.issued_at,'currency_code',i.currency_code,'snapshot',i.snapshot,
    'snapshot_sha256',i.snapshot_sha256,'phase2_required',j.id is not null or i.invoice_type='standard',
    'phase2_test',j.id is not null and u.environment<>'production',
    'phase2_qr',case when i.invoice_type<>'standard' or (j.state='cleared' and j.cleared_xml is not null) then j.qr end,
    'document_status',coalesce(d.status,'pending')) into result
  from orders.invoices i left join orders.orders o on o.id=i.order_id
  left join subscriptions.subscriptions s on s.id=i.subscription_id
  left join einvoice.jobs j on j.id=i.id left join einvoice.units u on u.id=j.unit_id
  left join orders.invoice_documents d on d.invoice_id=i.id
  where i.id=p_invoice_id and i.status='issued'
    and (i.invoice_type<>'standard' or (j.state='cleared' and j.cleared_xml is not null and j.qr is not null))
    and (o.user_id=auth.uid() or s.user_id=auth.uid() or
      (identity.is_staff() and identity.has_permission('orders.read') and identity.can_manage_branch(i.branch_id)));
  if result is null then raise exception 'invoice not found' using errcode='P0002'; end if;
  return result;
end $$;

create function public.my_subscription_invoices(p_subscription_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
  if auth.uid() is null or not exists(select 1 from subscriptions.subscriptions s
      where s.id=p_subscription_id and s.user_id=auth.uid()) then
    raise exception 'subscription_not_found' using errcode='P0002'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('invoice_id',i.id,
    'invoice_number',i.invoice_number,'invoice_type',i.invoice_type,'issued_at',i.issued_at,
    'currency_code',i.currency_code,'grand_total',i.snapshot->'grand_total','document_status',coalesce(d.status,'pending'))
    order by i.issued_at desc) from orders.invoices i left join orders.invoice_documents d on d.invoice_id=i.id
    where i.subscription_id=p_subscription_id),'[]'::jsonb);
end $$;

-- Debit-note tax is allocated from the original immutable mixed-category
-- breakdown; caller VAT is checked against that calculation before issuance.
alter table orders.invoice_adjustments add column if not exists idempotency_key text;
create unique index if not exists uq_invoice_adjustment_idempotency
  on orders.invoice_adjustments(invoice_id,idempotency_key) where idempotency_key is not null;

create or replace function public.admin_issue_debit_note(
  p_invoice_id uuid,p_amount numeric,p_vat_amount numeric,p_reason text,p_idempotency_key text
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare invoice orders.invoices%rowtype; note_id uuid; number text; snap jsonb;
  original jsonb; breakdown jsonb; vat numeric; prior jsonb;
begin
  if auth.uid() is null or not identity.is_staff() or not identity.has_permission('payments.refund.approve') then
    raise exception 'missing permission: payments.refund.approve' using errcode='42501'; end if;
  if nullif(btrim(coalesce(p_reason,'')),'') is null or length(btrim(p_reason))>500 or
     nullif(btrim(coalesce(p_idempotency_key,'')),'') is null or length(p_idempotency_key)>120 then
    raise exception 'invalid_debit_note_reason_or_idempotency_key' using errcode='22023'; end if;
  select * into invoice from orders.invoices where id=p_invoice_id for update;
  if not found or invoice.invoice_type not in ('standard','simplified') or
     invoice.snapshot->>'tax_registration_status' is distinct from 'registered' or
     invoice.snapshot->>'tax_treatment' is distinct from 'standard' or invoice.currency_code is distinct from 'SAR' then
    raise exception 'unsupported_original_invoice_tax_profile' using errcode='23514'; end if;
  if not identity.can_manage_branch(invoice.branch_id) then raise exception 'branch_out_of_scope' using errcode='42501'; end if;
  if invoice.invoice_type='standard' and not exists(select 1 from einvoice.jobs j where j.id=invoice.id
      and j.state='cleared' and j.cleared_xml is not null) then raise exception 'standard_invoice_pending_clearance' using errcode='23514'; end if;
  if invoice.invoice_type='simplified' and not exists(select 1 from einvoice.jobs j where j.id=invoice.id
      and j.state='reported' and j.signed_xml is not null) then raise exception 'simplified_invoice_pending_reporting' using errcode='23514'; end if;
  select id,adjustment_number into note_id,number from orders.invoice_adjustments
    where invoice_id=p_invoice_id and idempotency_key=p_idempotency_key;
  if found then return jsonb_build_object('id',note_id,'adjustment_number',number,'reused',true); end if;
  if p_amount is null or p_amount<=0 or p_amount<>round(p_amount,2) or
     p_vat_amount is null or p_vat_amount<0 or p_vat_amount>=p_amount or p_vat_amount<>round(p_vat_amount,2) then
    raise exception 'invalid_debit_note_amount' using errcode='22023'; end if;
  original:=invoice.snapshot->'tax_breakdown'->'breakdown';
  if jsonb_typeof(original) is distinct from 'array' then
    original:=jsonb_build_array(jsonb_build_object('category_code','S',
      'rate',coalesce(nullif(invoice.snapshot->>'tax_rate','')::numeric,0),'reason_code',null,'reason_text',null,
      'gross_total',invoice.snapshot->'grand_total'));
  end if;
  breakdown:=einvoice.allocate_adjustment_tax(p_amount,original);
  vat:=(breakdown->>'vat_amount')::numeric;
  if p_vat_amount<>vat then raise exception 'debit_note_vat_must_match_mixed_tax_allocation' using errcode='22023'; end if;
  select coalesce(sum(amount),0) into vat from orders.invoice_adjustments
    where invoice_id=p_invoice_id and adjustment_type='debit_note';
  if vat+p_amount>(invoice.snapshot->>'grand_total')::numeric then
    raise exception 'debit_notes_exceed_original_invoice_adjustment_limit' using errcode='23514'; end if;
  number:='DN-'||to_char(now(),'YYYY')||'-'||lpad(nextval('orders.adjustment_number_seq')::text,8,'0');
  snap:=jsonb_build_object('adjustment_type','debit_note','issued_at',now(),
    'original_invoice_id',invoice.id,'original_invoice_number',invoice.invoice_number,
    'amount',p_amount,'vat_amount',(breakdown->>'vat_amount')::numeric,
    'tax_breakdown',breakdown,'rounding_amount',(breakdown->>'rounding_amount')::numeric,
    'currency_code',invoice.currency_code,'reason',left(btrim(p_reason),500));
  insert into orders.invoice_adjustments(adjustment_number,invoice_id,adjustment_type,currency_code,
    amount,vat_amount,reason,snapshot,snapshot_sha256,created_by,idempotency_key)
    values(number,invoice.id,'debit_note',invoice.currency_code,p_amount,(breakdown->>'vat_amount')::numeric,
      left(btrim(p_reason),500),snap,encode(extensions.digest(convert_to(snap::text,'UTF8'),'sha256'),'hex'),
      auth.uid(),p_idempotency_key) returning id into note_id;
  perform identity.audit('orders.invoice.debit_note.issue','invoice_adjustment',note_id,null,snap,invoice.branch_id);
  return jsonb_build_object('id',note_id,'adjustment_number',number,'reused',false);
end $$;

create or replace function public.admin_issue_debit_note(
  p_invoice_id uuid,p_amount numeric,p_vat_amount numeric,p_reason text
)
returns jsonb language sql security definer set search_path='' as $$
  select public.admin_issue_debit_note(p_invoice_id,p_amount,p_vat_amount,p_reason,
    encode(extensions.digest(convert_to(p_invoice_id::text||'|'||p_amount::text||'|'||p_vat_amount::text||'|'||coalesce(p_reason,''),'UTF8'),'sha256'),'hex'))
$$;

-- The refund ledger supports either an order or a prepaid subscription cycle.
-- The original captured transaction remains the key for cumulative provider
-- reconciliation and idempotent refunds.
alter table payments.payment_refunds
  alter column order_id drop not null,
  add column if not exists subscription_id uuid references subscriptions.subscriptions(id) on delete restrict;
do $subscription_refund_origin$
begin
  if not exists(select 1 from pg_constraint where conname='payment_refund_exactly_one_origin'
      and conrelid='payments.payment_refunds'::regclass) then
    alter table payments.payment_refunds add constraint payment_refund_exactly_one_origin
      check ((order_id is not null and subscription_id is null) or
             (order_id is null and subscription_id is not null));
  end if;
end
$subscription_refund_origin$;
create index if not exists ix_payment_refunds_subscription_time
  on payments.payment_refunds(subscription_id,requested_at desc) where subscription_id is not null;
create or replace view public.payment_refunds with (security_invoker=true) as
select id,payment_transaction_id,order_id,provider,provider_refund_id,idempotency_key,
  requested_amount,confirmed_amount,currency_code,reason,status,requested_by,requested_at,
  completed_at,provider_metadata,subscription_id
from payments.payment_refunds;
revoke all on public.payment_refunds from public,anon,authenticated;
grant select on public.payment_refunds to service_role;
drop policy if exists payment_refunds_select_own on payments.payment_refunds;
drop policy if exists payment_refunds_select_staff on payments.payment_refunds;
create policy payment_refunds_select_own on payments.payment_refunds for select to authenticated using (
  exists(select 1 from orders.orders o where o.id=payment_refunds.order_id and o.user_id=auth.uid()) or
  exists(select 1 from subscriptions.subscriptions s where s.id=payment_refunds.subscription_id and s.user_id=auth.uid())
);
create policy payment_refunds_select_staff on payments.payment_refunds for select to authenticated using (
  identity.has_permission('payments.read') and (
    exists(select 1 from orders.orders o where o.id=payment_refunds.order_id and identity.can_manage_branch(o.branch_id)) or
    exists(select 1 from subscriptions.subscriptions s where s.id=payment_refunds.subscription_id
      and identity.can_manage_branch(s.fiscal_branch_id))
  )
);

create or replace function public.claim_payment_refund(
  p_transaction_id uuid,p_amount numeric,p_reason text,p_idempotency_key text,p_staff_user_id uuid
)
returns jsonb language plpgsql security definer set search_path='' as $$
declare tx payments.payment_transactions%rowtype; existing payments.payment_refunds%rowtype;
  v_order orders.orders%rowtype; subscription_id uuid; branch_id uuid; reserved numeric; refund_id uuid;
begin
  if p_transaction_id is null or p_amount is null or p_amount<=0 or p_amount<>round(p_amount,2) or
     nullif(btrim(coalesce(p_reason,'')),'') is null or nullif(btrim(coalesce(p_idempotency_key,'')),'') is null or
     p_staff_user_id is null then raise exception 'invalid refund request' using errcode='22023'; end if;
  select * into tx from payments.payment_transactions where id=p_transaction_id for update;
  if not found or (tx.order_id is null and tx.subscription_id is null) then
    raise exception 'payment transaction not found' using errcode='P0002'; end if;
  if tx.order_id is not null then
    select * into v_order from orders.orders where id=tx.order_id;
    if not found then raise exception 'payment order not found' using errcode='P0002'; end if;
    branch_id:=v_order.branch_id;
  else
    select fiscal_branch_id into branch_id from subscriptions.subscriptions where id=tx.subscription_id;
    if branch_id is null then raise exception 'subscription branch is not configured' using errcode='23514'; end if;
    subscription_id:=tx.subscription_id;
  end if;
  select * into existing from payments.payment_refunds where payment_transaction_id=tx.id
    and idempotency_key=p_idempotency_key;
  if found then return jsonb_build_object('ok',true,'reused',true,'refund_id',existing.id,
    'amount',existing.requested_amount,'currency_code',existing.currency_code,
    'charge_id',tx.provider_reference,'order_id',existing.order_id,'subscription_id',existing.subscription_id,
    'branch_id',branch_id,'status',existing.status); end if;
  if tx.status<>'captured' or tx.verified_by_server is not true then
    raise exception 'only verified captured transactions may be refunded' using errcode='23514'; end if;
  select coalesce(sum(case when status='succeeded' then confirmed_amount else requested_amount end),0)
    into reserved from payments.payment_refunds where payment_transaction_id=tx.id
      and status in ('pending','unknown','succeeded');
  if reserved+p_amount>tx.amount then raise exception 'refund exceeds remaining captured amount' using errcode='23514'; end if;
  insert into payments.payment_refunds(payment_transaction_id,order_id,subscription_id,provider,
      idempotency_key,requested_amount,currency_code,reason,status,requested_by)
    values(tx.id,tx.order_id,subscription_id,'moyasar',p_idempotency_key,p_amount,tx.currency_code,
      left(btrim(p_reason),500),'pending',p_staff_user_id) returning id into refund_id;
  update payments.payment_transactions set refund_status='pending' where id=tx.id;
  if tx.order_id is not null then update orders.orders set refund_status='pending'
    where id=tx.order_id and refund_status<>'refunded'; end if;
  return jsonb_build_object('ok',true,'reused',false,'refund_id',refund_id,'amount',p_amount,
    'currency_code',tx.currency_code,'charge_id',tx.provider_reference,'order_id',tx.order_id,
    'subscription_id',subscription_id,'branch_id',branch_id,'status','pending');
end $$;

create function public.admin_prepare_subscription_refund(p_transaction_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare tx payments.payment_transactions%rowtype; s subscriptions.subscriptions%rowtype;
  invoice orders.invoices%rowtype; prior numeric; pending boolean;
begin
  select * into tx from payments.payment_transactions where id=p_transaction_id for update;
  if not found or tx.subscription_id is null then raise exception 'subscription payment not found' using errcode='P0002'; end if;
  select * into s from subscriptions.subscriptions where id=tx.subscription_id;
  if not found or auth.uid() is null or not identity.is_staff() or
     not identity.has_permission('payments.refund.approve') or not identity.can_manage_branch(s.fiscal_branch_id) then
    raise exception 'subscription_refund_permission_required' using errcode='42501'; end if;
  select * into invoice from orders.invoices where subscription_payment_transaction_id=tx.id;
  if not found or tx.provider<>'moyasar' or tx.status not in ('captured','refunded') or
     tx.verified_by_server is not true or invoice.invoice_type not in ('standard','simplified') then
    raise exception 'subscription_refund_not_eligible' using errcode='23514'; end if;
  if (invoice.invoice_type='standard' and not exists(select 1 from einvoice.jobs j where j.id=invoice.id
       and j.state='cleared' and j.cleared_xml is not null)) or
     (invoice.invoice_type='simplified' and not exists(select 1 from einvoice.jobs j where j.id=invoice.id
       and j.state='reported' and j.signed_xml is not null)) then
    raise exception 'subscription_invoice_pending_zatca_submission' using errcode='23514'; end if;
  select coalesce(sum(case when status='succeeded' then confirmed_amount else requested_amount end),0),
         coalesce(bool_or(status in ('pending','unknown')),false)
    into prior,pending from payments.payment_refunds where payment_transaction_id=tx.id
      and status in ('pending','unknown','succeeded');
  if pending or tx.amount-prior<=0 then raise exception 'subscription_refund_requires_reconciliation' using errcode='23514'; end if;
  return jsonb_build_object('transaction_id',tx.id,'subscription_id',s.id,'invoice_id',invoice.id,
    'branch_id',s.fiscal_branch_id,'provider',tx.provider,'provider_reference',tx.provider_reference,
    'transaction_amount',tx.amount,'currency_code',tx.currency_code,'prior_refunded',prior,
    'remaining_amount',tx.amount-prior);
end $$;

create function einvoice.issue_subscription_refund_credit_note(p_refund_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare refund payments.payment_refunds%rowtype; tx payments.payment_transactions%rowtype;
  invoice orders.invoices%rowtype; allocation jsonb; number text; note_id uuid; snapshot jsonb;
  amount numeric; vat numeric; previous_amount numeric; previous_vat numeric; original jsonb;
begin
  select * into refund from payments.payment_refunds where id=p_refund_id for update;
  if not found or refund.subscription_id is null or refund.status<>'succeeded' then
    raise exception 'successful subscription refund required' using errcode='23514'; end if;
  select * into tx from payments.payment_transactions where id=refund.payment_transaction_id for update;
  select * into invoice from orders.invoices where subscription_payment_transaction_id=tx.id for update;
  if not found or invoice.invoice_type not in ('standard','simplified') or invoice.currency_code<>'SAR' or
     invoice.snapshot->>'tax_registration_status'<>'registered' or invoice.snapshot->>'tax_treatment'<>'standard' then
    raise exception 'subscription_refund_has_no_supported_tax_invoice' using errcode='23514'; end if;
  if invoice.invoice_type='standard' and not exists(select 1 from einvoice.jobs j where j.id=invoice.id
      and j.state='cleared' and j.cleared_xml is not null) then
    raise exception 'standard_invoice_pending_clearance' using errcode='23514'; end if;
  if invoice.invoice_type='simplified' and not exists(select 1 from einvoice.jobs j where j.id=invoice.id
      and j.state='reported' and j.signed_xml is not null) then
    raise exception 'simplified_invoice_pending_reporting' using errcode='23514'; end if;
  select id,adjustment_number into note_id,number from orders.invoice_adjustments where payment_refund_id=refund.id;
  if found then return jsonb_build_object('id',note_id,'adjustment_number',number,'reused',true); end if;
  amount:=refund.confirmed_amount;
  original:=invoice.snapshot#>'{tax_breakdown,breakdown}';
  if jsonb_typeof(original) is distinct from 'array' or jsonb_array_length(original)=0 then
    original:=jsonb_build_array(jsonb_build_object('category_code','S',
      'rate',coalesce(nullif(invoice.snapshot->>'tax_rate','')::numeric,15),
      'reason_code',null,'reason_text',null,
      'gross_total',invoice.snapshot->>'grand_total'));
  end if;
  allocation:=einvoice.allocate_adjustment_tax(amount,original);
  vat:=(allocation->>'vat_amount')::numeric;
  select coalesce(sum(a.amount),0),coalesce(sum(a.vat_amount),0) into previous_amount,previous_vat
    from orders.invoice_adjustments a where a.invoice_id=invoice.id and a.adjustment_type='credit_note';
  if previous_amount+amount>(invoice.snapshot->>'grand_total')::numeric or
     previous_vat+vat>coalesce((invoice.snapshot->>'vat_amount')::numeric,0) then
    raise exception 'subscription_refunds_exceed_original_invoice_credit_limit' using errcode='23514'; end if;
  number:='CN-'||to_char(now(),'YYYY')||'-'||lpad(nextval('orders.adjustment_number_seq')::text,8,'0');
  snapshot:=jsonb_build_object('adjustment_type','credit_note','issued_at',now(),
    'original_invoice_id',invoice.id,'original_invoice_number',invoice.invoice_number,
    'refund_id',refund.id,'subscription_id',refund.subscription_id,'amount',amount,'vat_amount',vat,
    'tax_breakdown',allocation,'rounding_amount',(allocation->>'rounding_amount')::numeric,
    'currency_code',refund.currency_code,'reason',refund.reason);
  insert into orders.invoice_adjustments(adjustment_number,invoice_id,payment_refund_id,adjustment_type,
      currency_code,amount,vat_amount,reason,snapshot,snapshot_sha256,created_by)
    values(number,invoice.id,refund.id,'credit_note',refund.currency_code,amount,vat,refund.reason,snapshot,
      encode(extensions.digest(convert_to(snapshot::text,'UTF8'),'sha256'),'hex'),refund.requested_by)
    returning id into note_id;
  perform identity.audit('orders.subscription.refund.credit_note.issue','invoice_adjustment',note_id,null,snapshot,invoice.branch_id);
  return jsonb_build_object('id',note_id,'adjustment_number',number,'reused',false);
end $$;
revoke all on function einvoice.issue_subscription_refund_credit_note(uuid) from public,anon,authenticated,service_role;
grant execute on function einvoice.issue_subscription_refund_credit_note(uuid) to service_role;
create function public.record_subscription_refund_credit_note(p_refund_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
  if auth.role()<>'service_role' then raise exception 'service role required' using errcode='42501'; end if;
  return einvoice.issue_subscription_refund_credit_note(p_refund_id);
end $$;
revoke all on function public.record_subscription_refund_credit_note(uuid) from public,anon,authenticated;
grant execute on function public.record_subscription_refund_credit_note(uuid) to service_role;

revoke all on function public.admin_save_subscription_tax_policy(uuid,uuid,text,text,text,numeric,text,text,boolean,timestamptz) from public,anon;
revoke all on function public.admin_approve_subscription_tax_policy(uuid,text) from public,anon;
revoke all on function public.admin_set_subscription_price_adjustment(uuid,numeric,numeric,text) from public,anon;
revoke all on function public.begin_subscription_fiscal_cycle(uuid,uuid,text,uuid,text,boolean) from public,anon;
revoke all on function public.set_subscription_invoice_buyer(uuid,jsonb) from public,anon;
revoke all on function einvoice.subscription_payment_quote(uuid,text) from public,anon,authenticated;
revoke all on function einvoice.process_subscription_payment_event(uuid) from public,anon,authenticated,service_role;
revoke all on function public.admin_subscription_fiscal_workspace(uuid) from public,anon;
revoke all on function public.admin_retry_subscription_fiscal_event(uuid) from public,anon;
revoke all on function public.my_subscription_invoices(uuid) from public,anon;
revoke all on function public.admin_issue_debit_note(uuid,numeric,numeric,text,text) from public,anon;
revoke all on function public.admin_prepare_subscription_refund(uuid) from public,anon;
grant execute on function public.admin_save_subscription_tax_policy(uuid,uuid,text,text,text,numeric,text,text,boolean,timestamptz) to authenticated;
grant execute on function public.admin_approve_subscription_tax_policy(uuid,text) to authenticated;
grant execute on function public.admin_set_subscription_price_adjustment(uuid,numeric,numeric,text) to authenticated;
grant execute on function public.begin_subscription_fiscal_cycle(uuid,uuid,text,uuid,text,boolean) to authenticated;
grant execute on function public.set_subscription_invoice_buyer(uuid,jsonb) to authenticated;
grant execute on function einvoice.subscription_payment_quote(uuid,text) to service_role;
revoke all on function public.subscription_payment_quote(uuid) from public,anon;
grant execute on function public.subscription_payment_quote(uuid) to authenticated,service_role;
grant execute on function public.admin_subscription_fiscal_workspace(uuid) to authenticated;
grant execute on function public.admin_retry_subscription_fiscal_event(uuid) to authenticated;
grant execute on function public.my_subscription_invoices(uuid) to authenticated;
grant execute on function public.admin_issue_debit_note(uuid,numeric,numeric,text,text) to authenticated;
grant execute on function public.admin_prepare_subscription_refund(uuid) to authenticated;
grant execute on function einvoice.process_subscription_payment_event(uuid) to service_role;

-- Safe same-invoice retry is performed through the service worker only. A
-- policy approval does not create or resubmit an invoice by itself.
notify pgrst,'reload schema';
commit;
