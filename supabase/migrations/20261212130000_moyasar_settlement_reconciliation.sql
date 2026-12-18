-- Provider settlement snapshots are financial evidence. Only documented,
-- non-cardholder fields are retained. All provider writes are service-only.
begin;

create table if not exists payments.moyasar_settlements (
  id uuid primary key,
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  source_currency text,
  invoicing_currency text,
  amount_minor bigint not null,
  fee_minor bigint not null,
  tax_minor bigint not null,
  invoicing_fee_minor bigint,
  invoicing_tax_minor bigint,
  settlement_count integer not null check (settlement_count >= 0),
  provider_created_at timestamptz not null,
  next_page integer not null default 1 check (next_page >= 1),
  total_pages integer,
  status text not null default 'collecting'
    check (status in ('collecting','complete','discrepancy')),
  checked_at timestamptz,
  updated_at timestamptz not null default now()
);
create index if not exists ix_moyasar_settlements_created
  on payments.moyasar_settlements(provider_created_at desc);

create table if not exists payments.moyasar_settlement_lines (
  settlement_id uuid not null references payments.moyasar_settlements(id),
  page integer not null check (page >= 1),
  ordinal integer not null check (ordinal >= 1),
  payment_id uuid not null,
  line_type text not null check (line_type in (
    'payment','refund','void','fee','platform_duties','other_duties',
    'chargeback','chargeback_penalty','installment')),
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  source_currency text,
  invoicing_currency text,
  payment_amount_minor bigint not null,
  amount_minor bigint not null,
  settlement_amount_minor bigint not null,
  fee_minor bigint not null,
  tax_minor bigint not null,
  invoicing_fee_minor bigint,
  invoicing_tax_minor bigint,
  transacted_at timestamptz,
  primary key (settlement_id,page,ordinal)
);
create index if not exists ix_moyasar_settlement_lines_payment
  on payments.moyasar_settlement_lines(payment_id);

create table if not exists payments.moyasar_settlement_issues (
  settlement_id uuid not null references payments.moyasar_settlements(id),
  page integer not null default 0,
  ordinal integer not null default 0,
  kind text not null check (kind in (
    'unmatched_payment','unmatched_refund','payment_amount_mismatch',
    'payment_currency_mismatch','settlement_total_mismatch',
    'settlement_count_mismatch','settlement_snapshot_changed')),
  payment_id uuid,
  branch_id uuid,
  expected_minor bigint,
  observed_minor bigint,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  resolved_at timestamptz,
  primary key (settlement_id,page,ordinal,kind)
);
create index if not exists ix_moyasar_settlement_issues_open
  on payments.moyasar_settlement_issues(last_seen_at desc)
  where resolved_at is null;

alter table payments.moyasar_settlements enable row level security;
alter table payments.moyasar_settlement_lines enable row level security;
alter table payments.moyasar_settlement_issues enable row level security;
revoke all on payments.moyasar_settlements,
  payments.moyasar_settlement_lines,
  payments.moyasar_settlement_issues from public,anon,authenticated;
grant select,insert,update on payments.moyasar_settlements,
  payments.moyasar_settlement_lines,
  payments.moyasar_settlement_issues to service_role;

create table if not exists payments.moyasar_settlement_scan (
  id integer primary key check (id=1),
  next_page integer not null default 1 check (next_page >= 1),
  next_index integer not null default 0 check (next_index >= 0),
  scan_cutoff timestamptz,
  lease_id uuid,
  lease_until timestamptz,
  last_completed_at timestamptz
);
insert into payments.moyasar_settlement_scan(id) values (1)
  on conflict do nothing;
alter table payments.moyasar_settlement_scan enable row level security;
revoke all on payments.moyasar_settlement_scan from public,anon,authenticated;
grant select,update on payments.moyasar_settlement_scan to service_role;

create or replace function public.claim_moyasar_settlement_scan()
returns jsonb language plpgsql security definer set search_path = ''
as $fn$
declare v_row payments.moyasar_settlement_scan%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode='42501';
  end if;
  update payments.moyasar_settlement_scan set
    lease_id=extensions.gen_random_uuid(),lease_until=now()+interval '5 minutes',
    scan_cutoff=coalesce(scan_cutoff,now())
    where id=1 and (lease_until is null or lease_until < now())
    returning * into v_row;
  if not found then return null; end if;
  return jsonb_build_object('lease_id',v_row.lease_id,'next_page',v_row.next_page,
    'next_index',v_row.next_index,'scan_cutoff',v_row.scan_cutoff);
