begin;

-- Fulfil existing subscription entitlements. These are preparation requests,
-- not new sales: no order, invoice, discount, payment or revenue row is minted.
create sequence subscriptions.pickup_request_numbers;
create table public.subscription_pickup_requests (
  id uuid primary key default extensions.gen_random_uuid(),
  request_number text not null unique default ('SUB-' || nextval('subscriptions.pickup_request_numbers')::text),
  user_id uuid not null references auth.users(id) on delete cascade,
  subscription_id uuid not null references subscriptions.subscriptions(id) on delete cascade,
  branch_id uuid not null references core.branches(id) on delete restrict,
  pickup_date date not null,
  status text not null default 'pending' check (status in ('pending','preparing','ready','completed','cancelled')),
  quantity integer not null check (quantity between 1 and 1000),
  customer_note text not null default '' check (length(customer_note)<=500),
  idempotency_key text not null check (length(idempotency_key) between 8 and 120),
  request_payload jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz,
  cancelled_at timestamptz,
  unique(user_id,idempotency_key)
);
create table public.subscription_pickup_request_lines (
  request_id uuid not null references public.subscription_pickup_requests(id) on delete cascade,
  product_id uuid not null references catalog.products(id) on delete restrict,
  name_ar text not null,
  name_en text not null,
  image_url text,
  quantity integer not null check (quantity between 1 and 99),
  primary key(request_id,product_id)
);
create index subscription_pickup_requests_customer on public.subscription_pickup_requests(user_id,created_at desc);
create index subscription_pickup_requests_queue on public.subscription_pickup_requests(branch_id,status,created_at);
create index subscription_pickup_requests_subscription on public.subscription_pickup_requests(subscription_id,created_at desc);
create table subscriptions.pickup_request_secrets (
 request_id uuid primary key references public.subscription_pickup_requests(id) on delete cascade,
 pickup_code text not null default upper(encode(extensions.gen_random_bytes(4),'hex'))
);
alter table subscriptions.pickup_request_secrets enable row level security;
revoke all on subscriptions.pickup_request_secrets from public,anon,authenticated;
grant all on subscriptions.pickup_request_secrets to service_role;
alter table public.subscription_pickup_requests enable row level security;
alter table public.subscription_pickup_request_lines enable row level security;
revoke all on public.subscription_pickup_requests,public.subscription_pickup_request_lines from public,anon,authenticated;
grant select on public.subscription_pickup_requests,public.subscription_pickup_request_lines to authenticated;
grant all on public.subscription_pickup_requests,public.subscription_pickup_request_lines to service_role;
revoke all on sequence subscriptions.pickup_request_numbers from public,anon,authenticated;
grant usage,select on sequence subscriptions.pickup_request_numbers to service_role;
create policy subscription_pickup_request_read on public.subscription_pickup_requests
for select to authenticated using (
 user_id=(select auth.uid()) or
 (identity.has_permission('orders.read') and identity.can_manage_branch(branch_id))
);
create policy subscription_pickup_line_read on public.subscription_pickup_request_lines
for select to authenticated using (exists(
 select 1 from public.subscription_pickup_requests r where r.id=request_id
));

