-- Synthetic local-only bank statement workflow. Every row is rolled back.
\set ON_ERROR_STOP on
begin;

do $contract$
begin
 if to_regprocedure('public.admin_import_bank_statement(text,text,text,jsonb)') is null or
    to_regprocedure('public.admin_bank_reconciliation_candidates(uuid)') is null or
    to_regprocedure('public.admin_propose_bank_match(uuid,bigint,jsonb,text)') is null or
    to_regprocedure('public.admin_review_bank_match(uuid,boolean,text)') is null or
    to_regprocedure('public.admin_mark_bank_discrepancy(uuid,bigint,text)') is null or
    to_regprocedure('public.admin_bank_reconciliation_report(timestamptz,timestamptz,uuid,integer,integer)') is null or
    to_regprocedure('public.admin_bank_reconciliation_audit(uuid,bigint)') is null then
   raise exception 'bank reconciliation RPC contract is incomplete';
 end if;
 if has_table_privilege('authenticated','payments.bank_statement_imports','select') or
    has_table_privilege('authenticated','payments.bank_statement_lines','select') or
    has_table_privilege('authenticated','payments.bank_reconciliation_matches','select') or
    has_table_privilege('authenticated','payments.bank_reconciliation_allocations','select') or
    has_table_privilege('authenticated','payments.bank_reconciliation_audit','select') or
    has_table_privilege('anon','payments.bank_statement_lines','select') or
    has_function_privilege('anon','public.admin_import_bank_statement(text,text,text,jsonb)','execute') then
   raise exception 'bank reconciliation direct access is too broad';
 end if;
 if not has_function_privilege('authenticated','public.admin_import_bank_statement(text,text,text,jsonb)','execute') or
    not has_function_privilege('authenticated','public.admin_bank_reconciliation_candidates(uuid)','execute') or
    not has_function_privilege('authenticated','public.admin_propose_bank_match(uuid,bigint,jsonb,text)','execute') or
    not has_function_privilege('authenticated','public.admin_review_bank_match(uuid,boolean,text)','execute') or
    not has_function_privilege('authenticated','public.admin_mark_bank_discrepancy(uuid,bigint,text)','execute') or
    not has_function_privilege('authenticated','public.admin_bank_reconciliation_report(timestamptz,timestamptz,uuid,integer,integer)','execute') or
    not has_function_privilege('authenticated','public.admin_bank_reconciliation_audit(uuid,bigint)','execute') then
   raise exception 'an authenticated bank RPC is missing its explicit grant';
 end if;
 if not (select relrowsecurity from pg_class where oid='payments.bank_statement_lines'::regclass) or
    not (select relrowsecurity from pg_class where oid='payments.bank_reconciliation_audit'::regclass) then
   raise exception 'bank records do not have RLS enabled';
 end if;
end $contract$;

insert into auth.users(id,email) values
 ('b8300000-0000-4000-8000-000000000001','bank-maker@test.local'),
 ('b8300000-0000-4000-8000-000000000002','bank-reviewer@test.local'),
 ('b8300000-0000-4000-8000-000000000003','bank-branch@test.local');
