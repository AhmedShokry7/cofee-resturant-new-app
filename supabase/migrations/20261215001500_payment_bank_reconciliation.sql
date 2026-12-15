begin;
set local lock_timeout='2s';
set local statement_timeout='15s';

insert into identity.permissions(code,name_ar,name_en,description) values
 ('payments.bank_reconciliation.read','عرض التسوية البنكية','Read bank reconciliation','Read bank statements and reconciliation results.'),
 ('payments.bank_reconciliation.import','استيراد كشف بنكي','Import bank statements','Import validated bank statement files.'),
 ('payments.bank_reconciliation.match','اقتراح مطابقة بنكية','Propose bank matches','Propose settlement allocations for bank deposits.'),
 ('payments.bank_reconciliation.approve','اعتماد المطابقة البنكية','Approve bank matches','Approve or reject a separately proposed bank match.')
on conflict(code) do nothing;

create table payments.bank_statement_imports (
 id uuid primary key default extensions.gen_random_uuid(),
 bank_account_key text not null check(length(btrim(bank_account_key)) between 2 and 100),
 source_file_name text not null check(length(source_file_name) between 1 and 180),
 content_sha256 text not null check(content_sha256 ~ '^[0-9a-f]{64}$'),
 imported_by uuid not null references auth.users(id) on delete restrict,
 imported_at timestamptz not null default clock_timestamp(),
 row_count integer not null check(row_count between 1 and 5000),
 unique(bank_account_key,content_sha256)
);
create index ix_bank_statement_imports_recent on payments.bank_statement_imports(imported_at desc,id desc);
alter table payments.bank_statement_imports enable row level security;
revoke all on payments.bank_statement_imports from public,anon,authenticated,service_role;

create table payments.bank_statement_lines (
 id uuid primary key default extensions.gen_random_uuid(),
 import_id uuid not null references payments.bank_statement_imports(id) on delete restrict,
 source_row_number integer not null check(source_row_number>0),
 transaction_at timestamptz not null,
 reference text check(reference is null or length(reference)<=200),
 description text check(description is null or length(description)<=500),
 currency_code text not null check(currency_code ~ '^[A-Z]{3}$'),
 amount_minor bigint not null check(amount_minor<>0),
 balance_minor bigint,
 source_fingerprint text not null check(source_fingerprint ~ '^[0-9a-f]{64}$'),
 duplicate_of uuid references payments.bank_statement_lines(id) on delete restrict,
 reconciliation_status text not null default 'unmatched'
   check(reconciliation_status in ('unmatched','pending_review','partial','matched','discrepancy','duplicate')),
 version bigint not null default 1 check(version>0),
 unique(import_id,source_row_number)
);
create index ix_bank_statement_lines_date on payments.bank_statement_lines(transaction_at desc,id desc);
create index ix_bank_statement_lines_fingerprint on payments.bank_statement_lines(source_fingerprint);
alter table payments.bank_statement_lines enable row level security;
revoke all on payments.bank_statement_lines from public,anon,authenticated,service_role;

create table payments.bank_reconciliation_matches (
 id uuid primary key default extensions.gen_random_uuid(),
 bank_line_id uuid not null references payments.bank_statement_lines(id) on delete restrict,
 status text not null check(status in ('pending_approval','approved','rejected')),
 reason text not null check(length(btrim(reason)) between 10 and 500),
 created_by uuid not null references auth.users(id) on delete restrict,
 created_at timestamptz not null default clock_timestamp(),
 reviewed_by uuid references auth.users(id) on delete restrict,
 reviewed_at timestamptz,
 review_reason text,
 check((status='pending_approval' and reviewed_by is null and reviewed_at is null)
    or (status<>'pending_approval' and reviewed_by is not null and reviewed_at is not null))
);
create index ix_bank_reconciliation_matches_line on payments.bank_reconciliation_matches(bank_line_id,status);
alter table payments.bank_reconciliation_matches enable row level security;
revoke all on payments.bank_reconciliation_matches from public,anon,authenticated,service_role;

