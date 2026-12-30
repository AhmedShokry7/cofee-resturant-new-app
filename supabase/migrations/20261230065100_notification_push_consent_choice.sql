-- Keep the phone permission and the customer's account preference in sync.
--
-- `updated_at` changes for email and notification-type edits too, so it cannot
-- tell whether the customer explicitly chose the master push switch. This
-- column records that choice independently. Existing enabled rows are choices;
-- disabled rows remain eligible for adoption when the OS has granted push.

alter table engagement.notification_preferences
  add column if not exists push_choice_set boolean not null default false;

update engagement.notification_preferences
   set push_choice_set = push_enabled;

create or replace function public.set_push_preferences(
  p_push_enabled boolean default null,
  p_email_enabled boolean default null,
  p_order_status boolean default null,
  p_promo boolean default null,
  p_loyalty boolean default null,
  p_system boolean default null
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
    (user_id, order_status, promo, loyalty, system, push_enabled,
     email_enabled, push_choice_set, updated_at)
  values
    (auth.uid(),
     coalesce(p_order_status, true),
     coalesce(p_promo, true),
     coalesce(p_loyalty, true),
     coalesce(p_system, true),
     coalesce(p_push_enabled, false),
     coalesce(p_email_enabled, false),
     p_push_enabled is not null,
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
        push_choice_set =
          engagement.notification_preferences.push_choice_set
          or p_push_enabled is not null,
        updated_at = now();

  return public.push_preferences();
end;
$fn$;

comment on function public.set_push_preferences(
  boolean, boolean, boolean, boolean, boolean, boolean
) is
  'Writes notification preferences and records a push choice only when the push switch is explicitly supplied.';

create or replace function public.push_preferences()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_row jsonb;
begin
  select to_jsonb(p) into v_row
    from engagement.notification_preferences p
   where p.user_id = auth.uid();

  if v_row is null then
    return jsonb_build_object(
      'user_id', auth.uid(),
      'order_status', true,
      'promo', true,
      'loyalty', true,
      'system', true,
      'push_enabled', false,
      'email_enabled', false,
      'push_choice_set', false,
      'updated_at', null
    );
  end if;
  return v_row;
end;
$fn$;

comment on function public.push_preferences() is
  'Returns notification switches and whether push was explicitly chosen.';

select pg_notify('pgrst', 'reload schema');