end;
$fn$;
revoke all on function public.claim_moyasar_settlement_scan()
  from public,anon,authenticated;
grant execute on function public.claim_moyasar_settlement_scan() to service_role;

create or replace function public.finish_moyasar_settlement_scan(
  p_lease_id uuid,p_next_page integer,p_next_index integer,
  p_cycle_complete boolean default false
) returns void language plpgsql security definer set search_path = ''
as $fn$
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode='42501';
  end if;
  update payments.moyasar_settlement_scan set next_page=p_next_page,
    next_index=p_next_index,
    scan_cutoff=case when p_cycle_complete then null else scan_cutoff end,
    lease_id=null,lease_until=null,last_completed_at=now()
    where id=1 and lease_id=p_lease_id and lease_until > now()
      and p_next_page >= 1 and p_next_index >= 0;
  if not found then
    raise exception 'settlement scan lease expired' using errcode='23514';
  end if;
end;
$fn$;
revoke all on function public.finish_moyasar_settlement_scan(uuid,integer,integer,boolean)
  from public,anon,authenticated;
grant execute on function public.finish_moyasar_settlement_scan(uuid,integer,integer,boolean)
  to service_role;

create or replace function public.moyasar_settlement_next_page(p_id uuid)
returns integer language plpgsql stable security definer set search_path = ''
as $fn$
declare v_next integer;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode='42501';
  end if;
  select case when status in ('complete','discrepancy') then 0
    else next_page end into v_next
    from payments.moyasar_settlements where id=p_id;
  return coalesce(v_next,1);
end;
$fn$;
revoke all on function public.moyasar_settlement_next_page(uuid)
  from public,anon,authenticated;
grant execute on function public.moyasar_settlement_next_page(uuid)
  to service_role;

