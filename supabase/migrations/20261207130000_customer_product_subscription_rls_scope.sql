-- Restrict direct customer-product-subscription table access to the owner or
-- an active staff role that has subscriptions.manage at the matching branch.
-- The previous policies allowed every active staff member to bypass the
-- branch-scoped admin RPCs through direct PostgREST table access.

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
          (sr.branch_id is null or sr.branch_id = p_branch_id)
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

revoke all on function identity.can_manage_customer_product_subscription_branch(uuid)
  from public, anon;
grant execute on function identity.can_manage_customer_product_subscription_branch(uuid)
  to authenticated;

drop policy if exists cps_select_own
  on subscriptions.customer_product_subscriptions;
create policy cps_select_own
  on subscriptions.customer_product_subscriptions
  for select to authenticated
  using (
    auth.uid() = user_id
    or identity.can_manage_customer_product_subscription_branch(branch_id)
  );

drop policy if exists cps_update_own
  on subscriptions.customer_product_subscriptions;
create policy cps_update_own
  on subscriptions.customer_product_subscriptions
  for update to authenticated
  using (
    auth.uid() = user_id
    or identity.can_manage_customer_product_subscription_branch(branch_id)
  )
  with check (
    auth.uid() = user_id
    or identity.can_manage_customer_product_subscription_branch(branch_id)
  );

drop policy if exists cpsi_select_own
  on subscriptions.customer_product_subscription_items;
create policy cpsi_select_own
  on subscriptions.customer_product_subscription_items
  for select to authenticated
  using (
    exists (
      select 1
      from subscriptions.customer_product_subscriptions s
      where s.id = subscription_id
        and (
          s.user_id = auth.uid()
          or identity.can_manage_customer_product_subscription_branch(s.branch_id)
        )
    )
  );

drop policy if exists cpsi_update_own
  on subscriptions.customer_product_subscription_items;
create policy cpsi_update_own
  on subscriptions.customer_product_subscription_items
  for update to authenticated
  using (
    exists (
      select 1
      from subscriptions.customer_product_subscriptions s
      where s.id = subscription_id
        and (
          s.user_id = auth.uid()
          or identity.can_manage_customer_product_subscription_branch(s.branch_id)
        )
    )
  )
  with check (
    exists (
      select 1
      from subscriptions.customer_product_subscriptions s
      where s.id = subscription_id
        and (
          s.user_id = auth.uid()
          or identity.can_manage_customer_product_subscription_branch(s.branch_id)
        )
    )
  );

drop policy if exists cpsi_delete_own
  on subscriptions.customer_product_subscription_items;
create policy cpsi_delete_own
  on subscriptions.customer_product_subscription_items
  for delete to authenticated
  using (
    exists (
      select 1
      from subscriptions.customer_product_subscriptions s
      where s.id = subscription_id
        and (
          s.user_id = auth.uid()
          or identity.can_manage_customer_product_subscription_branch(s.branch_id)
        )
    )
  );

drop policy if exists cpsr_select_own
  on subscriptions.customer_product_subscription_runs;
create policy cpsr_select_own
  on subscriptions.customer_product_subscription_runs
  for select to authenticated
  using (
    auth.uid() = user_id
    or exists (
      select 1
      from subscriptions.customer_product_subscriptions s
      where s.id = subscription_id
        and identity.can_manage_customer_product_subscription_branch(s.branch_id)
    )
  );

-- Supported creation, lifecycle changes, and administration use validated
-- SECURITY DEFINER RPCs. Direct table writes bypass those business rules.
revoke all
  on table subscriptions.customer_product_subscriptions
  from public, anon, authenticated;
revoke all
  on table subscriptions.customer_product_subscription_items
  from public, anon, authenticated;

grant select on table subscriptions.customer_product_subscriptions
  to authenticated;
grant select on table subscriptions.customer_product_subscription_items
  to authenticated;
