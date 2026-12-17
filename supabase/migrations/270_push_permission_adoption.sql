-- Track an explicit choice of the push channel independently from edits to
-- email preferences and notification categories.
alter table engagement.notification_preferences
  add column if not exists push_choice_set boolean not null default false;

-- Existing enabled rows already represent an active push preference. Older
-- rows with push disabled may have been created by changing an unrelated
-- preference, so leave them eligible for adoption after OS permission grant.
update engagement.notification_preferences
   set push_choice_set = true
 where push_enabled = true
   and push_choice_set = false;

-- Remove the old six-argument identity so calls with six named parameters do
-- not become ambiguous with the new signature's defaulted seventh argument.
drop function if exists public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean
);

create or replace function public.set_push_preferences(
  p_push_enabled boolean default null,
  p_email_enabled boolean default null,
  p_order_status boolean default null,
  p_promo boolean default null,
  p_loyalty boolean default null,
  p_system boolean default null,
  p_push_choice_set boolean default null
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
    set order_status = coalesce(p_order_status, engagement.notification_preferences.order_status),
        promo = coalesce(p_promo, engagement.notification_preferences.promo),
        loyalty = coalesce(p_loyalty, engagement.notification_preferences.loyalty),
        system = coalesce(p_system, engagement.notification_preferences.system),
        push_enabled = coalesce(p_push_enabled, engagement.notification_preferences.push_enabled),
        email_enabled = coalesce(p_email_enabled, engagement.notification_preferences.email_enabled),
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

comment on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
) is
  'Writes customer notification switches. p_push_choice_set is false for automatic OS-permission sync and null for ordinary explicit preference writes.';

revoke all on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
) from public, anon;
grant execute on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean, boolean
) to authenticated, service_role;