create or replace function public.record_moyasar_settlement_page(
  p_settlement jsonb, p_page integer, p_lines jsonb, p_total_pages integer
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_id uuid;
  v_existing payments.moyasar_settlements%rowtype;
  v_line jsonb;
  v_position integer := 0;
  v_new payments.moyasar_settlement_lines%rowtype;
  v_old payments.moyasar_settlement_lines%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode='42501';
  end if;
  if jsonb_typeof(p_settlement) <> 'object' or jsonb_typeof(p_lines) <> 'array'
      or p_page < 1 or p_total_pages < p_page or p_total_pages > 100000 then
    raise exception 'invalid settlement page' using errcode='22023';
  end if;
  v_id := (p_settlement->>'id')::uuid;
  insert into payments.moyasar_settlements(
    id,currency_code,source_currency,invoicing_currency,amount_minor,
    fee_minor,tax_minor,invoicing_fee_minor,invoicing_tax_minor,
    settlement_count,provider_created_at)
  values (
    v_id,p_settlement->>'currency',p_settlement->>'source_currency',
    p_settlement->>'invoicing_currency',(p_settlement->>'amount')::bigint,
    (p_settlement->>'fee')::bigint,(p_settlement->>'tax')::bigint,
    (p_settlement->>'invoicing_fee')::bigint,
    (p_settlement->>'invoicing_tax')::bigint,
    (p_settlement->>'settlement_count')::integer,
    (p_settlement->>'created_at')::timestamptz)
  on conflict (id) do nothing;
  select * into v_existing from payments.moyasar_settlements
    where id=v_id for update;
  if v_existing.currency_code is distinct from p_settlement->>'currency'
    or v_existing.amount_minor is distinct from (p_settlement->>'amount')::bigint
    or v_existing.fee_minor is distinct from (p_settlement->>'fee')::bigint
    or v_existing.tax_minor is distinct from (p_settlement->>'tax')::bigint
    or v_existing.settlement_count is distinct from (p_settlement->>'settlement_count')::integer
    or v_existing.provider_created_at is distinct from (p_settlement->>'created_at')::timestamptz then
    insert into payments.moyasar_settlement_issues(settlement_id,kind,last_seen_at)
      values (v_id,'settlement_snapshot_changed',now())
      on conflict (settlement_id,page,ordinal,kind) do update
        set last_seen_at=now(),resolved_at=null;
    return jsonb_build_object('status','snapshot_changed');
  end if;
  if p_page > v_existing.next_page then
    raise exception 'settlement page gap' using errcode='22023';
  end if;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_position := v_position + 1;
    v_new := row(
      v_id,p_page,v_position,(v_line->>'payment_id')::uuid,
      v_line->>'type',v_line->>'currency',v_line->>'source_currency',
      v_line->>'invoicing_currency',(v_line->>'payment_amount')::bigint,
      (v_line->>'amount')::bigint,(v_line->>'settlement_amount')::bigint,
      (v_line->>'fee')::bigint,(v_line->>'tax')::bigint,
      (v_line->>'invoicing_fee')::bigint,(v_line->>'invoicing_tax')::bigint,
      (v_line->>'transacted_at')::timestamptz
    );
    select * into v_old from payments.moyasar_settlement_lines
      where settlement_id=v_id and page=p_page and ordinal=v_position;
    if found then
      if v_old is distinct from v_new then
        insert into payments.moyasar_settlement_issues(
          settlement_id,page,ordinal,kind,payment_id,last_seen_at)
        values(v_id,p_page,v_position,'settlement_snapshot_changed',v_new.payment_id,now())
        on conflict (settlement_id,page,ordinal,kind) do update
          set last_seen_at=now(),resolved_at=null;
      end if;
    else
      insert into payments.moyasar_settlement_lines
        select (v_new).*;
    end if;
  end loop;
  if (select count(*) from payments.moyasar_settlement_lines
      where settlement_id=v_id and page=p_page) <> v_position then
    insert into payments.moyasar_settlement_issues(
      settlement_id,page,ordinal,kind,last_seen_at)
    values(v_id,p_page,0,'settlement_snapshot_changed',now())
    on conflict (settlement_id,page,ordinal,kind) do update
      set last_seen_at=now(),resolved_at=null;
  end if;
  update payments.moyasar_settlements set
    next_page=greatest(next_page,p_page+1),total_pages=p_total_pages,
    updated_at=now() where id=v_id;
  return jsonb_build_object('status','recorded','next_page',greatest(v_existing.next_page,p_page+1));
end;
$fn$;
revoke all on function public.record_moyasar_settlement_page(jsonb,integer,jsonb,integer)
  from public,anon,authenticated;
grant execute on function public.record_moyasar_settlement_page(jsonb,integer,jsonb,integer)
  to service_role;

create or replace function public.finalize_moyasar_settlement(p_settlement_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $fn$
declare v_s payments.moyasar_settlements%rowtype; v_issues integer;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode='42501';
  end if;
  select * into v_s from payments.moyasar_settlements
    where id=p_settlement_id for update;
  if not found or v_s.total_pages is null or v_s.next_page <= v_s.total_pages
      then
    raise exception 'settlement pages incomplete' using errcode='23514';
  end if;
  -- These issues are recomputed on each completed snapshot. Snapshot-change
  -- issues remain open until an operator reviews the provider inconsistency.
  update payments.moyasar_settlement_issues set resolved_at=now()
    where settlement_id=p_settlement_id and kind <> 'settlement_snapshot_changed'
      and resolved_at is null;
  insert into payments.moyasar_settlement_issues(
    settlement_id,page,ordinal,kind,payment_id,branch_id,
    expected_minor,observed_minor)
  select l.settlement_id,l.page,l.ordinal,
    case when i.payment_id is null and t.id is null then 'unmatched_payment'
      when coalesce(i.currency_code,t.currency_code) <> l.currency_code
        then 'payment_currency_mismatch'
      else 'payment_amount_mismatch' end,
    l.payment_id,coalesce((i.checkout_payload->>'branch_id')::uuid,o.branch_id),
    round(coalesce(i.amount,t.amount)*100)::bigint,l.payment_amount_minor
  from payments.moyasar_settlement_lines l
    left join public.moyasar_checkout_intents i on i.payment_id=l.payment_id
    left join payments.payment_transactions t on t.provider='moyasar'
      and t.provider_reference=l.payment_id::text
    left join orders.orders o on o.id=t.order_id
  where l.settlement_id=p_settlement_id and l.line_type='payment'
    and (i.payment_id is null and t.id is null
      or coalesce(i.currency_code,t.currency_code) <> l.currency_code
      or round(coalesce(i.amount,t.amount)*100)::bigint <> l.payment_amount_minor)
  on conflict (settlement_id,page,ordinal,kind) do update set
    last_seen_at=now(),resolved_at=null,
    expected_minor=excluded.expected_minor,observed_minor=excluded.observed_minor;
  insert into payments.moyasar_settlement_issues(
    settlement_id,page,ordinal,kind,payment_id,branch_id)
  select l.settlement_id,l.page,l.ordinal,'unmatched_refund',l.payment_id,o.branch_id
  from payments.moyasar_settlement_lines l
    left join payments.payment_transactions t on t.provider='moyasar'
      and t.provider_reference=l.payment_id::text
    left join orders.orders o on o.id=t.order_id
  where l.settlement_id=p_settlement_id and l.line_type='refund'
    and not exists (select 1 from payments.payment_refunds r
      where r.payment_transaction_id=t.id and r.status='succeeded')
  on conflict (settlement_id,page,ordinal,kind) do update
    set last_seen_at=now(),resolved_at=null;
  if (select coalesce(sum(settlement_amount_minor),0)
        from payments.moyasar_settlement_lines
        where settlement_id=p_settlement_id) <> v_s.amount_minor then
    insert into payments.moyasar_settlement_issues(
      settlement_id,kind,expected_minor,observed_minor)
    values(p_settlement_id,'settlement_total_mismatch',v_s.amount_minor,
      (select coalesce(sum(settlement_amount_minor),0)
       from payments.moyasar_settlement_lines where settlement_id=p_settlement_id))
    on conflict (settlement_id,page,ordinal,kind) do update
      set last_seen_at=now(),resolved_at=null,
        expected_minor=excluded.expected_minor,observed_minor=excluded.observed_minor;
  end if;
  select count(*) into v_issues from payments.moyasar_settlement_issues
    where settlement_id=p_settlement_id and resolved_at is null;
  update payments.moyasar_settlements set
    status=case when v_issues=0 then 'complete' else 'discrepancy' end,
    checked_at=now(),updated_at=now() where id=p_settlement_id;
  return jsonb_build_object('status',case when v_issues=0 then 'complete'
    else 'discrepancy' end,'issues',v_issues);
end;
$fn$;
revoke all on function public.finalize_moyasar_settlement(uuid)
  from public,anon,authenticated;
grant execute on function public.finalize_moyasar_settlement(uuid) to service_role;

create or replace function public.admin_moyasar_settlement_report(
  p_limit integer default 100,p_offset integer default 0
) returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'payments.read required' using errcode='42501';
  end if;
  with visible_lines as (
    select l.*,coalesce((i.checkout_payload->>'branch_id')::uuid,o.branch_id) branch_id,
      i.order_id checkout_order_id,t.order_id target_order_id
    from payments.moyasar_settlement_lines l
      left join public.moyasar_checkout_intents i on i.payment_id=l.payment_id
      left join payments.payment_transactions t on t.provider='moyasar'
        and t.provider_reference=l.payment_id::text
      left join orders.orders o on o.id=t.order_id
  ), rows as (
    select s.id settlement_id,s.provider_created_at,s.status settlement_status,
      s.currency_code settlement_currency,s.amount_minor settlement_amount_minor,
      s.fee_minor settlement_fee_minor,s.tax_minor settlement_tax_minor,
      s.settlement_count,s.checked_at,l.page,l.ordinal,l.payment_id,
      l.line_type,l.currency_code,l.payment_amount_minor,l.amount_minor,
      l.settlement_amount_minor,l.fee_minor,l.tax_minor,l.transacted_at,
      coalesce(l.checkout_order_id,l.target_order_id) order_id,l.branch_id,
      (select count(*) from payments.moyasar_settlement_issues issue
       where issue.settlement_id=s.id and issue.resolved_at is null
         and (issue.branch_id=l.branch_id or issue.branch_id is null
           and identity.can_manage_branch(null::uuid))) open_issues
    from payments.moyasar_settlements s
      join visible_lines l on l.settlement_id=s.id
    where identity.can_manage_branch(l.branch_id)
    order by s.provider_created_at desc,l.page,l.ordinal
    limit least(greatest(p_limit,1),500)
    offset greatest(p_offset,0)
  ) select coalesce(jsonb_agg(to_jsonb(rows)),'[]'::jsonb)
    into v_result from rows;
  return v_result;
end;
$fn$;
revoke all on function public.admin_moyasar_settlement_report(integer,integer)
  from public,anon;
grant execute on function public.admin_moyasar_settlement_report(integer,integer)
  to authenticated;

-- Absence from a settlement is only a review candidate: settlement timing
-- varies by merchant. This RPC never labels a payment failed or refunded.
create or replace function public.admin_moyasar_unsettled_payments(
  p_before timestamptz default now()-interval '7 days',
  p_limit integer default 500
) returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'payments.read required' using errcode='42501';
  end if;
  with local_payments as (
    select i.payment_id,i.order_id,
      (i.checkout_payload->>'branch_id')::uuid branch_id,
      i.amount,i.currency_code,i.created_at
    from public.moyasar_checkout_intents i
    where i.status in ('captured','finalized') and i.created_at < p_before
    union all
    select t.provider_reference::uuid,t.order_id,o.branch_id,
      t.amount,t.currency_code,t.created_at
    from payments.payment_transactions t
      left join orders.orders o on o.id=t.order_id
    where t.provider='moyasar' and t.status='captured'
      and t.created_at < p_before
      and t.provider_reference ~*
        '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  ) select coalesce(jsonb_agg(jsonb_build_object(
      'payment_id',p.payment_id,'order_id',p.order_id,
      'branch_id',p.branch_id,'amount',p.amount,
      'currency_code',p.currency_code,'created_at',p.created_at
    ) order by p.created_at desc),'[]'::jsonb) into v_result
  from (select * from local_payments p
    where identity.can_manage_branch(p.branch_id)
      and not exists(select 1 from payments.moyasar_settlement_lines l
        where l.payment_id=p.payment_id and l.line_type='payment')
    order by p.created_at desc limit least(greatest(p_limit,1),500)) p;
  return v_result;
