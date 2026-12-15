-- Only enable a worker after verifying the matching project and Edge deployment.
create table payments.moyasar_worker_dispatch (
  worker text primary key check(worker in ('reconcile','settlement-reconcile')),
  project_ref text not null check(project_ref ~ '^[a-z]{20}$'),
  enabled boolean not null default false,
  token_hash bytea, issued_at timestamptz, consumed_at timestamptz, request_id bigint
);
alter table payments.moyasar_worker_dispatch enable row level security;
revoke all on payments.moyasar_worker_dispatch from public,anon,authenticated,service_role;

create function payments.dispatch_moyasar_worker(p_worker text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare target text; ticket text; req bigint;
begin
  select project_ref into target from payments.moyasar_worker_dispatch
    where worker=p_worker and enabled and
      (issued_at is null or issued_at<clock_timestamp()-interval '4 minutes')
    for update skip locked;
  if not found then return false; end if;
  ticket:=encode(extensions.gen_random_bytes(32),'hex');
  select net.http_post(
    url:='https://'||target||'.supabase.co/functions/v1/moyasar-'||p_worker,
    body:='{}'::jsonb,
    headers:=jsonb_build_object('Content-Type','application/json','x-moyasar-ticket',ticket),
    timeout_milliseconds:=45000) into req;
  if req is null then raise exception 'dispatch unavailable'; end if;
  update payments.moyasar_worker_dispatch set token_hash=extensions.digest(ticket,'sha256'),
    issued_at=clock_timestamp(),consumed_at=null,request_id=req where worker=p_worker;
  return true;
end $fn$;
revoke all on function payments.dispatch_moyasar_worker(text) from public,anon,authenticated,service_role;

create function public.consume_moyasar_ticket(p_worker text,p_ticket text)
returns boolean language plpgsql security definer set search_path='' as $fn$
begin
  if auth.role() is distinct from 'service_role' or p_ticket is null or p_ticket !~ '^[0-9a-f]{64}$'
    then return false; end if;
  update payments.moyasar_worker_dispatch set token_hash=null,consumed_at=clock_timestamp()
    where worker=p_worker and enabled and consumed_at is null
      and issued_at>clock_timestamp()-interval '45 seconds'
      and token_hash=extensions.digest(p_ticket,'sha256');
  return found;
end $fn$;
revoke all on function public.consume_moyasar_ticket(text,text) from public,anon,authenticated;
grant execute on function public.consume_moyasar_ticket(text,text) to service_role;

create or replace function public.dispatch_moyasar_reconciliation()
returns boolean language sql security definer set search_path='' as $fn$
 select payments.dispatch_moyasar_worker('reconcile')
$fn$;
create or replace function public.dispatch_moyasar_settlement_reconciliation()
returns boolean language sql security definer set search_path='' as $fn$
 select payments.dispatch_moyasar_worker('settlement-reconcile')
$fn$;
revoke all on function public.dispatch_moyasar_reconciliation(),
 public.dispatch_moyasar_settlement_reconciliation() from public,anon,authenticated,service_role;
notify pgrst,'reload schema';
