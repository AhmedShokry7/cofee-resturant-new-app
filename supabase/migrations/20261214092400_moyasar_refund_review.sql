-- Opt-in by branch. No role assignments or business limits are seeded.
insert into identity.permissions(code,name_ar,name_en) values
 ('payments.refund.approve','اعتماد الاسترداد','Approve refunds'),
 ('payments.refund.configure','ضبط سياسة الاسترداد','Configure refund policies')
on conflict(code) do nothing;

create table payments.refund_policy (
 branch_id uuid primary key references core.branches(id),
 allow_full boolean not null, allow_partial boolean not null,
 maximum_minor bigint check(maximum_minor>0),
 approval_minor bigint check(approval_minor>=0),
 version bigint not null default 1
);
create table payments.refund_reviews (
 id uuid primary key default extensions.gen_random_uuid(),
 branch_id uuid not null references core.branches(id),
 order_id uuid not null references orders.orders(id),
 transaction_id uuid not null references payments.payment_transactions(id),
 amount_minor bigint not null check(amount_minor>0),
 prior_minor bigint not null check(prior_minor>=0),
 is_full boolean not null, reason text not null check(length(btrim(reason)) between 1 and 500),
 requested_by uuid not null references auth.users(id), requested_at timestamptz not null default now(),
 policy_version bigint not null, decision text not null check(decision in ('pending','approved','rejected','automatic')),
 decided_by uuid references auth.users(id), decided_at timestamptz,
 refund_id uuid unique references payments.payment_refunds(id),
 check(decided_by is null or decided_by<>requested_by)
);
create unique index refund_one_review on payments.refund_reviews(transaction_id,policy_version,prior_minor)
 where refund_id is null and decision in ('pending','approved','automatic');
create index refund_reviews_branch on payments.refund_reviews(branch_id,requested_at desc);
alter table payments.refund_policy enable row level security;
alter table payments.refund_reviews enable row level security;
revoke all on payments.refund_policy,payments.refund_reviews from public,anon,authenticated;