end;
$fn$;
revoke all on function public.admin_moyasar_unsettled_payments(timestamptz,integer)
  from public,anon;
grant execute on function public.admin_moyasar_unsettled_payments(timestamptz,integer)
  to authenticated;

create or replace function public.admin_request_moyasar_recheck(p_payment_id uuid)
returns boolean language plpgsql security definer set search_path = ''
as $fn$
declare v_branch uuid; v_found boolean := false;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'payments.read required' using errcode='42501';
  end if;
  select (i.checkout_payload->>'branch_id')::uuid into v_branch
    from public.moyasar_checkout_intents i where i.payment_id=p_payment_id;
  if found then v_found := true; end if;
  if not v_found then
    select o.branch_id into v_branch
      from payments.payment_transactions t
      left join orders.orders o on o.id=t.order_id
      where t.provider='moyasar' and t.provider_reference=p_payment_id::text
      limit 1;
    if found then v_found := true; end if;
  end if;
  if not v_found then
    if not exists(select 1 from public.moyasar_reconciliation_issues
        where payment_id=p_payment_id) then
      raise exception 'payment not found' using errcode='P0002';
    end if;
    if not identity.manages_all_branches() then
      raise exception 'global payment review required' using errcode='42501';
    end if;
  elsif not identity.can_manage_branch(v_branch) then
    raise exception 'payment branch access denied' using errcode='42501';
  end if;
  update public.moyasar_checkout_intents set last_reconciled_at=null
    where payment_id=p_payment_id;
  update payments.payment_transactions set last_reconciled_at=null
    where provider='moyasar' and provider_reference=p_payment_id::text;
  update payments.payment_refunds r set last_reconciled_at=null
    from payments.payment_transactions t
    where r.payment_transaction_id=t.id and t.provider='moyasar'
      and t.provider_reference=p_payment_id::text;
  perform identity.audit('payments.moyasar_recheck_requested','payment',
    p_payment_id,null,null,v_branch);
  return true;
