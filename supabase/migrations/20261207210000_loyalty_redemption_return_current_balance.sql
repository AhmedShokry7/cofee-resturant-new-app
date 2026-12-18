-- Return the committed-order balance after the serialized loyalty spend.
-- The underlying redemption implementation reads the balance before calling
-- loyalty.apply_points(), which locks the account. Concurrent rewards on
-- different reward rows can therefore return the same stale pre-lock balance
-- even though the ledger and account mutations serialize correctly.
create or replace function public.redeem_loyalty_reward(
  p_reward_id uuid,
  p_branch_id uuid
)
returns integer
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_balance integer;
begin
  if v_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  perform loyalty.redeem_loyalty_reward(p_reward_id, p_branch_id);

  -- apply_points() holds this account row lock until the outer RPC transaction
  -- commits, so this read is the balance produced by this serialized spend.
  select coalesce(a.points_balance, 0)
    into v_balance
    from loyalty.loyalty_accounts a
   where a.user_id = v_user_id;

  return coalesce(v_balance, 0);
end;
$function$;

comment on function public.redeem_loyalty_reward(uuid, uuid) is
  'Redeems atomically and returns the account balance after the serialized points spend.';

revoke all on function public.redeem_loyalty_reward(uuid, uuid) from public, anon;
grant execute on function public.redeem_loyalty_reward(uuid, uuid) to authenticated;

notify pgrst, 'reload schema';
