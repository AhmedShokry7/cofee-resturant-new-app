-- Branch managers must remain tied to an assigned branch. Historically a
-- NULL staff_roles.branch_id was interpreted as global by subscription
-- helpers, even though the branch_manager role is explicitly scoped.

create or replace function identity.can_manage_customer_product_subscription_branch(
  p_branch_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from identity.staff_members sm
    join identity.staff_roles sr on sr.staff_id = sm.id
    join identity.roles r on r.id = sr.role_id
    where sm.user_id = auth.uid()
      and sm.status = 'active'
      and (
        r.code = 'owner'
        or (
          (sr.branch_id = p_branch_id
            or (sr.branch_id is null and r.code <> 'branch_manager'))
          and exists (
            select 1
            from identity.role_permissions rp
            join identity.permissions p on p.id = rp.permission_id
            where rp.role_id = r.id
              and p.code = 'subscriptions.manage'
          )
        )
      )
  );
$fn$;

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
        and identity.can_manage_customer_product_subscription_branch(s.branch_id)
      order by s.created_at desc
      limit v_limit offset v_offset
    ) x
  ), '[]'::jsonb);
end;
$$;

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

  if not identity.can_manage_customer_product_subscription_branch(v_branch_id) then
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

create or replace function identity.require_branch_for_branch_manager()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role_code text;
begin
  select r.code into v_role_code
    from identity.roles r
   where r.id = new.role_id;

  if v_role_code = 'branch_manager' and new.branch_id is null then
    raise exception 'branch managers require an assigned branch'
      using errcode = '23514';
  end if;

  return new;
end;
$fn$;

revoke all on function identity.require_branch_for_branch_manager()
  from public, anon, authenticated;

drop trigger if exists tr_branch_manager_requires_branch
  on identity.staff_roles;
create trigger tr_branch_manager_requires_branch
  before insert or update of role_id, branch_id on identity.staff_roles
  for each row execute function identity.require_branch_for_branch_manager();

revoke all on function identity.can_manage_customer_product_subscription_branch(uuid)
  from public, anon;
grant execute on function identity.can_manage_customer_product_subscription_branch(uuid)
  to authenticated;
revoke all on function public.admin_list_customer_product_subscriptions(text, integer, integer)
  from public, anon;
grant execute on function public.admin_list_customer_product_subscriptions(text, integer, integer)
  to authenticated;
revoke all on function public.admin_set_customer_product_subscription_status(uuid, text)
  from public, anon;
grant execute on function public.admin_set_customer_product_subscription_status(uuid, text)
  to authenticated;
