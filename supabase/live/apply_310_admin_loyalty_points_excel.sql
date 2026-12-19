-- Enable audited Excel adjustments to existing loyalty member points.
-- Apply this migration once in the Supabase SQL Editor.
begin;

create or replace function public.admin_adjust_loyalty_points(
  p_user_id uuid,
  p_points integer,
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
  v_note text;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('loyalty.write') then
    raise exception 'missing permission: loyalty.write' using errcode = '42501';
  end if;
  if p_user_id is null
     or p_points is null
     or p_points = 0
     or p_points < -1000000
     or p_points > 1000000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_adjustment');
  end if;

  select a.points_balance
    into v_balance_before
    from loyalty.loyalty_accounts a
   where a.user_id = p_user_id
   for update;

  if not found then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end if;

  v_note := coalesce(nullif(btrim(p_note), ''), 'Excel points adjustment');
  v_note := left(v_note, 500);

  begin
    v_balance_after := loyalty.apply_points(
      p_user_id,
      p_points,
      'adjustment',
      null,
      null,
      v_note
    );
  exception
    when check_violation then
      return jsonb_build_object('ok', false, 'reason', 'insufficient_points');
  end;

  perform identity.audit(
    'loyalty.points.adjust',
    'loyalty_account',
    p_user_id,
    jsonb_build_object('points_balance', v_balance_before),
    jsonb_build_object(
      'points_delta', p_points,
      'points_balance', v_balance_after,
      'note', v_note
    )
  );

  return jsonb_build_object('ok', true, 'balance_after', v_balance_after);
end;
$fn$;

comment on function public.admin_adjust_loyalty_points(uuid, integer, text) is
  'Apply a signed admin points adjustment through the loyalty ledger.';

revoke all on function public.admin_adjust_loyalty_points(uuid, integer, text)
  from public, anon;
grant execute on function public.admin_adjust_loyalty_points(uuid, integer, text)
  to authenticated;

commit;
