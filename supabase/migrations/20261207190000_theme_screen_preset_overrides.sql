create or replace function core.app_design_is_valid(p_document jsonb)
returns text
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_page        jsonb;
  v_check       jsonb;
  v_ids         jsonb := '[]'::jsonb;
  v_version     numeric;
  v_theme       jsonb;
  v_brand       jsonb;
begin
  if jsonb_typeof(p_document) <> 'object' then
    return 'document';
  end if;
  if jsonb_typeof(p_document -> 'schema_version') <> 'number' then
    return 'schema_version';
  end if;
  v_version := (p_document ->> 'schema_version')::numeric;
  if v_version not in (1, 2, 3) then
    return 'schema_version';
  end if;
  if jsonb_typeof(p_document -> 'pages') <> 'array'
     or jsonb_array_length(p_document -> 'pages') = 0 then
    return 'pages';
  end if;
  if jsonb_array_length(p_document -> 'pages') > 48 then
    return 'page_count';
  end if;
  if exists (
    select 1
      from jsonb_array_elements(p_document -> 'pages') p
     where coalesce(p ->> 'page', '') not in
       ('splash', 'welcome', 'onboarding', 'auth', 'sign_up', 'forget_password', 'reset_password', 'phone_auth', 'email_auth', 'home', 'categories', 'see_all_products', 'search', 'product_details', 'cart', 'favourites', 'settings', 'checkout', 'shipping_addresses', 'add_address', 'payment_method', 'add_card', 'payment_success', 'e_receipt', 'coupon', 'orders', 'edit_profile', 'saved_cards', 'addresses', 'address_form', 'loyalty', 'subscription_plans', 'subscription_details', 'cashier_subscription', 'notifications', 'notification_settings', 'help', 'privacy', 'assistant_memory', 'my_bundles', 'customer_bundle_editor', 'my_reservations', 'reservation_form', 'event_request_form', 'my_product_subscriptions', 'product_subscription_form')
  ) then
    return 'page_key';
  end if;
  if (
    select count(distinct p ->> 'page')
      from jsonb_array_elements(p_document -> 'pages') p
  ) <> jsonb_array_length(p_document -> 'pages') then
    return 'page_duplicate';
  end if;

  for v_page in select jsonb_array_elements(p_document -> 'pages') loop
    if jsonb_typeof(v_page) <> 'object' then
      return 'page_entry';
    end if;
    v_check := core.app_design_node_check(v_page -> 'root', 1);
    if not (v_check ->> 'ok')::boolean then
      return coalesce(v_check ->> 'reason', 'root');
    end if;
    v_ids := v_ids || (v_check -> 'ids');
  end loop;

  if jsonb_array_length(v_ids) > 400 then
    return 'node_count';
  end if;
  if (
    select count(distinct i) from jsonb_array_elements_text(v_ids) i
  ) <> jsonb_array_length(v_ids) then
    return 'node_duplicate';
  end if;

  ---------------------------------------------------------------------------
  -- The theme block, including the brand identity (244).
  ---------------------------------------------------------------------------
  v_theme := p_document -> 'theme';
  if v_theme is not null then
    if v_version < 2 then
      return 'theme_version';
    end if;
    if jsonb_typeof(v_theme) <> 'object' then
      return 'theme';
    end if;
    if exists (
      select 1
        from jsonb_object_keys(v_theme) k
       where k not in ('colors', 'text_scale', 'radius_scale', 'brand', 'preset', 'spacing_scale', 'motion_preset', 'component_variants', 'min_app_version', 'screen_overrides')
    ) then
      return 'theme_key';
    end if;

    if v_theme ? 'colors' then
      if jsonb_typeof(v_theme -> 'colors') <> 'object' then
        return 'theme_colors';
      end if;
      if exists (
        select 1
          from jsonb_object_keys(v_theme -> 'colors') r
         where r not in (
           'primary', 'secondary', 'background', 'surface',
           'text_primary', 'text_secondary', 'border',
           'success', 'error', 'disabled')
      ) then
        return 'theme_color_role';
      end if;
      if exists (
        select 1
          from jsonb_each(v_theme -> 'colors') c
         where jsonb_typeof(c.value) <> 'string'
            or c.value #>> '{}' !~ '^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$'
      ) then
        return 'theme_color_value';
      end if;
    end if;

    if v_theme ? 'text_scale' and (
      jsonb_typeof(v_theme -> 'text_scale') <> 'string'
      or v_theme ->> 'text_scale' not in
         ('default', 'compact', 'comfortable', 'large')
    ) then
      return 'theme_text_scale';
    end if;
    if v_theme ? 'radius_scale' and (
      jsonb_typeof(v_theme -> 'radius_scale') <> 'string'
      or v_theme ->> 'radius_scale' not in
         ('default', 'sharp', 'soft', 'round', 'pill')
    ) then
      return 'theme_radius_scale';
    end if;

    -------------------------------------------------------------------------
    -- The brand identity: name in both languages and a logo URL.
    -- A field that is present must read as a usable value; the empty brand
    -- (no keys) is allowed and means the shipped identity, the same rule the
    -- theme block uses for colours.
    -------------------------------------------------------------------------
    -- New renderer fields are permitted only in schema v3. v1/v2 documents
    -- retain their exact historical contract and continue to mean Classic.
    if v_version < 3 and (
      v_theme ? 'preset' or v_theme ? 'spacing_scale'
      or v_theme ? 'motion_preset' or v_theme ? 'component_variants'
      or v_theme ? 'min_app_version'
      or v_theme ? 'screen_overrides'
    ) then
      return 'theme_version';
    end if;

    if v_theme ? 'min_app_version' and (
      jsonb_typeof(v_theme -> 'min_app_version') is distinct from 'string'
      or v_theme ->> 'min_app_version' !~ '^(0|[1-9][0-9]{0,8})[.](0|[1-9][0-9]{0,8})[.](0|[1-9][0-9]{0,8})$'
    ) then
      return 'theme_min_app_version';
    end if;
    if v_theme ? 'preset' and (
      jsonb_typeof(v_theme -> 'preset') <> 'string'
      or v_theme ->> 'preset' not in ('classic', 'modern')
    ) then
      return 'theme_preset';
    end if;
    if v_theme ? 'spacing_scale' and (
      jsonb_typeof(v_theme -> 'spacing_scale') <> 'string'
      or v_theme ->> 'spacing_scale' not in ('compact', 'balanced', 'spacious')
    ) then
      return 'theme_spacing_scale';
    end if;
    if v_theme ? 'motion_preset' and (
      jsonb_typeof(v_theme -> 'motion_preset') <> 'string'
      or v_theme ->> 'motion_preset' not in ('reduced', 'standard', 'expressive')
    ) then
      return 'theme_motion_preset';
    end if;
    if v_theme ? 'component_variants' then
      if jsonb_typeof(v_theme -> 'component_variants') <> 'object' then
        return 'theme_component_variants';
      end if;
      if exists (
        select 1
          from jsonb_each(v_theme -> 'component_variants') c
         where jsonb_typeof(c.value) <> 'string'
            or not (
              (c.key = 'product_card' and c.value #>> '{}' in ('classic', 'editorial', 'compact'))
              or (c.key = 'home_header' and c.value #>> '{}' in ('classic', 'editorial'))
              or (c.key = 'bottom_navigation' and c.value #>> '{}' in ('classic', 'floating'))
            )
      ) then
        return 'theme_component_variant';
      end if;
    end if;
    if v_theme ? 'screen_overrides' then
      if jsonb_typeof(v_theme -> 'screen_overrides') <> 'object' then
        return 'theme_screen_overrides';
      end if;
      if exists (
        select 1 from jsonb_object_keys(v_theme -> 'screen_overrides') k
         where k not in (
           'splash', 'welcome', 'onboarding', 'auth', 'sign_up',
           'forget_password', 'reset_password', 'phone_auth', 'email_auth',
           'home', 'categories', 'see_all_products', 'search', 'product_details', 'cart',
           'favourites', 'settings', 'checkout', 'shipping_addresses',
           'add_address', 'payment_method', 'add_card', 'payment_success',
           'e_receipt', 'coupon', 'orders', 'edit_profile', 'saved_cards',
           'addresses', 'address_form', 'loyalty', 'subscription_plans',
           'subscription_details', 'cashier_subscription', 'notifications',
           'notification_settings', 'help', 'privacy', 'assistant_memory',
           'my_bundles', 'customer_bundle_editor', 'my_reservations',
           'reservation_form', 'event_request_form',
           'my_product_subscriptions', 'product_subscription_form'
         )
      ) then
        return 'theme_screen_key';
      end if;
      if exists (
        select 1 from jsonb_each(v_theme -> 'screen_overrides') o
         where jsonb_typeof(o.value) <> 'string'
            or o.value #>> '{}' not in ('classic', 'modern')
      ) then
        return 'theme_screen_preset';
      end if;
    end if;
    if v_theme ? 'brand' then
      v_brand := v_theme -> 'brand';
      if jsonb_typeof(v_brand) <> 'object' then
        return 'brand';
      end if;
      if exists (
        select 1
          from jsonb_object_keys(v_brand) k
         where k not in ('name_ar', 'name_en', 'logo_url')
      ) then
        return 'brand_key';
      end if;
      if exists (
        select 1 from jsonb_each(v_brand) b
         where jsonb_typeof(b.value) <> 'string'
      ) then
        return 'brand_value';
      end if;
      if (v_brand ? 'name_ar' and char_length(v_brand ->> 'name_ar') > 80)
         or (v_brand ? 'name_en' and char_length(v_brand ->> 'name_en') > 80)
      then
        return 'brand_name';
      end if;
      if v_brand ? 'logo_url' then
        if char_length(v_brand ->> 'logo_url') > 2048
           or v_brand ->> 'logo_url' !~ '^https?://'
        then
          return 'brand_logo_url';
        end if;
      end if;
    end if;
  end if;

  return null;
end;
$fn$;

comment on function core.app_design_is_valid(jsonb) is
  'Validates customer design schema v1/v2/v3, minimum app version, and allowlisted screen presets; renderer configuration cannot name executable code or unregistered components.';

-- A Modern screen override is a Modern publication too. Extend the existing
-- owner gate and stop approval revocation while any published screen uses it.
create or replace function core.app_design_uses_modern_preset(p_document jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $fn$
  select coalesce(p_document #>> '{theme,preset}' = 'modern', false)
      or exists (
        select 1
          from jsonb_each(
            coalesce(p_document #> '{theme,screen_overrides}', '{}'::jsonb)
          ) o
         where o.value #>> '{}' = 'modern'
      );
$fn$;
revoke all on function core.app_design_uses_modern_preset(jsonb)
  from public, anon, authenticated;

create or replace function core.enforce_modern_theme_owner_approval()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $fn$
declare
  v_approval jsonb;
begin
  if not core.app_design_uses_modern_preset(new.document) then
    return new;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('core.app_design_modern_approval', 0)
  );
  select s.value
    into v_approval
    from core.app_settings s
   where s.key = 'app_design_modern_approval'
   for share;

  if not found
     or (v_approval -> 'approved') is distinct from 'true'::jsonb
     or nullif(btrim(v_approval ->> 'approved_by'), '') is null
     or nullif(btrim(v_approval ->> 'approval_note'), '') is null then
    raise exception 'modern_theme_owner_approval_required'
      using errcode = '42501';
  end if;
  return new;
end;
$fn$;
revoke all on function core.enforce_modern_theme_owner_approval()
  from public, anon, authenticated;

create or replace function core.prevent_modern_theme_approval_revocation()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $fn$
declare
  v_published jsonb;
begin
  if new.key <> 'app_design_modern_approval'
     or (new.value -> 'approved') is distinct from 'false'::jsonb then
    return new;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('core.app_design_modern_approval', 0)
  );
  select s.value
    into v_published
    from core.app_settings s
   where s.key = 'app_design_published'
   for share;
  if core.app_design_uses_modern_preset(v_published) then
    raise exception 'modern_theme_must_be_rolled_back_before_revoking_approval'
      using errcode = '55000';
  end if;
  return new;
end;
$fn$;
revoke all on function core.prevent_modern_theme_approval_revocation()
  from public, anon, authenticated;

drop trigger if exists trg_app_design_screen_override_approval
  on core.app_settings;
create trigger trg_app_design_screen_override_approval
  before insert or update of value on core.app_settings
  for each row
  execute function core.prevent_modern_theme_approval_revocation();
notify pgrst, 'reload config';
notify pgrst, 'reload schema';
