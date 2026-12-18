-- A new loyalty account was initialized with the incoming points and then
-- immediately incremented by the same points. Initialize to zero so the first
-- ledger entry and account balance agree, while retaining the row lock that
-- serializes concurrent awards.
create or replace function loyalty.apply_points(
  p_user_id uuid,
  p_points integer,
  p_reason text,
  p_reference_type text default null,
  p_reference_id uuid default null,
  p_note text default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_balance integer;
begin
  insert into loyalty.loyalty_accounts (user_id, points_balance, lifetime_points)
  values (p_user_id, 0, 0)
  on conflict (user_id) do nothing;

  select points_balance into v_balance
    from loyalty.loyalty_accounts
   where user_id = p_user_id
     for update;

  v_balance := v_balance + p_points;
  if v_balance < 0 then
    raise exception 'insufficient loyalty points: have %, need %', v_balance, -p_points
      using errcode = '23514';
  end if;

  update loyalty.loyalty_accounts
     set points_balance = v_balance,
         lifetime_points = lifetime_points + greatest(p_points, 0)
   where user_id = p_user_id;

  insert into loyalty.loyalty_transactions
    (user_id, points, balance_after, reason, reference_type, reference_id, note)
  values (p_user_id, p_points, v_balance, p_reason, p_reference_type, p_reference_id, p_note);

  return v_balance;
end;
$fn$;

comment on function loyalty.apply_points is
  'The only writer of a loyalty balance. Locks the account row, appends a ledger row, never goes negative.';