insert into identity.staff_members(user_id,status,full_name,email) values
 ('b8300000-0000-4000-8000-000000000001','active','Bank Maker','bank-maker@test.local'),
 ('b8300000-0000-4000-8000-000000000002','active','Bank Reviewer','bank-reviewer@test.local'),
 ('b8300000-0000-4000-8000-000000000003','active','Bank Branch','bank-branch@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select sm.id,r.id,null from identity.staff_members sm cross join identity.roles r
 where sm.user_id in ('b8300000-0000-4000-8000-000000000001','b8300000-0000-4000-8000-000000000002') and r.code='owner';
insert into identity.roles(code,name_ar,name_en,is_system)
 values('bank_reconciliation_branch_test','اختبار','Bank reconciliation branch test',true)
 on conflict(code) do nothing;
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r cross join identity.permissions p
 where r.code='bank_reconciliation_branch_test' and p.code in
 ('payments.read','payments.bank_reconciliation.read','payments.bank_reconciliation.import',
  'payments.bank_reconciliation.match','payments.bank_reconciliation.approve') on conflict do nothing;
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select sm.id,r.id,'b8300000-0000-4000-8000-000000000099'::uuid from identity.staff_members sm
 cross join identity.roles r where sm.user_id='b8300000-0000-4000-8000-000000000003'
 and r.code='bank_reconciliation_branch_test';

insert into payments.moyasar_settlements(id,currency_code,source_currency,invoicing_currency,
 amount_minor,fee_minor,tax_minor,settlement_count,provider_created_at,next_page,total_pages,status)
values
 ('b8300000-0000-4000-8000-000000000101','SAR','SAR','SAR',4000,80,12,1,now(),1,1,'complete'),
 ('b8300000-0000-4000-8000-000000000102','SAR','SAR','SAR',6000,120,18,1,now(),1,1,'complete'),
 ('b8300000-0000-4000-8000-000000000103','SAR','SAR','SAR',5000,100,15,1,now(),1,1,'complete'),
 ('b8300000-0000-4000-8000-000000000104','USD','USD','USD',9000,100,15,1,now(),1,1,'complete');

set local "request.jwt.claim.role"='authenticated';
select set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000001',true);
do $workflow$
declare imported jsonb; repeated jsonb; line_a uuid; line_b uuid; line_c uuid; duplicate_line uuid;
        candidate jsonb; proposed jsonb; report jsonb; audit_rows jsonb; match_id uuid;
        payload jsonb; first_version bigint; fee_line uuid;
begin
 if not identity.manages_all_branches() or
    not identity.has_permission('payments.bank_reconciliation.read') or
    not identity.has_permission('payments.bank_reconciliation.import') or
    not identity.has_permission('payments.bank_reconciliation.match') or
    not identity.has_permission('payments.bank_reconciliation.approve') then
   raise exception 'owner did not inherit reconciliation permissions'; end if;
 payload:=jsonb_build_array(
  jsonb_build_object('row_number',2,'transaction_at',now(),'reference','DEP-AGG','description','Aggregated payout','currency_code','SAR','amount_minor',10000,'balance_minor',10000),
  jsonb_build_object('row_number',3,'transaction_at',now()+interval '1 minute','reference','DEP-PART-1','description','Partial payout','currency_code','SAR','amount_minor',2000,'balance_minor',12000),
  jsonb_build_object('row_number',4,'transaction_at',now()+interval '2 minute','reference','DEP-PART-2','description','Partial payout remainder','currency_code','SAR','amount_minor',3000,'balance_minor',15000),
  jsonb_build_object('row_number',5,'transaction_at',now(),'reference','DEP-AGG','description','Duplicate payout row','currency_code','SAR','amount_minor',10000,'balance_minor',10000),
  jsonb_build_object('row_number',6,'transaction_at',now()+interval '3 minute','reference','BANK-FEE','description','Independent bank fee','currency_code','SAR','amount_minor',-25,'balance_minor',14975));
 imported:=public.admin_import_bank_statement('local-synthetic','bank-fixture.csv',repeat('a',64),payload);
 repeated:=public.admin_import_bank_statement('local-synthetic','bank-fixture.csv',repeat('a',64),payload);
 if imported->>'duplicate_file'<>'false' or imported->>'rows'<>'5' or imported->>'duplicate_rows'<>'1' or
    repeated->>'duplicate_file'<>'true' then raise exception 'file or duplicate row detection failed: % / %',imported,repeated; end if;
 select id into line_a from payments.bank_statement_lines where reference='DEP-AGG' and duplicate_of is null;
 select id into line_b from payments.bank_statement_lines where reference='DEP-PART-1';
 select id into line_c from payments.bank_statement_lines where reference='DEP-PART-2';
 select id into fee_line from payments.bank_statement_lines where reference='BANK-FEE';
 select id into duplicate_line from payments.bank_statement_lines where duplicate_of is not null;
 if line_a is null or line_b is null or line_c is null or fee_line is null or duplicate_line is null then raise exception 'synthetic statement rows missing'; end if;
 candidate:=public.admin_bank_reconciliation_candidates(line_a);
 if jsonb_array_length(candidate)<3 or candidate->0->>'source_label'<>'provider_settlement_not_bank_confirmation' then
   raise exception 'provider candidates lack the independent verification warning'; end if;
 begin
  perform public.admin_propose_bank_match(line_a,1,jsonb_build_array(
   jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000104','allocated_minor',1000)),
   'Reject currency mismatch synthetic test');
  raise exception 'a different settlement currency was accepted';
 exception when sqlstate '22023' then null; end;
 begin
   perform public.admin_propose_bank_match(line_a,1,jsonb_build_array(
    jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000101','allocated_minor',4000),
    jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000102','allocated_minor',6001)),
    'Reject over allocation synthetic test');
   raise exception 'bank over-allocation was accepted';
 exception when sqlstate 'PT409' then null; end;
 proposed:=public.admin_propose_bank_match(line_a,1,jsonb_build_array(
  jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000101','allocated_minor',4000),
  jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000102','allocated_minor',6000)),
  'Match aggregated provider settlement to deposit');
 match_id:=(proposed->>'match_id')::uuid;
 begin
  perform public.admin_review_bank_match(match_id,true,'Self approval must be denied');
  raise exception 'maker approved own bank match';
 exception when sqlstate '42501' then null; end;
 perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000003',true);
 begin
  perform public.admin_import_bank_statement('branch-scope','scope.csv',repeat('c',64),payload);
  raise exception 'branch scoped reconciliation staff imported a global bank statement';
 exception when sqlstate '42501' then null; end;
 perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000001',true);
 begin
  perform public.admin_propose_bank_match(line_a,1,jsonb_build_array(
    jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000101','allocated_minor',1)),
    'Stale version test proposal');
  raise exception 'stale bank row version was accepted';
 exception when sqlstate 'PT409' then null; end;
 select version into first_version from payments.bank_statement_lines where id=line_a;
 select public.admin_bank_reconciliation_report(now()-interval '1 day',now()+interval '1 day',null,100,0) into report;
 if exists(select from jsonb_array_elements(report->'rows') r,
   jsonb_array_elements(r->'provider_allocations') a where r->>'id'=line_a::text
     and a->>'independent_bank_confirmation'<>'false') then
   raise exception 'provider records were presented as independently bank confirmed'; end if;
 if first_version<>2 then raise exception 'report read changed bank statement state'; end if;
 select id into match_id from payments.bank_reconciliation_matches where bank_line_id=line_a and status='pending_approval';
  perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000003',true);
 begin
  perform public.admin_bank_reconciliation_report(null,null,null,100,0);
  raise exception 'branch scoped reconciliation reader accessed global financial data';
 exception when sqlstate '42501' then null; end;
  perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000002',true);
 perform public.admin_review_bank_match(match_id,true,'Independent second person approval');
 select (id::text) into match_id from payments.bank_reconciliation_matches where bank_line_id=line_a and status='approved';
 if not exists(select from payments.bank_statement_lines where id=line_a and reconciliation_status='matched') then
  raise exception 'approved aggregated deposit did not reconcile'; end if;
  perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000001',true);
 select public.admin_propose_bank_match(line_b,1,jsonb_build_array(
  jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000103','allocated_minor',2000)),
  'Record first partial deposit allocation') into proposed;
  perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000002',true);
 perform public.admin_review_bank_match((proposed->>'match_id')::uuid,true,'Approve first partial deposit');
 if not exists(select from payments.bank_statement_lines where id=line_b and reconciliation_status='matched') then
  raise exception 'fully allocated first deposit was not matched'; end if;
  perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000001',true);
 select public.admin_propose_bank_match(line_c,1,jsonb_build_array(
  jsonb_build_object('settlement_id','b8300000-0000-4000-8000-000000000103','allocated_minor',3000)),
  'Allocate remaining portion of provider settlement') into proposed;
  perform set_config('request.jwt.claim.sub','b8300000-0000-4000-8000-000000000002',true);
 perform public.admin_review_bank_match((proposed->>'match_id')::uuid,true,'Approve remaining settlement portion');
 if not exists(select from payments.bank_reconciliation_allocations where settlement_id='b8300000-0000-4000-8000-000000000103' group by settlement_id having sum(allocated_minor)=5000) then
  raise exception 'split settlement allocation did not preserve cumulative total'; end if;
 perform public.admin_mark_bank_discrepancy(fee_line,1,'Unmatched bank expense needs finance review');
 if not exists(select from payments.bank_statement_lines where id=fee_line and reconciliation_status='discrepancy') then
  raise exception 'unmatched bank fee was not recorded as a discrepancy'; end if;
 if not exists(select from payments.bank_statement_lines where id=duplicate_line and reconciliation_status='duplicate') then
  raise exception 'duplicate row lost its explicit status'; end if;
 audit_rows:=public.admin_bank_reconciliation_audit(line_a,null);
 if jsonb_array_length(audit_rows)<3 then raise exception 'immutable audit history is incomplete'; end if;
 if not exists(select from jsonb_array_elements(report->'rows') r,
   jsonb_array_elements(r->'provider_allocations') a where r->>'id'=line_a::text
     and (a->>'provider_fee_minor')::bigint=80 and (a->>'provider_tax_minor')::bigint=12) then
   raise exception 'provider fee and VAT components are missing from financial report'; end if;
 begin
  perform public.admin_mark_bank_discrepancy(line_a,3,'A fully matched line should be immutable');
  raise exception 'fully matched deposit accepted discrepancy update';
 exception when sqlstate 'PT409' then null; end;
 report:=public.admin_bank_reconciliation_report(now()-interval '1 day',now()+interval '1 day',null,100,0);
 if jsonb_array_length(report->'rows')<>5 then raise exception 'date-filtered report omitted statement lines'; end if;
 if not exists(select from jsonb_array_elements(report->'summary_by_currency') s where s->>'currency_code'='SAR') then
  raise exception 'minor-unit currency summary is missing'; end if;
 begin
  perform public.admin_import_bank_statement('invalid','bad-name/path.csv',repeat('b',64),payload);
  raise exception 'unsafe imported file path was accepted';
 exception when sqlstate '22023' then null; end;
end $workflow$;

rollback;
