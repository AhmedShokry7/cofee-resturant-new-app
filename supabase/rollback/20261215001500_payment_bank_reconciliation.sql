-- Local/hosted rollback for the isolated bank reconciliation feature.
-- Refuses to discard imported bank statements, allocations, or audit history.
begin;
set local lock_timeout='2s';
set local statement_timeout='15s';
do $guard$
begin
 if exists(select from payments.bank_statement_imports) or
    exists(select from payments.bank_statement_lines) or
    exists(select from payments.bank_reconciliation_matches) or
    exists(select from payments.bank_reconciliation_allocations) or
    exists(select from payments.bank_reconciliation_audit) then
   raise exception 'bank reconciliation contains financial evidence; preserve data before rollback';
 end if;
end $guard$;
drop function if exists public.admin_bank_reconciliation_audit(uuid,bigint);
drop function if exists public.admin_bank_reconciliation_report(timestamptz,timestamptz,uuid,integer,integer);
drop function if exists public.admin_mark_bank_discrepancy(uuid,bigint,text);
drop function if exists public.admin_review_bank_match(uuid,boolean,text);
drop function if exists public.admin_propose_bank_match(uuid,bigint,jsonb,text);
drop function if exists public.admin_bank_reconciliation_candidates(uuid);
drop function if exists public.admin_import_bank_statement(text,text,text,jsonb);
drop table if exists payments.bank_reconciliation_audit;
drop table if exists payments.bank_reconciliation_allocations;
drop table if exists payments.bank_reconciliation_matches;
drop table if exists payments.bank_statement_lines;
drop table if exists payments.bank_statement_imports;
-- Keep permission catalogue rows: there is no safe way to distinguish rows
-- introduced here from a concurrent role assignment or prior identical code.
notify pgrst,'reload schema';
commit;
