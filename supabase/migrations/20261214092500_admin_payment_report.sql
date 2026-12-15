-- Branch-scoped transaction cohort. Refunds are cumulative against this cohort;
-- this is neither a payout statement nor a bank balance.
create index if not exists payment_report_created on payments.payment_transactions(created_at desc,id desc);
create function public.admin_payment_report(p_from timestamptz,p_to timestamptz,
  p_branch uuid default null,p_status text default null,p_method text default null,
  p_search text default null,p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path=''
as $fn$
declare result jsonb;
begin
 if (identity.is_staff() and identity.has_permission('payments.read')) is not true then
   raise exception 'payments.read required' using errcode='42501'; end if;
 if p_from is null or p_to is null or p_to<=p_from or p_offset is null or p_offset<0
  or length(p_search)>100 then raise exception 'invalid report range' using errcode='22023'; end if;
 with ledger as materialized (
   select t.id,t.order_id,o.order_number,t.provider,t.provider_reference,t.created_at,
     t.paid_at,t.refunded_at,t.status,t.currency_code,t.verified_by_server,
     coalesce(m.code,t.provider,'unknown') method,b.code branch_code,b.id branch_id,
     (t.amount*100)::bigint amount_minor,
     case when t.status='refunded' then (t.amount*100)::bigint
       else coalesce(f.refunded_minor,0) end refunded_minor,
     coalesce(f.pending_count,0) unresolved_refunds
   from payments.payment_transactions t join orders.orders o on o.id=t.order_id
   join core.branches b on b.id=o.branch_id
   left join identity.profiles u on u.id=o.user_id
   left join orders.pos_customers pc on pc.id=o.pos_customer_id
   left join payments.payment_methods m on m.id=t.method_id
   left join lateral (
     select (sum(confirmed_amount) filter(where status='succeeded')*100)::bigint refunded_minor,
       count(*) filter(where status in ('pending','unknown')) pending_count
     from payments.payment_refunds where payment_transaction_id=t.id
   ) f on true
   where o.test_only is not true and identity.can_manage_branch(o.branch_id)
    and t.created_at>=p_from and t.created_at<p_to
    and (p_branch is null or b.id=p_branch)
    and (p_status is null or t.status=p_status)
    and (p_method is null or coalesce(m.code,t.provider,'unknown')=p_method)
    and (nullif(btrim(p_search),'') is null or strpos(lower(concat_ws(' ',o.order_number,
     t.provider_reference,coalesce(u.full_name,pc.full_name),t.id)),lower(btrim(p_search)))>0)
 ), grouped as (
   select currency_code,branch_code,branch_id,method,grouping(branch_code,method) scope,
    count(*) transactions,count(*) filter(where status in ('captured','refunded')) successful,
    count(*) filter(where status='failed') failed,
    count(*) filter(where status in ('pending','authorized')) pending,
    coalesce(sum(amount_minor) filter(where status in ('captured','refunded')),0) gross_minor,
    sum(refunded_minor) refunded_minor,sum(unresolved_refunds) unresolved_refunds
   from ledger group by grouping sets ((currency_code),(currency_code,branch_code,branch_id),(currency_code,method))
 )
 select jsonb_build_object('summary',coalesce((select jsonb_agg(to_jsonb(g) order by currency_code,scope desc,branch_code,method)
    from grouped g),'[]'::jsonb),
    'rows',coalesce((select jsonb_agg(to_jsonb(q) order by created_at desc,id desc) from
    (select * from ledger order by created_at desc,id desc limit 51 offset p_offset) q),'[]'::jsonb))
 into result;
 return result;
end $fn$;
revoke all on function public.admin_payment_report(timestamptz,timestamptz,uuid,text,text,text,integer) from public,anon;
grant execute on function public.admin_payment_report(timestamptz,timestamptz,uuid,text,text,text,integer) to authenticated;