create function public.admin_refund_policy(p_branch uuid,p_rules jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v payments.refund_policy;
begin
 if not (identity.is_staff() and identity.can_manage_branch(p_branch) and
  identity.has_permission('payments.refund.configure')) is true then
   raise exception 'policy access denied' using errcode='42501'; end if;
 select * into v from payments.refund_policy where branch_id=p_branch for update;
 if p_rules is not null then
   if (p_rules->>'version')::bigint is distinct from coalesce(v.version,0) then
     raise exception 'reload policy' using errcode='PT409'; end if;
   insert into payments.refund_policy as p(branch_id,allow_full,allow_partial,maximum_minor,approval_minor)
   values(p_branch,(p_rules->>'allow_full')::boolean,(p_rules->>'allow_partial')::boolean,
    (p_rules->>'maximum_minor')::bigint,(p_rules->>'approval_minor')::bigint)
   on conflict(branch_id) do update set allow_full=excluded.allow_full,allow_partial=excluded.allow_partial,
    maximum_minor=excluded.maximum_minor, approval_minor=excluded.approval_minor,version=p.version+1
    where p.version=(p_rules->>'version')::bigint returning * into v;
   if not found then raise exception 'reload policy' using errcode='PT409'; end if;
   perform identity.audit('payments.policy_updated','branch',p_branch,null,to_jsonb(v),p_branch);
 end if;
 return to_jsonb(v);
end $fn$;

create function public.admin_request_refund_review(p_order uuid,p_partial_minor bigint,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare policy payments.refund_policy; tx payments.payment_transactions; v_prior bigint;
 v_branch uuid; v_amount bigint; v_review payments.refund_reviews;
begin
 select branch_id into v_branch from orders.orders where id=p_order and payment_status='paid';
 if v_branch is null or (identity.is_staff() and identity.has_permission('orders.cancel')
   and identity.can_manage_branch(v_branch)) is not true then
   raise exception 'refund access denied' using errcode='42501'; end if;
 select * into tx from payments.payment_transactions where order_id=p_order and provider='moyasar'
  and status='captured' and currency_code='SAR' order by created_at desc limit 1 for update;
 if not found then raise exception 'captured SAR payment required'; end if;
 select * into policy from payments.refund_policy where branch_id=v_branch for share;
 if not found then return jsonb_build_object('decision','unconfigured'); end if;
 select coalesce(sum(confirmed_amount)*100,0)::bigint into v_prior from payments.payment_refunds
   where payment_transaction_id=tx.id and status='succeeded';
 v_amount:=coalesce(p_partial_minor,(tx.amount*100)::bigint-v_prior);
 if v_amount<=0 or v_amount>policy.maximum_minor or
    (p_partial_minor is null and not policy.allow_full) or
    (p_partial_minor is not null and (not policy.allow_partial or v_amount+v_prior>=tx.amount*100)) or
    exists(select from payments.payment_refunds where payment_transaction_id=tx.id and status in ('pending','unknown')) then
    raise exception 'refund outside policy or unresolved' using errcode='23514'; end if;
 select * into v_review from payments.refund_reviews where transaction_id=tx.id and prior_minor=v_prior
   and policy_version=policy.version and refund_id is null and decision<>'rejected' for update;
 if found then
   if v_review.requested_by<>auth.uid() or v_review.amount_minor<>v_amount or
      v_review.is_full<>(p_partial_minor is null) then raise exception 'review outstanding' using errcode='PT409'; end if;
 else
   insert into payments.refund_reviews(branch_id,order_id,transaction_id,amount_minor,prior_minor,
    is_full,reason,requested_by,policy_version,decision)
   values(v_branch,p_order,tx.id,v_amount,v_prior,p_partial_minor is null,btrim(p_reason),auth.uid(),policy.version,
    case when v_amount>=policy.approval_minor then 'pending' else 'automatic' end) returning * into v_review;
   perform identity.audit('payments.refund_requested','refund_review',v_review.id,null,null,v_branch);
 end if;
 return jsonb_build_object('decision',v_review.decision,'id',v_review.id);
end $fn$;

create function public.admin_decide_refund(p_review uuid,p_approve boolean)
returns void language plpgsql security definer set search_path='' as $fn$
declare v payments.refund_reviews;
begin
 select r.* into v from payments.refund_reviews r join payments.refund_policy p
   on p.branch_id=r.branch_id and p.version=r.policy_version
   where r.id=p_review and r.decision='pending' for update of r;
 if not found or v.requested_by=auth.uid() or p_approve is null or
   (identity.is_staff() and identity.has_permission('payments.refund.approve')
    and identity.can_manage_branch(v.branch_id)) is not true then
   raise exception 'decision denied' using errcode='42501'; end if;
 update payments.refund_reviews set decision=case when p_approve then 'approved' else 'rejected' end,
    decided_by=auth.uid(),decided_at=now() where id=p_review;
 perform identity.audit('payments.refund_decision','refund_review',p_review,null,jsonb_build_object('approved',p_approve),v.branch_id);
end $fn$;

create function public.admin_refund_reviews(p_offset integer default 0)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) from (
   select r.id,o.order_number,r.amount_minor,r.is_full,r.reason,r.requested_at,r.decision,
          r.decided_at,f.status, r.requested_by=auth.uid() mine, b.code branch_code,
          r.policy_version=p.version current_policy,
          identity.has_permission('payments.refund.approve') may_approve
    from payments.refund_reviews r join orders.orders o on o.id=r.order_id
    join core.branches b on b.id=r.branch_id join payments.refund_policy p on p.branch_id=b.id
    left join payments.payment_refunds f on f.id=r.refund_id
    where identity.is_staff() and identity.can_manage_branch(r.branch_id)
      and (identity.has_permission('payments.read') or identity.has_permission('payments.refund.approve')
       or r.requested_by=auth.uid())
    order by (r.decision='pending' and p.version=r.policy_version) desc,r.requested_at desc,r.id
    limit 51 offset greatest(p_offset,0)
 ) q
$fn$;

create function payments.bind_refund_review() returns trigger language plpgsql security definer set search_path='' as $fn$
declare tx payments.payment_transactions; v_branch uuid; p payments.refund_policy; v_prior bigint; v payments.refund_reviews;
begin
 select * into strict tx from payments.payment_transactions where id=new.payment_transaction_id for update;
 if tx.provider<>'moyasar' or new.status<>'pending' then return new; end if;
 if exists(select from payments.payment_refunds where payment_transaction_id=tx.id and id<>new.id and status in ('pending','unknown')) then
   raise exception 'previous refund unresolved' using errcode='23514'; end if;
 select branch_id into strict v_branch from orders.orders where id=tx.order_id;
 select * into p from payments.refund_policy where branch_id=v_branch for share;
 if not found then return new; end if;
 select coalesce(sum(confirmed_amount)*100,0)::bigint into v_prior from payments.payment_refunds
   where payment_transaction_id=tx.id and status='succeeded';
 select * into v from payments.refund_reviews where transaction_id=tx.id and requested_by=new.requested_by
   and order_id=new.order_id and branch_id=v_branch and policy_version=p.version and prior_minor=v_prior
   and amount_minor=new.requested_amount*100 and decision in ('approved','automatic')
   and refund_id is null and is_full=(new.requested_amount*100+v_prior=tx.amount*100)
   and (is_full or new.idempotency_key='admin-partial-'||id::text) for update;
 if not found then raise exception 'refund review required' using errcode='42501'; end if;
 update payments.refund_reviews set refund_id=new.id where id=v.id;
 return new;
end $fn$;
revoke all on function payments.bind_refund_review() from public,anon,authenticated;
create trigger bind_refund_review after insert on payments.payment_refunds for each row execute function payments.bind_refund_review();
revoke all on function public.admin_refund_policy(uuid,jsonb),public.admin_request_refund_review(uuid,bigint,text),
 public.admin_decide_refund(uuid,boolean),public.admin_refund_reviews(integer) from public,anon;
grant execute on function public.admin_refund_policy(uuid,jsonb),public.admin_request_refund_review(uuid,bigint,text),
 public.admin_decide_refund(uuid,boolean),public.admin_refund_reviews(integer) to authenticated;