create table payments.bank_reconciliation_allocations (
 match_id uuid not null references payments.bank_reconciliation_matches(id) on delete restrict,
 settlement_id uuid not null references payments.moyasar_settlements(id) on delete restrict,
 allocated_minor bigint not null check(allocated_minor>0),
 primary key(match_id,settlement_id)
);
create index ix_bank_reconciliation_allocations_settlement on payments.bank_reconciliation_allocations(settlement_id);
alter table payments.bank_reconciliation_allocations enable row level security;
revoke all on payments.bank_reconciliation_allocations from public,anon,authenticated,service_role;

create table payments.bank_reconciliation_audit (
 id bigint generated always as identity primary key,
 bank_line_id uuid references payments.bank_statement_lines(id) on delete restrict,
 match_id uuid references payments.bank_reconciliation_matches(id) on delete restrict,
 action text not null check(action in ('imported','duplicate_detected','match_proposed','match_approved','match_rejected','discrepancy_marked')),
 actor_id uuid not null references auth.users(id) on delete restrict,
 reason text not null check(length(btrim(reason)) between 10 and 500),
 before_state jsonb not null,
 after_state jsonb not null,
 recorded_at timestamptz not null default clock_timestamp()
);
create index ix_bank_reconciliation_audit_recent on payments.bank_reconciliation_audit(recorded_at desc,id desc);
alter table payments.bank_reconciliation_audit enable row level security;
revoke all on payments.bank_reconciliation_audit from public,anon,authenticated,service_role;

create or replace function public.admin_import_bank_statement(
 p_bank_account_key text,p_source_file_name text,p_content_sha256 text,p_lines jsonb
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v_import_id uuid; line jsonb; row_no integer; amount_minor bigint; balance_minor bigint;
        transaction_at timestamptz; currency text; reference_value text; description_value text;
        fingerprint text; duplicate_id uuid; imported_count integer:=0; duplicate_count integer:=0;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.import') is not true then
   raise exception 'global bank reconciliation import permission required' using errcode='42501'; end if;
 if p_bank_account_key is null or length(btrim(p_bank_account_key)) not between 2 and 100 or
    p_source_file_name is null or length(p_source_file_name) not between 1 and 180 or
    position('/' in p_source_file_name)>0 or position(chr(92) in p_source_file_name)>0 or
    p_content_sha256 is null or p_content_sha256 !~ '^[0-9a-f]{64}$' or
    p_lines is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines) not between 1 and 5000 then
   raise exception 'invalid bank statement import' using errcode='22023'; end if;
 insert into payments.bank_statement_imports(bank_account_key,source_file_name,content_sha256,imported_by,row_count)
 values(btrim(p_bank_account_key),btrim(p_source_file_name),p_content_sha256,auth.uid(),jsonb_array_length(p_lines))
 on conflict(bank_account_key,content_sha256) do nothing returning id into v_import_id;
 if v_import_id is null then
   select id into v_import_id from payments.bank_statement_imports
    where bank_account_key=btrim(p_bank_account_key) and content_sha256=p_content_sha256;
   return jsonb_build_object('import_id',v_import_id,'duplicate_file',true,'rows',0,'duplicate_rows',0);
 end if;
 for line in select value from jsonb_array_elements(p_lines) loop
   begin row_no:=(line->>'row_number')::integer; transaction_at:=(line->>'transaction_at')::timestamptz;
     amount_minor:=(line->>'amount_minor')::bigint;
     balance_minor:=nullif(line->>'balance_minor','')::bigint;
   exception when others then raise exception 'invalid bank statement row' using errcode='22023'; end;
   currency:=upper(coalesce(line->>'currency_code',''));
   reference_value:=nullif(btrim(line->>'reference'),'');
   description_value:=nullif(btrim(line->>'description'),'');
   if row_no is null or row_no<1 or transaction_at is null or amount_minor is null or amount_minor=0 or
      currency !~ '^[A-Z]{3}$' or length(coalesce(reference_value,''))>200 or
      length(coalesce(description_value,''))>500 then
     raise exception 'invalid bank statement row' using errcode='22023'; end if;
   fingerprint:=encode(extensions.digest(convert_to(jsonb_build_array(
     btrim(p_bank_account_key),transaction_at,currency,amount_minor,
     coalesce(reference_value,''),balance_minor)::text,'UTF8'),'sha256'),'hex');
   duplicate_id:=null;
   if reference_value is not null or balance_minor is not null then
     select id into duplicate_id from payments.bank_statement_lines
       where source_fingerprint=fingerprint order by id limit 1;
   end if;
   insert into payments.bank_statement_lines(import_id,source_row_number,transaction_at,
     reference,description,currency_code,amount_minor,balance_minor,source_fingerprint,
     duplicate_of,reconciliation_status)
   values(v_import_id,row_no,transaction_at,reference_value,description_value,currency,
     amount_minor,balance_minor,fingerprint,duplicate_id,
     case when duplicate_id is null then 'unmatched' else 'duplicate' end);
   imported_count:=imported_count+1;
   if duplicate_id is not null then duplicate_count:=duplicate_count+1; end if;
 end loop;
 insert into payments.bank_reconciliation_audit(bank_line_id,action,actor_id,reason,before_state,after_state)
 select l.id,case when l.duplicate_of is null then 'imported' else 'duplicate_detected' end,
   auth.uid(),'Synthetic or bank statement import recorded','{}'::jsonb,
   jsonb_build_object('import_id',v_import_id,'source_row_number',l.source_row_number,
     'amount_minor',l.amount_minor,'currency_code',l.currency_code,
     'duplicate_of',l.duplicate_of)
 from payments.bank_statement_lines l where l.import_id=v_import_id;
 perform identity.audit('payments.bank_statement_imported','bank_statement_import',v_import_id,
   null,jsonb_build_object('rows',imported_count,'duplicates',duplicate_count),null);
 return jsonb_build_object('import_id',v_import_id,'duplicate_file',false,
   'rows',imported_count,'duplicate_rows',duplicate_count);
