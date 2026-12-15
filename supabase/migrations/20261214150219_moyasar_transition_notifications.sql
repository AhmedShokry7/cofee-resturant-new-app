-- Future transitions only. No backfill and no delivery until Live activation.
create table payments.moyasar_events (
 id bigint generated always as identity primary key,
 source_name text not null, source_id uuid not null, state text not null,
 order_id uuid, branch_id uuid, customer_id uuid,
 amount_minor bigint, currency_code text,
 recorded_at timestamptz not null default clock_timestamp(),
 unique(source_name,source_id,state)
);
create index moyasar_order_timeline on payments.moyasar_events(order_id,id desc);
create table payments.moyasar_notification_activation(
 singleton boolean primary key default true check(singleton),
 live_since timestamptz not null default clock_timestamp()
);
create table payments.moyasar_deliveries(
 event_id bigint primary key references payments.moyasar_events(id),
 delivered_at timestamptz not null default clock_timestamp()
);
alter table payments.moyasar_events enable row level security;
alter table payments.moyasar_notification_activation enable row level security;
alter table payments.moyasar_deliveries enable row level security;
revoke all on payments.moyasar_events,payments.moyasar_notification_activation,
 payments.moyasar_deliveries from public,anon,authenticated,service_role;

create function payments.record_moyasar_event() returns trigger
language plpgsql security definer set search_path='' as $fn$
declare
 src text:=tg_argv[0]; ref uuid; ord uuid; branch uuid; customer uuid;
 stage text; minor bigint; currency text;
begin
 if src='payment' then
   ref:=new.id; ord:=new.order_id; stage:=new.status;
   if stage='captured' and new.verified_by_server is not true then stage:='unverified'; end if;
   minor:=(new.amount*100)::bigint; currency:=new.currency_code;
 elsif src='refund' then
   ref:=new.id; ord:=new.order_id; stage:=new.status;
   minor:=(coalesce(new.confirmed_amount,new.requested_amount)*100)::bigint; currency:=new.currency_code;
 elsif src='checkout' then
   ref:=new.payment_id; ord:=new.order_id; stage:=new.status; customer:=new.user_id;
   minor:=(new.amount*100)::bigint; currency:=new.currency_code;
 elsif src='review' then
   ref:=new.id; ord:=new.order_id; stage:=new.decision; minor:=new.amount_minor; currency:='SAR';
 elsif src='settlement' then
   ref:=new.settlement_id; branch:=new.branch_id;
   stage:=concat_ws('/',new.kind,new.page,new.ordinal);
 else
   ref:=new.payment_id; stage:=new.kind;
   select t.order_id into ord from payments.payment_transactions t
    where t.provider='moyasar' and t.provider_reference=ref::text limit 1;
 end if;
 if ord is not null then
   select o.user_id,o.branch_id into customer,branch from orders.orders o
    where o.id=ord and o.test_only is not true;
   if not found then return new; end if;
 end if;
 insert into payments.moyasar_events(source_name,source_id,state,order_id,branch_id,customer_id,amount_minor,currency_code)
 values(src,ref,stage,ord,branch,customer,minor,currency)
 on conflict(source_name,source_id,state) do nothing;
 return new;
end $fn$;
revoke all on function payments.record_moyasar_event() from public,anon,authenticated,service_role;
create trigger moyasar_payment_event after insert or update of status,verified_by_server on payments.payment_transactions
 for each row when (new.provider='moyasar') execute function payments.record_moyasar_event('payment');
create trigger moyasar_refund_event after insert or update of status on payments.payment_refunds
 for each row when (new.provider='moyasar') execute function payments.record_moyasar_event('refund');
create trigger moyasar_checkout_event after insert or update of status on public.moyasar_checkout_intents
 for each row execute function payments.record_moyasar_event('checkout');
create trigger moyasar_review_event after insert or update of decision on payments.refund_reviews
 for each row execute function payments.record_moyasar_event('review');
create trigger moyasar_issue_event after insert on public.moyasar_reconciliation_issues
 for each row execute function payments.record_moyasar_event('issue');
create trigger moyasar_settlement_event after insert on payments.moyasar_settlement_issues
 for each row execute function payments.record_moyasar_event('settlement');

create function public.admin_moyasar_order_events(p_order uuid,p_before bigint default null)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select coalesce(jsonb_agg(to_jsonb(e) order by id desc),'[]'::jsonb) from (
  select id,source_name,state,amount_minor,currency_code,recorded_at from payments.moyasar_events
  where order_id=p_order and (p_before is null or id<p_before)
   and identity.is_staff() and identity.has_permission('payments.read')
   and identity.can_manage_branch(branch_id)
  order by id desc limit 51
 ) e
