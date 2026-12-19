-- Enable safe Excel imports of loyalty point balances.
-- Apply this migration once in the Supabase SQL Editor.
begin;

create or replace function public.admin_set_loyalty_points_balance(
  p_user_id uuid,
  p_points_balance integer,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_balance_before integer;
  v_balance_after integer;
  v_points_delta integer;
  v_note text;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('loyalty.write') then
    raise exception 'missing permission: loyalty.write' using errcode = '42501';
  end if;
  if p_user_id is null
     or p_points_balance is null
     or p_points_balance < 0
     or p_points_balance > 1000000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_balance');
  end if;

  select a.points_balance
    into v_balance_before
    from loyalty.loyalty_accounts a
   where a.user_id = p_user_id
   for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end if;

  if v_balance_before = p_points_balance then
    return jsonb_build_object(
      'ok', true,
      'changed', false,
      'balance_after', v_balance_before
    );
  end if;

  v_points_delta := p_points_balance - v_balance_before;
  v_note := coalesce(nullif(btrim(p_note), ''), 'Excel points balance import');
  v_note := left(v_note, 500);

  begin
    v_balance_after := loyalty.apply_points(
      p_user_id,
      v_points_delta,
      'adjustment',
      null,
      null,
      v_note
    );
  exception
    when check_violation then
      return jsonb_build_object('ok', false, 'reason', 'invalid_balance');
  end;

  perform identity.audit(
    'loyalty.points.balance_import',
    'loyalty_account',
    p_user_id,
    jsonb_build_object('points_balance', v_balance_before),
    jsonb_build_object(
      'points_balance', v_balance_after,
      'points_delta', v_points_delta,
      'note', v_note
    )
  );

  return jsonb_build_object(
    'ok', true,
    'changed', true,
    'balance_after', v_balance_after
  );
end;
$fn$;

comment on function public.admin_set_loyalty_points_balance(uuid, integer, text) is
  'Set an admin-selected loyalty balance through the append-only points ledger.';

revoke all on function public.admin_set_loyalty_points_balance(uuid, integer, text)
  from public, anon;
grant execute on function public.admin_set_loyalty_points_balance(uuid, integer, text)
  to authenticated;

commit;
