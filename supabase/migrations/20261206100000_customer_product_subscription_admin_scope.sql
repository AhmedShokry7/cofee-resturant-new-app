-- Restrict customer product-subscription administration to staff who hold
-- subscriptions.manage on the same role row that grants their branch scope.
--
-- The original RPCs checked only identity.is_staff(), which made both a
-- customer directory and a cross-branch status mutation available to every
-- active staff member. This forward migration preserves the RPC contracts and
-- does not touch existing data.

create or replace function public.admin_list_customer_product_subscriptions(
  p_status text default null,
  p_limit integer default 100,
  p_offset integer default 0
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limit integer := greatest(1, least(coalesce(p_limit, 100), 200));
  v_offset integer := greatest(0, coalesce(p_offset, 0));
  v_status text := nullif(btrim(coalesce(p_status, '')), '');
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  if not identity.has_permission('subscriptions.manage') then
    raise exception 'permission denied' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(row_to_json(x)::jsonb order by x.created_at desc)
    from (
      select
        s.*,
        coalesce(pr.full_name, pr.phone, s.user_id::text) as owner_label,
        (select count(*)::int
           from subscriptions.customer_product_subscription_items i
          where i.subscription_id = s.id) as item_count
      from subscriptions.customer_product_subscriptions s
      left join identity.profiles pr on pr.id = s.user_id
      where (v_status is null or s.status = v_status)
        and exists (
          select 1
          from identity.staff_members sm
          join identity.staff_roles sr on sr.staff_id = sm.id
          join identity.roles r on r.id = sr.role_id
          where sm.user_id = auth.uid()
            and sm.status = 'active'
            and (
              r.code = 'owner'
              or (
                (sr.branch_id is null or sr.branch_id = s.branch_id)
                and exists (
                  select 1
                  from identity.role_permissions rp
                  join identity.permissions p on p.id = rp.permission_id
                  where rp.role_id = r.id
                    and p.code = 'subscriptions.manage'
                )
              )
            )
        )
      order by s.created_at desc
      limit v_limit offset v_offset
    ) x
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_list_customer_product_subscriptions(text, integer, integer)
  from public, anon;
grant execute on function public.admin_list_customer_product_subscriptions(text, integer, integer)
  to authenticated;

create or replace function public.admin_set_customer_product_subscription_status(
  p_id uuid,
  p_status text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text := lower(btrim(coalesce(p_status, '')));
  v_branch_id uuid;
begin
  if auth.uid() is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  if v_status not in ('active', 'paused', 'cancelled', 'expired') then
    raise exception 'invalid status';
  end if;

  if not identity.has_permission('subscriptions.manage') then
    raise exception 'permission denied' using errcode = '42501';
  end if;

  select s.branch_id
    into v_branch_id
    from subscriptions.customer_product_subscriptions s
   where s.id = p_id
   for update;

  if not found then
    return false;
  end if;

  if not exists (
    select 1
    from identity.staff_members sm
    join identity.staff_roles sr on sr.staff_id = sm.id
    join identity.roles r on r.id = sr.role_id
    where sm.user_id = auth.uid()
      and sm.status = 'active'
      and (
        r.code = 'owner'
        or (
          (sr.branch_id is null or sr.branch_id = v_branch_id)
          and exists (
            select 1
            from identity.role_permissions rp
            join identity.permissions p on p.id = rp.permission_id
            where rp.role_id = r.id
              and p.code = 'subscriptions.manage'
          )
        )
      )
  ) then
    raise exception 'permission denied' using errcode = '42501';
  end if;

  update subscriptions.customer_product_subscriptions
     set status = v_status,
         paused_at = case when v_status = 'paused' then now() else paused_at end,
         cancelled_at = case when v_status = 'cancelled' then now() else cancelled_at end,
         updated_at = now()
   where id = p_id
     and branch_id = v_branch_id;

  return found;
end;
$$;

revoke all on function public.admin_set_customer_product_subscription_status(uuid, text)
  from public, anon;
grant execute on function public.admin_set_customer_product_subscription_status(uuid, text)
  to authenticated;