$fn$;
revoke all on function public.admin_moyasar_order_events(uuid,bigint) from public,anon;
grant execute on function public.admin_moyasar_order_events(uuid,bigint) to authenticated;

-- Delivery runs separately from order commits. No activation row is seeded.
create function payments.deliver_moyasar_events() returns integer
language plpgsql security definer set search_path='' as $fn$
declare e payments.moyasar_events; n integer:=0; activation timestamptz; ar text; en text;
begin
 select live_since into activation from payments.moyasar_notification_activation where singleton;
 if not found then return 0; end if;
 for e in select x.* from payments.moyasar_events x
  where x.recorded_at>=activation and not exists(select from payments.moyasar_deliveries d where d.event_id=x.id)
  order by x.id limit 50 for update of x skip locked
 loop
   ar:=null; en:=null;
   if e.source_name='refund' then
     case e.state
     when 'pending' then ar:='طلب الاسترداد قيد المعالجة'; en:='Your refund is processing';
     when 'succeeded' then ar:='تم تأكيد الاسترداد'; en:='Your refund was confirmed';
     when 'failed' then ar:='تعذر الاسترداد، تواصل مع الدعم'; en:='Refund failed. Contact support';
     else ar:='نتحقق من نتيجة الاسترداد'; en:='We are checking your refund'; end case;
   elsif e.source_name in ('checkout','payment') then
     case e.state
     when 'pending' then ar:='نتحقق من الدفع، لا تكرر المحاولة'; en:='Payment pending. Do not pay again';
     when 'failed' then ar:='لم تكتمل عملية الدفع'; en:='Payment failed';
     when 'captured' then
       if e.source_name='payment' then ar:='تم تأكيد الدفع'; en:='Payment confirmed'; end if;
     when 'finalized' then
       if exists(select from payments.moyasar_recovery_schedule where entity_id=e.source_id and attempts>0) then
         ar:='اكتمل التحقق من الدفع وتأكيد الطلب'; en:='Payment verified and order recovered';
       end if;
     else null; end case;
   end if;
   if ar is not null and e.customer_id is not null and
     (e.state<>'pending' or not exists(select from payments.moyasar_events x where
      x.source_name=e.source_name and x.source_id=e.source_id and x.id>e.id)) then
     insert into engagement.notifications(user_id,type,title_ar,title_en,body_ar,body_en,payload,dedupe_key)
     select e.customer_id,'system','تحديث مالي','Payment update',ar,en,
       jsonb_strip_nulls(jsonb_build_object('order_id',e.order_id)),'moyasar:'||e.id
     where exists(select from identity.profiles where id=e.customer_id)
     on conflict(user_id,dedupe_key) where dedupe_key is not null do nothing;
   end if;
   insert into payments.moyasar_deliveries(event_id) values(e.id);
   n:=n+1;
 end loop;
 return n;
end $fn$;
revoke all on function payments.deliver_moyasar_events() from public,anon,authenticated,service_role;
create or replace function public.dispatch_moyasar_reconciliation()
returns boolean language plpgsql security definer set search_path='' as $fn$
declare dispatched boolean;
begin
 dispatched:=payments.dispatch_moyasar_worker('reconcile');
 begin
   perform payments.deliver_moyasar_events();
 exception when others then
   raise warning 'Moyasar notification delivery deferred, SQLSTATE %',sqlstate;
 end;
 return dispatched;
end $fn$;
notify pgrst,'reload schema';
-- Staff are not customer profiles. Resolve branch and permission at read time.
create function public.admin_moyasar_alerts(p_before bigint default null)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select coalesce(jsonb_agg(to_jsonb(e) order by id desc),'[]'::jsonb) from (
  select x.id,x.source_name,x.state,x.recorded_at,b.code branch_code,o.order_number
  from payments.moyasar_events x left join orders.orders o on o.id=x.order_id
  left join core.branches b on b.id=x.branch_id
  where (p_before is null or x.id<p_before)
    and (x.source_name in ('refund','review','issue','settlement') or x.state='unverified')
    and identity.is_staff() and identity.has_permission('payments.read')
    and (case when x.branch_id is null then identity.manages_all_branches()
      else identity.can_manage_branch(x.branch_id) end)
  order by x.id desc limit 51
 ) e
$fn$;
revoke all on function public.admin_moyasar_alerts(bigint) from public,anon;
grant execute on function public.admin_moyasar_alerts(bigint) to authenticated;