end;
$fn$;
revoke all on function public.admin_request_moyasar_recheck(uuid)
  from public,anon;
grant execute on function public.admin_request_moyasar_recheck(uuid)
  to authenticated;

create or replace function public.dispatch_moyasar_settlement_reconciliation()
returns boolean language plpgsql security definer set search_path = ''
as $fn$
declare v_url text; v_token text;
begin
  select value #>> '{}' into v_url from core.app_settings
    where key='moyasar_settlement_reconcile_url';
  select decrypted_secret into v_token from vault.decrypted_secrets
    where name='moyasar_reconcile_token' order by created_at desc limit 1;
  if v_url is null or v_url !~
    '^https://[a-z0-9-]+[.]supabase[.]co/functions/v1/moyasar-settlement-reconcile$'
    or v_token is null or length(v_token)<32 then
    return false;
  end if;
  perform net.http_post(url:=v_url,body:='{}'::jsonb,
    headers:=jsonb_build_object('Content-Type','application/json',
      'x-reconcile-secret',v_token),timeout_milliseconds:=10000);
  return true;
end;
$fn$;
revoke all on function public.dispatch_moyasar_settlement_reconciliation()
  from public,anon,authenticated;
do $job$
begin
  if exists(select 1 from pg_extension where extname='pg_cron') then
    perform cron.schedule('moyasar-settlement-scan-hourly','17 * * * *',
      'select public.dispatch_moyasar_settlement_reconciliation();');
  end if;
end;
$job$;

notify pgrst,'reload schema';
commit;