end $fn$;
revoke all on function public.admin_import_bank_statement(text,text,text,jsonb) from public,anon;
grant execute on function public.admin_import_bank_statement(text,text,text,jsonb) to authenticated;

create or replace function public.admin_bank_reconciliation_candidates(p_bank_line_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare result jsonb;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.read') is not true then
   raise exception 'global bank reconciliation read permission required' using errcode='42501'; end if;
 if not exists(select from payments.bank_statement_lines where id=p_bank_line_id and amount_minor>0
   and duplicate_of is null) then raise exception 'deposit line unavailable' using errcode='P0002'; end if;
 select coalesce(jsonb_agg(jsonb_build_object(
   'settlement_id',s.id,'currency_code',s.currency_code,'amount_minor',s.amount_minor,
   'fee_minor',s.fee_minor,'tax_minor',s.tax_minor,'provider_created_at',s.provider_created_at,
   'provider_status',s.status,'allocated_minor',coalesce(a.allocated_minor,0),
   'available_minor',s.amount_minor-coalesce(a.allocated_minor,0),
   'source_label','provider_settlement_not_bank_confirmation') order by s.provider_created_at desc),'[]'::jsonb)
 into result
 from payments.bank_statement_lines b
 join payments.bank_statement_imports i on i.id=b.import_id
 join payments.moyasar_settlements s on s.currency_code=b.currency_code and s.status='complete'
 left join lateral (select sum(ra.allocated_minor)::bigint allocated_minor
   from payments.bank_reconciliation_allocations ra
   join payments.bank_reconciliation_matches rm on rm.id=ra.match_id
   where ra.settlement_id=s.id and rm.status in ('pending_approval','approved')) a on true
 where b.id=p_bank_line_id and b.amount_minor>0 and b.duplicate_of is null
   and s.amount_minor>coalesce(a.allocated_minor,0)
   and abs(extract(epoch from s.provider_created_at-b.transaction_at))<=45*24*60*60;
 return result;
end $fn$;
revoke all on function public.admin_bank_reconciliation_candidates(uuid) from public,anon;
grant execute on function public.admin_bank_reconciliation_candidates(uuid) to authenticated;

create or replace function public.admin_propose_bank_match(
 p_bank_line_id uuid,p_expected_version bigint,p_allocations jsonb,p_reason text
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare bank_line payments.bank_statement_lines%rowtype; allocation jsonb; v_settlement_id uuid;
        requested bigint; total_requested bigint:=0; already_line bigint; already_settlement bigint;
        settlement payments.moyasar_settlements%rowtype; match_id uuid; allocation_count integer;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.match') is not true then
   raise exception 'global bank reconciliation match permission required' using errcode='42501'; end if;
 if p_reason is null or length(btrim(p_reason)) not between 10 and 500 or
    jsonb_typeof(p_allocations)<>'array' or jsonb_array_length(p_allocations) not between 1 and 100 then
   raise exception 'invalid bank match proposal' using errcode='22023'; end if;
 select count(*)::integer,count(distinct value->>'settlement_id')::integer into allocation_count,already_settlement
  from jsonb_array_elements(p_allocations);
 if allocation_count<>already_settlement then
   raise exception 'settlement allocations must be unique' using errcode='22023'; end if;
 select * into bank_line from payments.bank_statement_lines where id=p_bank_line_id for update;
 if not found or bank_line.duplicate_of is not null or bank_line.amount_minor<=0 then
   raise exception 'deposit line is not eligible for matching' using errcode='22023'; end if;
 if bank_line.version<>p_expected_version then raise exception 'bank row changed; reload before matching' using errcode='PT409'; end if;
 select coalesce(sum(a.allocated_minor),0) into already_line
 from payments.bank_reconciliation_allocations a join payments.bank_reconciliation_matches m on m.id=a.match_id
 where m.bank_line_id=p_bank_line_id and m.status in ('pending_approval','approved');
 for allocation in select value from jsonb_array_elements(p_allocations) order by value->>'settlement_id' loop
   begin v_settlement_id:=(allocation->>'settlement_id')::uuid; requested:=(allocation->>'allocated_minor')::bigint;
   exception when others then raise exception 'invalid settlement allocation' using errcode='22023'; end;
   if requested<=0 then raise exception 'allocation must be positive' using errcode='22023'; end if;
   select * into settlement from payments.moyasar_settlements where id=v_settlement_id for update;
   if not found or settlement.status<>'complete' or settlement.currency_code<>bank_line.currency_code then
     raise exception 'settlement is unavailable or has a different currency' using errcode='22023'; end if;
   select coalesce(sum(a.allocated_minor),0) into already_settlement
   from payments.bank_reconciliation_allocations a join payments.bank_reconciliation_matches m on m.id=a.match_id
   where a.settlement_id=v_settlement_id and m.status in ('pending_approval','approved');
   if already_settlement+requested>settlement.amount_minor then
     raise exception 'settlement would be over-allocated' using errcode='PT409'; end if;
   total_requested:=total_requested+requested;
 end loop;
 if already_line+total_requested>bank_line.amount_minor then
   raise exception 'bank deposit would be over-allocated' using errcode='PT409'; end if;
 insert into payments.bank_reconciliation_matches(bank_line_id,status,reason,created_by)
 values(p_bank_line_id,'pending_approval',btrim(p_reason),auth.uid()) returning id into match_id;
 for allocation in select value from jsonb_array_elements(p_allocations) loop
   insert into payments.bank_reconciliation_allocations(match_id,settlement_id,allocated_minor)
   values(match_id,(allocation->>'settlement_id')::uuid,(allocation->>'allocated_minor')::bigint);
 end loop;
 update payments.bank_statement_lines set reconciliation_status='pending_review',version=version+1 where id=p_bank_line_id;
 insert into payments.bank_reconciliation_audit(bank_line_id,match_id,action,actor_id,reason,before_state,after_state)
 values(p_bank_line_id,match_id,'match_proposed',auth.uid(),btrim(p_reason),
   jsonb_build_object('status',bank_line.reconciliation_status,'version',bank_line.version),
   jsonb_build_object('status','pending_approval','allocated_minor',total_requested));
 perform identity.audit('payments.bank_match_proposed','bank_statement_line',p_bank_line_id,
   jsonb_build_object('status',bank_line.reconciliation_status),
   jsonb_build_object('match_id',match_id,'status','pending_approval'),null);
 return jsonb_build_object('match_id',match_id,'status','pending_approval','allocated_minor',total_requested);
end $fn$;
revoke all on function public.admin_propose_bank_match(uuid,bigint,jsonb,text) from public,anon;
grant execute on function public.admin_propose_bank_match(uuid,bigint,jsonb,text) to authenticated;

create or replace function public.admin_review_bank_match(
 p_match_id uuid,p_approve boolean,p_reason text
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare proposal payments.bank_reconciliation_matches%rowtype; bank_line payments.bank_statement_lines%rowtype;
        line_used bigint; this_amount bigint; proposal_amount bigint; v_settlement_id uuid; settlement payments.moyasar_settlements%rowtype;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.approve') is not true then
   raise exception 'global bank reconciliation approval permission required' using errcode='42501'; end if;
 if p_reason is null or length(btrim(p_reason)) not between 10 and 500 then
   raise exception 'a review reason is required' using errcode='22023'; end if;
 select * into proposal from payments.bank_reconciliation_matches where id=p_match_id for update;
 if not found or proposal.status<>'pending_approval' then
   raise exception 'bank match is no longer pending review' using errcode='PT409'; end if;
 if p_approve and proposal.created_by=auth.uid() then
   raise exception 'a different authorized reviewer must approve this match' using errcode='42501'; end if;
 select * into bank_line from payments.bank_statement_lines where id=proposal.bank_line_id for update;
 select coalesce(sum(a.allocated_minor),0) into line_used
 from payments.bank_reconciliation_allocations a join payments.bank_reconciliation_matches m on m.id=a.match_id
 where m.bank_line_id=bank_line.id and m.status in ('pending_approval','approved') and m.id<>p_match_id;
 select coalesce(sum(allocated_minor),0) into this_amount
 from payments.bank_reconciliation_allocations where match_id=p_match_id;
 proposal_amount:=this_amount;
 if p_approve and line_used+this_amount>bank_line.amount_minor then
   raise exception 'bank deposit capacity changed; proposal cannot be approved' using errcode='PT409'; end if;
 for v_settlement_id in select a.settlement_id from payments.bank_reconciliation_allocations a
   where a.match_id=p_match_id order by a.settlement_id loop
   select * into settlement from payments.moyasar_settlements where id=v_settlement_id for update;
   select coalesce(sum(a.allocated_minor),0) into line_used
   from payments.bank_reconciliation_allocations a join payments.bank_reconciliation_matches m on m.id=a.match_id
   where a.settlement_id=v_settlement_id and m.status in ('pending_approval','approved') and m.id<>p_match_id;
   select allocated_minor into this_amount from payments.bank_reconciliation_allocations
    where match_id=p_match_id and bank_reconciliation_allocations.settlement_id=v_settlement_id;
   if p_approve and (settlement.status<>'complete' or line_used+this_amount>settlement.amount_minor) then
     raise exception 'settlement capacity changed; proposal cannot be approved' using errcode='PT409'; end if;
 end loop;
 update payments.bank_reconciliation_matches set status=case when p_approve then 'approved' else 'rejected' end,
   reviewed_by=auth.uid(),reviewed_at=clock_timestamp(),review_reason=btrim(p_reason) where id=p_match_id;
 select coalesce(sum(a.allocated_minor),0) into line_used
 from payments.bank_reconciliation_allocations a join payments.bank_reconciliation_matches m on m.id=a.match_id
 where m.bank_line_id=bank_line.id and m.status='approved';
 update payments.bank_statement_lines set reconciliation_status=case
   when line_used>=amount_minor then 'matched'
   when line_used>0 then 'partial'
   when exists(select from payments.bank_reconciliation_matches m where m.bank_line_id=bank_line.id and m.status='pending_approval') then 'pending_review'
   else 'unmatched' end,version=version+1 where id=bank_line.id;
 insert into payments.bank_reconciliation_audit(bank_line_id,match_id,action,actor_id,reason,before_state,after_state)
 values(bank_line.id,p_match_id,case when p_approve then 'match_approved' else 'match_rejected' end,
   auth.uid(),btrim(p_reason),jsonb_build_object('status',proposal.status,'version',bank_line.version),
   jsonb_build_object('status',case when p_approve then 'approved' else 'rejected' end,
     'allocated_minor',proposal_amount));
 perform identity.audit(case when p_approve then 'payments.bank_match_approved' else 'payments.bank_match_rejected' end,
   'bank_statement_line',bank_line.id,jsonb_build_object('match_id',p_match_id,'status',proposal.status),
   jsonb_build_object('match_id',p_match_id,'status',case when p_approve then 'approved' else 'rejected' end),null);
 return jsonb_build_object('match_id',p_match_id,'status',case when p_approve then 'approved' else 'rejected' end);
end $fn$;
revoke all on function public.admin_review_bank_match(uuid,boolean,text) from public,anon;
grant execute on function public.admin_review_bank_match(uuid,boolean,text) to authenticated;

create or replace function public.admin_mark_bank_discrepancy(
 p_bank_line_id uuid,p_expected_version bigint,p_reason text
) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare bank_line payments.bank_statement_lines%rowtype; approved_minor bigint;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.match') is not true then
   raise exception 'global bank reconciliation match permission required' using errcode='42501'; end if;
 if p_reason is null or length(btrim(p_reason)) not between 10 and 500 then
   raise exception 'a discrepancy reason is required' using errcode='22023'; end if;
 select * into bank_line from payments.bank_statement_lines where id=p_bank_line_id for update;
 if not found or bank_line.duplicate_of is not null then raise exception 'bank line unavailable' using errcode='P0002'; end if;
 if bank_line.version<>p_expected_version then raise exception 'bank row changed; reload before retrying' using errcode='PT409'; end if;
 select coalesce(sum(a.allocated_minor),0) into approved_minor
 from payments.bank_reconciliation_allocations a join payments.bank_reconciliation_matches m on m.id=a.match_id
 where m.bank_line_id=p_bank_line_id and m.status='approved';
 if bank_line.amount_minor>0 and approved_minor>=bank_line.amount_minor then
   raise exception 'a fully matched deposit cannot be marked discrepant' using errcode='PT409'; end if;
 update payments.bank_statement_lines set reconciliation_status='discrepancy',version=version+1 where id=p_bank_line_id;
 insert into payments.bank_reconciliation_audit(bank_line_id,action,actor_id,reason,before_state,after_state)
 values(p_bank_line_id,'discrepancy_marked',auth.uid(),btrim(p_reason),
   jsonb_build_object('status',bank_line.reconciliation_status,'version',bank_line.version),
   jsonb_build_object('status','discrepancy','approved_minor',approved_minor));
 perform identity.audit('payments.bank_discrepancy_marked','bank_statement_line',p_bank_line_id,
   jsonb_build_object('status',bank_line.reconciliation_status),jsonb_build_object('status','discrepancy'),null);
 return jsonb_build_object('bank_line_id',p_bank_line_id,'status','discrepancy','approved_minor',approved_minor);
end $fn$;
revoke all on function public.admin_mark_bank_discrepancy(uuid,bigint,text) from public,anon;
grant execute on function public.admin_mark_bank_discrepancy(uuid,bigint,text) to authenticated;

create or replace function public.admin_bank_reconciliation_report(
 p_from timestamptz default null,p_to timestamptz default null,p_branch_id uuid default null,
 p_limit integer default 100,p_offset integer default 0
) returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare result jsonb; summary jsonb;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.read') is not true then
   raise exception 'global bank reconciliation read permission required' using errcode='42501'; end if;
 if p_from is not null and p_to is not null and p_to<=p_from then
   raise exception 'invalid reconciliation date range' using errcode='22023'; end if;
 with filtered as (
   select l.*,i.bank_account_key,i.source_file_name,i.imported_at,
    (select coalesce(sum(a.allocated_minor),0) from payments.bank_reconciliation_allocations a
      join payments.bank_reconciliation_matches m on m.id=a.match_id
      where m.bank_line_id=l.id and m.status='approved') approved_minor,
    (select coalesce(sum(a.allocated_minor),0) from payments.bank_reconciliation_allocations a
      join payments.bank_reconciliation_matches m on m.id=a.match_id
      where m.bank_line_id=l.id and m.status='pending_approval') pending_minor
   from payments.bank_statement_lines l join payments.bank_statement_imports i on i.id=l.import_id
   where (p_from is null or l.transaction_at>=p_from) and (p_to is null or l.transaction_at<p_to)
    and (p_branch_id is null or exists(
      select from payments.bank_reconciliation_allocations a
      join payments.bank_reconciliation_matches m on m.id=a.match_id and m.status in ('pending_approval','approved')
      join payments.moyasar_settlement_lines sl on sl.settlement_id=a.settlement_id
      left join public.moyasar_checkout_intents ci on ci.payment_id=sl.payment_id
      left join payments.payment_transactions pt on pt.provider='moyasar' and pt.provider_reference=sl.payment_id::text
      left join orders.orders o on o.id=pt.order_id
      where m.bank_line_id=l.id and coalesce((ci.checkout_payload->>'branch_id')::uuid,o.branch_id)=p_branch_id))
 ), totals as (
   select currency_code,count(*)::integer row_count,
     sum(amount_minor)::bigint bank_amount_minor,sum(approved_minor)::bigint approved_minor,
     sum(pending_minor)::bigint pending_minor,
     sum(amount_minor-approved_minor)::bigint remaining_minor
   from filtered group by currency_code
 ), page_rows as (
   select f.* from filtered f order by f.transaction_at desc,f.id desc
    limit least(greatest(coalesce(p_limit,100),1),500) offset greatest(coalesce(p_offset,0),0)
 )
 select jsonb_build_object(
   'rows',coalesce((select jsonb_agg(jsonb_build_object(
     'id',p.id,'import_id',p.import_id,'source_row_number',p.source_row_number,
     'bank_account_key',p.bank_account_key,'source_file_name',p.source_file_name,
     'transaction_at',p.transaction_at,'reference',p.reference,'description',p.description,
     'currency_code',p.currency_code,'amount_minor',p.amount_minor,'balance_minor',p.balance_minor,
     'duplicate_of',p.duplicate_of,'reconciliation_status',p.reconciliation_status,'version',p.version,
     'approved_minor',p.approved_minor,'pending_minor',p.pending_minor,
     'remaining_minor',p.amount_minor-p.approved_minor,
     'provider_allocations',coalesce((select jsonb_agg(jsonb_build_object(
       'match_id',m.id,'match_status',m.status,'match_created_by',m.created_by,
       'match_reviewed_by',m.reviewed_by,'match_reason',m.reason,'settlement_id',s.id,
       'allocated_minor',a.allocated_minor,'provider_amount_minor',s.amount_minor,
       'provider_fee_minor',s.fee_minor,'provider_tax_minor',s.tax_minor,
       'provider_created_at',s.provider_created_at,
       'independent_bank_confirmation',false)
       order by s.provider_created_at desc)
       from payments.bank_reconciliation_allocations a
       join payments.bank_reconciliation_matches m on m.id=a.match_id
       join payments.moyasar_settlements s on s.id=a.settlement_id where m.bank_line_id=p.id),'[]'::jsonb)
    ) order by p.transaction_at desc,p.id desc) from page_rows p),'[]'::jsonb),
   'summary_by_currency',coalesce((select jsonb_agg(to_jsonb(t) order by t.currency_code) from totals t),'[]'::jsonb),
   'offset',greatest(coalesce(p_offset,0),0),'limit',least(greatest(coalesce(p_limit,100),1),500),
   'next_offset',case when (select count(*) from filtered)>greatest(coalesce(p_offset,0),0)+least(greatest(coalesce(p_limit,100),1),500)
     then greatest(coalesce(p_offset,0),0)+least(greatest(coalesce(p_limit,100),1),500) else null end)
 into result;
 return result;
end $fn$;
revoke all on function public.admin_bank_reconciliation_report(timestamptz,timestamptz,uuid,integer,integer) from public,anon;
grant execute on function public.admin_bank_reconciliation_report(timestamptz,timestamptz,uuid,integer,integer) to authenticated;

create or replace function public.admin_bank_reconciliation_audit(
 p_bank_line_id uuid,p_before bigint default null
) returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare result jsonb;
begin
 if identity.is_staff() is not true or identity.manages_all_branches() is not true or
    identity.has_permission('payments.bank_reconciliation.read') is not true then
   raise exception 'global bank reconciliation read permission required' using errcode='42501'; end if;
 if not exists(select from payments.bank_statement_lines where id=p_bank_line_id) then
   raise exception 'bank line unavailable' using errcode='P0002'; end if;
 select coalesce(jsonb_agg(to_jsonb(a) order by a.id desc),'[]'::jsonb) into result from (
   select h.id,h.action,h.actor_id,sm.full_name actor_name,h.reason,h.before_state,h.after_state,h.recorded_at
   from payments.bank_reconciliation_audit h
   left join identity.staff_members sm on sm.user_id=h.actor_id
   where h.bank_line_id=p_bank_line_id and (p_before is null or h.id<p_before)
   order by h.id desc limit 101
 ) a;
 return result;
end $fn$;
revoke all on function public.admin_bank_reconciliation_audit(uuid,bigint) from public,anon;
grant execute on function public.admin_bank_reconciliation_audit(uuid,bigint) to authenticated;

notify pgrst,'reload schema';
commit;
