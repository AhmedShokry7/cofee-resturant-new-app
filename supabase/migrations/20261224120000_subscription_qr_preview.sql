-- Cashier preview for subscription QR redemption.
--
-- Additive only: this creates one new read-only RPC and touches no existing
-- function, table, policy or grant used by the live QR consumption path
-- (`subscriptions.consume_qr`, hardened in 075). The cashier verifies the
-- customer's plan, balance and token state here BEFORE deducting; the actual
-- deduction still goes through `consume_subscription_qr`, which re-checks
-- everything (permission, branch management, single-use token, quota
-- including reservations) inside its own transaction. Previewing therefore
-- can never grant cups, mark a token used, or change a balance.
begin;

create or replace function subscriptions.preview_qr(p_token text, p_branch_id uuid)
returns table (
  subscription_id uuid,
  plan_name_ar text,
  plan_name_en text,
  customer_name text,
  available_cups integer,
  cups_used integer,
  cups_reserved integer,
  cups_entitled integer,
  ends_at timestamptz,
  token_expires_at timestamptz,
  product_scope text
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_token subscriptions.qr_tokens%rowtype;
  v_sub subscriptions.subscriptions%rowtype;
  v_plan subscriptions.plans%rowtype;
begin
  if v_uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if identity.has_permission('subscriptions.consume') is not true then
    raise exception 'subscription.consume permission required' using errcode = '42501';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch management required' using errcode = '42501';
  end if;
  if not exists (select 1 from core.branches b where b.id = p_branch_id and b.is_active) then
    raise exception 'branch not active' using errcode = '23514';
  end if;

  select * into v_token from subscriptions.qr_tokens
   where token = p_token and expires_at > now() and consumed_at is null;
  if not found then
    raise exception 'invalid, expired or already used token' using errcode = 'P0002';
  end if;

  select * into v_sub from subscriptions.subscriptions
   where id = v_token.subscription_id and status = 'active' and ends_at > now();
  if not found then
    raise exception 'subscription not active' using errcode = 'P0002';
  end if;

  select * into v_plan from subscriptions.plans where id = v_sub.plan_id;
  if not found then raise exception 'plan not found' using errcode = 'P0002'; end if;

  if not v_plan.all_branches and not exists (
        select 1 from subscriptions.plan_branches pb
         where pb.plan_id = v_plan.id and pb.branch_id = p_branch_id) then
    raise exception 'branch not allowed' using errcode = '42501';
  end if;

  return query select
    v_sub.id,
    v_plan.name_ar,
    v_plan.name_en,
    p.full_name,
    greatest(v_sub.cups_entitled + v_sub.cups_carried_over - v_sub.cups_used - v_sub.cups_reserved, 0),
    v_sub.cups_used,
    v_sub.cups_reserved,
    v_sub.cups_entitled + v_sub.cups_carried_over,
    v_sub.ends_at,
    v_token.expires_at,
    v_plan.product_scope
  from identity.profiles p
  where p.id = v_token.user_id;
end;
$fn$;

create or replace function public.preview_subscription_qr(p_token text, p_branch_id uuid)
returns table (
  subscription_id uuid,
  plan_name_ar text,
  plan_name_en text,
  customer_name text,
  available_cups integer,
  cups_used integer,
  cups_reserved integer,
  cups_entitled integer,
  ends_at timestamptz,
  token_expires_at timestamptz,
  product_scope text
)
language sql
stable
security invoker
set search_path = ''
as $fn$ select * from subscriptions.preview_qr(p_token, p_branch_id); $fn$;

revoke all on function subscriptions.preview_qr(text, uuid) from public, anon;
revoke all on function public.preview_subscription_qr(text, uuid) from public, anon;
grant execute on function public.preview_subscription_qr(text, uuid) to authenticated;

notify pgrst, 'reload schema';
commit;

-- Rollback (manual, only if the preview must be removed; nothing depends on
-- it beyond the cashier screen's optional verify step):
--   drop function if exists public.preview_subscription_qr(text, uuid);
--   drop function if exists subscriptions.preview_qr(text, uuid);
--   delete from supabase_migrations.schema_migrations
--    where version = '20261224120000';
