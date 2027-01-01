-- PostgREST cannot choose between the six-argument preference RPC and the
-- seven-argument variant while the seventh argument has a default. Keep both
-- contracts, but make the seven-argument form require its complete argument
-- list so the customer's existing partial updates resolve to the six-arg RPC.

drop function if exists public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
);

create function public.set_push_preferences(
  p_push_enabled boolean,
  p_email_enabled boolean,
  p_order_status boolean,
  p_promo boolean,
  p_loyalty boolean,
  p_system boolean,
  p_push_choice_set boolean
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if auth.uid() is null then
    raise exception 'Not signed in.' using errcode = '28000';
  end if;

  insert into engagement.notification_preferences
    (user_id, order_status, promo, loyalty, system, push_enabled, email_enabled,
     push_choice_set, updated_at)
  values
    (auth.uid(),
     coalesce(p_order_status, true),
     coalesce(p_promo, true),
     coalesce(p_loyalty, true),
     coalesce(p_system, true),
     coalesce(p_push_enabled, false),
     coalesce(p_email_enabled, false),
     coalesce(p_push_choice_set, p_push_enabled is not null),
     now())
  on conflict (user_id) do update
    set order_status = coalesce(
          p_order_status,
          engagement.notification_preferences.order_status
        ),
        promo = coalesce(
          p_promo,
          engagement.notification_preferences.promo
        ),
        loyalty = coalesce(
          p_loyalty,
          engagement.notification_preferences.loyalty
        ),
        system = coalesce(
          p_system,
          engagement.notification_preferences.system
        ),
        push_enabled = coalesce(
          p_push_enabled,
          engagement.notification_preferences.push_enabled
        ),
        email_enabled = coalesce(
          p_email_enabled,
          engagement.notification_preferences.email_enabled
        ),
        push_choice_set = coalesce(
          p_push_choice_set,
          case when p_push_enabled is null
            then engagement.notification_preferences.push_choice_set
            else true
          end
        ),
        updated_at = now();

  return public.push_preferences();
end;
$fn$;

revoke all on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
) from public, anon;
grant execute on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
) to authenticated, service_role;
comment on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
) is
  'Writes customer notification switches. p_push_choice_set is false for automatic OS-permission sync and null for ordinary explicit preference writes.';

select pg_notify('pgrst', 'reload schema');