-- One canonical representation for owner and branch-scoped operator reads.
create function subscriptions.pickup_request_json(p_id uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select jsonb_build_object(
  'id',r.id,'request_number',r.request_number,'subscription_id',r.subscription_id,
  'branch_id',r.branch_id,'branch_name_ar',b.name_ar,'branch_name_en',b.name_en,
  'plan_name_ar',p.name_ar,'plan_name_en',p.name_en,
  'pickup_date',r.pickup_date,'status',r.status,'quantity',r.quantity,
  'customer_note',r.customer_note,'created_at',r.created_at,'updated_at',r.updated_at,
  'pickup_code',case when r.user_id=auth.uid() then (select k.pickup_code from subscriptions.pickup_request_secrets k where k.request_id=r.id) else null end,
  'remaining_cups',greatest(0,s.cups_entitled+s.cups_carried_over-s.cups_used-s.cups_reserved),
  'cups_reserved',s.cups_reserved,
  'lines',(select coalesce(jsonb_agg(jsonb_build_object(
    'product_id',l.product_id,'name_ar',l.name_ar,'name_en',l.name_en,
    'image_url',l.image_url,'quantity',l.quantity) order by l.product_id),'[]'::jsonb)
    from public.subscription_pickup_request_lines l where l.request_id=r.id)
 ) from public.subscription_pickup_requests r
 join subscriptions.subscriptions s on s.id=r.subscription_id
 join subscriptions.plans p on p.id=s.plan_id
 join core.branches b on b.id=r.branch_id where r.id=p_id;
$$;
revoke all on function subscriptions.pickup_request_json(uuid) from public,anon,authenticated;

create function public.subscription_pickup_branches(p_subscription_id uuid)
returns table(branch_id uuid,code text,name_ar text,name_en text,pickup_date date,remaining_cups integer,cups_reserved integer)
language sql stable security definer set search_path='' as $$
 select b.id,b.code,b.name_ar,b.name_en,(now() at time zone b.time_zone)::date,
 greatest(0,s.cups_entitled+s.cups_carried_over-s.cups_used-s.cups_reserved),s.cups_reserved
 from subscriptions.subscriptions s join subscriptions.plans p on p.id=s.plan_id
 join core.branches b on b.is_active
 where s.id=p_subscription_id and s.user_id=auth.uid() and s.status='active'
 and s.starts_at<=now() and s.ends_at>now() and s.admin_removed_at is null
 and (p.all_branches or exists(select 1 from subscriptions.plan_branches pb where pb.plan_id=p.id and pb.branch_id=b.id))
 order by b.code;
$$;

create function public.subscription_pickup_products(p_subscription_id uuid,p_branch_id uuid)
returns table(product_id uuid,name_ar text,name_en text,image_url text)
language sql stable security definer set search_path='' as $$
 select pr.id,pr.name_ar,pr.name_en,pr.image_url
 from subscriptions.subscriptions s join subscriptions.plans p on p.id=s.plan_id
 join catalog.products pr on pr.is_active and pr.archived_at is null
 cross join lateral catalog.resolve_effective_price(p_branch_id,pr.id,'{}'::uuid[]) ep
 where s.id=p_subscription_id and s.user_id=auth.uid() and s.status='active'
 and s.starts_at<=now() and s.ends_at>now() and s.admin_removed_at is null
 and exists(select 1 from public.subscription_pickup_branches(p_subscription_id) b where b.branch_id=p_branch_id)
 and (p.product_scope='all' or exists(select 1 from subscriptions.plan_products pp where pp.plan_id=p.id and pp.product_id=pr.id))
 and ep.is_available
 order by pr.sort_order,pr.id;
$$;

create function public.my_subscription_pickup_requests(p_subscription_id uuid,p_limit integer default 50)
returns setof jsonb language sql stable security definer set search_path='' as $$
 select subscriptions.pickup_request_json(r.id) from public.subscription_pickup_requests r
 where r.user_id=auth.uid() and r.subscription_id=p_subscription_id
 order by r.created_at desc limit greatest(1,least(coalesce(p_limit,50),100));
$$;

create function public.my_subscription_pickup_request(p_idempotency_key text)
returns jsonb language sql stable security definer set search_path='' as $$
 select subscriptions.pickup_request_json(r.id) from public.subscription_pickup_requests r
 where r.user_id=auth.uid() and r.idempotency_key=p_idempotency_key;
$$;

create function public.place_subscription_pickup_request(
 p_subscription_id uuid,p_branch_id uuid,p_lines jsonb,p_idempotency_key text,p_pickup_date date,
 p_customer_note text default ''
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 uid uuid:=auth.uid(); s subscriptions.subscriptions%rowtype;
 old public.subscription_pickup_requests%rowtype; b core.branches%rowtype;
 lines jsonb; payload jsonb; qty integer; rid uuid;
begin
 if uid is null then raise exception 'authentication required' using errcode='42501'; end if;
 if p_idempotency_key is null or length(p_idempotency_key) not between 8 and 120 then
  raise exception 'invalid request key' using errcode='22023'; end if;
 if p_lines is null or jsonb_typeof(p_lines)<>'array' then
  raise exception 'invalid request lines' using errcode='22023'; end if;
 if jsonb_array_length(p_lines) not between 1 and 50 or length(coalesce(p_customer_note,''))>500 then
  raise exception 'invalid request lines' using errcode='22023'; end if;
 if exists(select 1 from jsonb_array_elements(p_lines) l where
   jsonb_typeof(l)<>'object' or not(l ? 'product_id' and l ? 'quantity') or
   (l->>'product_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' or
   coalesce(l->>'quantity','') !~ '^[1-9][0-9]?$' or
   (select count(*) from jsonb_object_keys(l))<>2
 ) then raise exception 'invalid request lines' using errcode='22023'; end if;
 select jsonb_agg(jsonb_build_object('product_id',(l->>'product_id')::uuid,
       'quantity',(l->>'quantity')::integer) order by (l->>'product_id')::uuid),
        sum((l->>'quantity')::integer)::integer into lines,qty
 from jsonb_array_elements(p_lines) l;
 if qty>1000 or (select count(distinct l->>'product_id') from jsonb_array_elements(lines) l)<>jsonb_array_length(lines) then
  raise exception 'invalid request lines' using errcode='22023'; end if;
 payload:=jsonb_build_object('subscription_id',p_subscription_id,'branch_id',p_branch_id,
   'lines',lines,'pickup_date',p_pickup_date,'customer_note',btrim(coalesce(p_customer_note,'')));
 perform pg_advisory_xact_lock(hashtextextended(uid::text||':subscription-pickup:'||p_idempotency_key,0));
 select * into old from public.subscription_pickup_requests where user_id=uid and idempotency_key=p_idempotency_key;
 if found then
  if old.request_payload is distinct from payload then
   raise exception 'subscription_request_conflict' using errcode='40001'; end if;
  return subscriptions.pickup_request_json(old.id);
 end if;
 select * into s from subscriptions.subscriptions where id=p_subscription_id and user_id=uid for update;
 if not found or s.status<>'active' or s.starts_at>now() or s.ends_at<=now() or s.admin_removed_at is not null then
  raise exception 'subscription not active' using errcode='42501'; end if;
 select * into b from core.branches where id=p_branch_id and is_active;
 if not found or not exists(select 1 from public.subscription_pickup_branches(s.id) x where x.branch_id=b.id) then
  raise exception 'branch not allowed' using errcode='42501'; end if;
 if p_pickup_date is distinct from (now() at time zone b.time_zone)::date then
  raise exception 'pickup date must be today' using errcode='22023'; end if;
 if exists(select 1 from jsonb_array_elements(lines) l where not exists(
   select 1 from public.subscription_pickup_products(s.id,b.id) pr where pr.product_id=(l->>'product_id')::uuid
 )) then raise exception 'product not available in subscription' using errcode='23514'; end if;
 if s.cups_entitled+s.cups_carried_over-s.cups_used-s.cups_reserved<qty then
  raise exception 'not enough cups' using errcode='23514'; end if;
 insert into public.subscription_pickup_requests(user_id,subscription_id,branch_id,pickup_date,quantity,customer_note,idempotency_key,request_payload)
 values(uid,s.id,b.id,(now() at time zone b.time_zone)::date,qty,btrim(coalesce(p_customer_note,'')),p_idempotency_key,payload)
 returning id into rid;
 insert into subscriptions.pickup_request_secrets(request_id) values(rid);
 insert into public.subscription_pickup_request_lines(request_id,product_id,name_ar,name_en,image_url,quantity)
 select rid,pr.id,pr.name_ar,pr.name_en,pr.image_url,(l->>'quantity')::integer
 from jsonb_array_elements(lines) l join catalog.products pr on pr.id=(l->>'product_id')::uuid;
 update subscriptions.subscriptions set cups_reserved=cups_reserved+qty where id=s.id;
 insert into subscriptions.subscription_events(subscription_id,user_id,event_type,payload)
 values(s.id,uid,'pickup_requested',jsonb_build_object('request_id',rid,'branch_id',b.id,'quantity',qty));
 return subscriptions.pickup_request_json(rid);
end;
$$;

create function public.staff_subscription_pickup_requests(p_branch_id uuid default null,p_status text default null,p_limit integer default 100)
returns setof jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or identity.has_permission('orders.read') is not true then
  raise exception 'orders.read permission required' using errcode='42501'; end if;
 if p_branch_id is not null and identity.can_manage_branch(p_branch_id) is not true then
  raise exception 'branch management required' using errcode='42501'; end if;
 if p_status is not null and p_status not in ('pending','preparing','ready','completed','cancelled') then
  raise exception 'invalid request status' using errcode='22023'; end if;
 return query select subscriptions.pickup_request_json(r.id) from public.subscription_pickup_requests r
 where (p_branch_id is null or r.branch_id=p_branch_id) and identity.can_manage_branch(r.branch_id)
 and (p_status is null or r.status=p_status)
 order by (r.status in ('completed','cancelled')),
   case when r.status not in ('completed','cancelled') then r.created_at end asc,r.created_at desc
 limit greatest(1,least(coalesce(p_limit,100),200));
end;
$$;

create function public.update_subscription_pickup_request(p_request_id uuid,p_status text,p_pickup_code text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 uid uuid:=auth.uid(); r public.subscription_pickup_requests%rowtype;
 s subscriptions.subscriptions%rowtype; staff boolean; l record;
begin
 if uid is null then raise exception 'authentication required' using errcode='42501'; end if;
 if p_status is null or p_status not in ('preparing','ready','completed','cancelled') then
  raise exception 'invalid request transition' using errcode='22023'; end if;
 select * into r from public.subscription_pickup_requests where id=p_request_id for update;
 if not found then raise exception 'request not available' using errcode='42501'; end if;
 staff:=identity.has_permission('orders.read') is true and identity.has_permission('orders.status.update') is true
       and identity.can_manage_branch(r.branch_id) is true;
 if not staff and not (r.user_id=uid and p_status='cancelled' and r.status in ('pending','cancelled')) then
  raise exception 'request update not allowed' using errcode='42501'; end if;
 if r.status=p_status then return subscriptions.pickup_request_json(r.id); end if;
 if p_status='completed' and not exists(select 1 from subscriptions.pickup_request_secrets k
     where k.request_id=r.id and k.pickup_code=upper(btrim(p_pickup_code))) then
  raise exception 'invalid pickup code' using errcode='23514'; end if;
 if r.status in ('completed','cancelled') or p_status not in ('preparing','ready','completed','cancelled') or not (
   p_status='cancelled' or (r.status='pending' and p_status='preparing') or
   (r.status='preparing' and p_status='ready') or (r.status='ready' and p_status='completed')
 ) then raise exception 'invalid request transition' using errcode='23514'; end if;
 if p_status in ('completed','cancelled') then
  select * into s from subscriptions.subscriptions where id=r.subscription_id for update;
  if not found or s.cups_reserved<r.quantity then
   raise exception 'subscription reservation mismatch' using errcode='23514'; end if;
  update subscriptions.subscriptions set cups_reserved=cups_reserved-r.quantity,
      cups_used=cups_used+case when p_status='completed' then r.quantity else 0 end
  where id=s.id;
  if p_status='completed' then
   for l in select * from public.subscription_pickup_request_lines where request_id=r.id loop
    insert into subscriptions.subscription_usage(subscription_id,branch_id,product_id,quantity,method,idempotency_key,performed_by)
    values(s.id,r.branch_id,l.product_id,l.quantity,'app_order','subscription-pickup:'||r.id::text||':'||l.product_id::text,uid);
   end loop;
  end if;
 end if;
 update public.subscription_pickup_requests set status=p_status,updated_at=now(),
   completed_at=case when p_status='completed' then now() else completed_at end,
   cancelled_at=case when p_status='cancelled' then now() else cancelled_at end where id=r.id;
 insert into subscriptions.subscription_events(subscription_id,user_id,event_type,payload)
 values(r.subscription_id,r.user_id,'pickup_'||p_status,jsonb_build_object('request_id',r.id,'branch_id',r.branch_id,'quantity',r.quantity,'performed_by',uid));
 return subscriptions.pickup_request_json(r.id);
end;
$$;

-- Existing notification delivery is reused; its failure cannot roll back the
-- customer's entitlement reservation or staff handover transaction.
create function subscriptions.notify_pickup_request() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 begin
  insert into engagement.notifications(user_id,type,title_ar,title_en,body_ar,body_en,payload,related_entity_type,related_entity_id,dedupe_key)
  values(new.user_id,'system','طلب من الاشتراك','Subscription pickup',
    'تم تحديث طلبك رقم '||new.request_number,'Your pickup request '||new.request_number||' was updated.',
    jsonb_build_object('request_id',new.id,'subscription_id',new.subscription_id,'status',new.status,'branch_id',new.branch_id),
    'subscription',new.subscription_id,'subscription-pickup:'||new.id::text||':'||new.status)
  on conflict do nothing;
 exception when others then
  raise log 'Subscription pickup notification unavailable: %',sqlstate;
 end;
 return new;
end;
$$;
revoke all on function subscriptions.notify_pickup_request() from public,anon,authenticated;
create trigger subscription_pickup_notification after insert or update of status on public.subscription_pickup_requests
for each row execute function subscriptions.notify_pickup_request();

revoke all on function public.subscription_pickup_branches(uuid),public.subscription_pickup_products(uuid,uuid),
 public.my_subscription_pickup_requests(uuid,integer),public.my_subscription_pickup_request(text),
 public.place_subscription_pickup_request(uuid,uuid,jsonb,text,date,text),public.staff_subscription_pickup_requests(uuid,text,integer),
 public.update_subscription_pickup_request(uuid,text,text) from public,anon,authenticated;
grant execute on function public.subscription_pickup_branches(uuid),public.subscription_pickup_products(uuid,uuid),
 public.my_subscription_pickup_requests(uuid,integer),public.my_subscription_pickup_request(text),
 public.place_subscription_pickup_request(uuid,uuid,jsonb,text,date,text),public.staff_subscription_pickup_requests(uuid,text,integer),
 public.update_subscription_pickup_request(uuid,text,text) to authenticated;

do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
  alter publication supabase_realtime add table public.subscription_pickup_requests;
 end if;
end $$;
notify pgrst,'reload schema';
commit;
