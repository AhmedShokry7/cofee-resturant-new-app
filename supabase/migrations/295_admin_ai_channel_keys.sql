-- Separate the assistant credentials used by the customer app and admin chat.
-- The pre-existing key served both channels, so copy it to both vault entries.
-- The legacy runtime field remains temporarily for an older deployed function.
alter table ai.assistant_admin_config
  add column if not exists use_customer_key boolean not null default false,
  add column if not exists use_admin_key boolean not null default false;

do $migration$
declare
  v_legacy_key text;
begin
  select decrypted_secret into v_legacy_key
    from vault.decrypted_secrets
   where name = 'assistant_provider_key'
   order by created_at desc
   limit 1;

  if nullif(btrim(coalesce(v_legacy_key, '')), '') is not null then
    if not exists (select 1 from vault.secrets where name = 'assistant_customer_provider_key') then
      perform vault.create_secret(
        v_legacy_key, 'assistant_customer_provider_key',
        'Provider key managed for the customer assistant'
      );
    end if;
    if not exists (select 1 from vault.secrets where name = 'assistant_admin_provider_key') then
      perform vault.create_secret(
        v_legacy_key, 'assistant_admin_provider_key',
        'Provider key managed for the admin assistant'
      );
    end if;
    update ai.assistant_admin_config
       set use_customer_key = true, use_admin_key = true
     where singleton = true;
  end if;
end;
$migration$;

create or replace function public.admin_ai_assistant_config()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_config ai.assistant_admin_config%rowtype;
begin
  if not identity.has_permission('settings.write') then
    raise exception 'permission denied' using errcode = '42501';
  end if;
  select * into v_config from ai.assistant_admin_config where singleton = true;
  return jsonb_build_object(
    'enabled', coalesce(v_config.enabled, true),
    'provider', coalesce(v_config.provider, 'gemini'),
    'model', coalesce(v_config.model, 'gemini-3.8-flash'),
    'base_url', coalesce(v_config.base_url, ''),
    'system_prompt', coalesce(v_config.system_prompt, ''),
    'tone', coalesce(v_config.tone, 'friendly'),
    'max_reply_chars', coalesce(v_config.max_reply_chars, 700),
    'fallback_reply', coalesce(v_config.fallback_reply, ''),
    'use_customer_key', coalesce(v_config.use_customer_key, false),
    'use_admin_key', coalesce(v_config.use_admin_key, false),
    'has_api_key', exists (
      select 1 from vault.decrypted_secrets
      where name = 'assistant_provider_key' and decrypted_secret <> ''
    ),
    'has_customer_api_key', exists (
      select 1 from vault.decrypted_secrets
      where name = 'assistant_customer_provider_key' and decrypted_secret <> ''
    ),
    'has_admin_api_key', exists (
      select 1 from vault.decrypted_secrets
      where name = 'assistant_admin_provider_key' and decrypted_secret <> ''
    ),
    'updated_at', v_config.updated_at
  );
end;
$fn$;

drop function if exists public.admin_ai_assistant_save_config(
  text, text, text, text, text, integer, text, boolean, text
);

create function public.admin_ai_assistant_save_config(
  p_provider text,
  p_model text,
  p_base_url text,
  p_system_prompt text,
  p_tone text,
  p_max_reply_chars integer,
  p_fallback_reply text,
  p_enabled boolean,
  p_customer_api_key text default null,
  p_admin_api_key text default null,
  p_use_customer_key boolean default false,
  p_use_admin_key boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_customer_secret_id uuid;
  v_admin_secret_id uuid;
  v_provider text := lower(btrim(coalesce(p_provider, '')));
  v_model text := btrim(coalesce(p_model, ''));
  v_base_url text := btrim(coalesce(p_base_url, ''));
  v_tone text := lower(btrim(coalesce(p_tone, 'friendly')));
begin
  if not identity.has_permission('settings.write') then
    raise exception 'permission denied' using errcode = '42501';
  end if;
  if v_provider not in ('gemini', 'groq', 'openrouter', 'openai', 'custom') then
    raise exception 'invalid assistant provider' using errcode = '22023';
  end if;
  if v_tone not in ('friendly', 'professional', 'casual') then
    raise exception 'invalid assistant tone' using errcode = '22023';
  end if;
  if v_model = '' or char_length(v_model) > 160 then
    raise exception 'assistant model is required' using errcode = '22023';
  end if;
  if v_provider in ('custom', 'openai') and
     (v_base_url = '' or v_base_url !~ '^https://') then
    raise exception 'provider base URL must use HTTPS' using errcode = '22023';
  end if;
  if char_length(coalesce(p_system_prompt, '')) > 8000 or
     char_length(coalesce(p_fallback_reply, '')) > 1000 then
    raise exception 'assistant text is too long' using errcode = '22023';
  end if;

  insert into ai.assistant_admin_config(
    singleton, enabled, provider, model, base_url, system_prompt, tone,
    max_reply_chars, fallback_reply, use_customer_key, use_admin_key,
    updated_at, updated_by
  ) values (
    true, coalesce(p_enabled, true), v_provider, v_model, v_base_url,
    btrim(coalesce(p_system_prompt, '')), v_tone,
    greatest(200, least(coalesce(p_max_reply_chars, 700), 2000)),
    btrim(coalesce(p_fallback_reply, '')),
    coalesce(p_use_customer_key, false), coalesce(p_use_admin_key, false),
    now(), auth.uid()
  )
  on conflict (singleton) do update set
    enabled = excluded.enabled,
    provider = excluded.provider,
    model = excluded.model,
    base_url = excluded.base_url,
    system_prompt = excluded.system_prompt,
    tone = excluded.tone,
    max_reply_chars = excluded.max_reply_chars,
    fallback_reply = excluded.fallback_reply,
    use_customer_key = excluded.use_customer_key,
    use_admin_key = excluded.use_admin_key,
    updated_at = now(),
    updated_by = auth.uid();

  if nullif(btrim(coalesce(p_customer_api_key, '')), '') is not null then
    select id into v_customer_secret_id from vault.secrets
     where name = 'assistant_customer_provider_key'
     order by created_at desc limit 1;
    if v_customer_secret_id is null then
      perform vault.create_secret(
        btrim(p_customer_api_key), 'assistant_customer_provider_key',
        'Provider key managed for the customer assistant'
      );
    else
      perform vault.update_secret(
        v_customer_secret_id, btrim(p_customer_api_key),
        'assistant_customer_provider_key',
        'Provider key managed for the customer assistant'
      );
    end if;
  end if;

  if nullif(btrim(coalesce(p_admin_api_key, '')), '') is not null then
    select id into v_admin_secret_id from vault.secrets
     where name = 'assistant_admin_provider_key'
     order by created_at desc limit 1;
    if v_admin_secret_id is null then
      perform vault.create_secret(
        btrim(p_admin_api_key), 'assistant_admin_provider_key',
        'Provider key managed for the admin assistant'
      );
    else
      perform vault.update_secret(
        v_admin_secret_id, btrim(p_admin_api_key),
        'assistant_admin_provider_key',
        'Provider key managed for the admin assistant'
      );
    end if;
  end if;

  return public.admin_ai_assistant_config();
end;
$fn$;

create or replace function public.admin_ai_assistant_can_test_key()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select identity.has_permission('settings.write')
$fn$;

create or replace function public.assistant_runtime_config()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $fn$
  select jsonb_build_object(
    'enabled', c.enabled,
    'provider', c.provider,
    'model', c.model,
    'base_url', c.base_url,
    'system_prompt', c.system_prompt,
    'tone', c.tone,
    'max_reply_chars', c.max_reply_chars,
    'fallback_reply', c.fallback_reply,
    'use_customer_key', c.use_customer_key,
    'use_admin_key', c.use_admin_key,
    'customer_api_key', coalesce((
      select d.decrypted_secret from vault.decrypted_secrets d
       where d.name = 'assistant_customer_provider_key'
       order by d.created_at desc limit 1
    ), ''),
    'admin_api_key', coalesce((
      select d.decrypted_secret from vault.decrypted_secrets d
       where d.name = 'assistant_admin_provider_key'
       order by d.created_at desc limit 1
    ), ''),
    -- Keep the legacy runtime field until every deployed Edge Function is updated.
    'api_key', coalesce((
      select d.decrypted_secret from vault.decrypted_secrets d
       where d.name = 'assistant_provider_key'
       order by d.created_at desc limit 1
    ), '')
  )
  from ai.assistant_admin_config c
  where c.singleton = true
$fn$;

revoke all on function public.admin_ai_assistant_config() from public, anon;
revoke all on function public.admin_ai_assistant_save_config(
  text, text, text, text, text, integer, text, boolean,
  text, text, boolean, boolean
) from public, anon;
revoke all on function public.admin_ai_assistant_can_test_key() from public, anon;
revoke all on function public.assistant_runtime_config() from public, anon, authenticated;
grant execute on function public.admin_ai_assistant_config() to authenticated;
grant execute on function public.admin_ai_assistant_save_config(
  text, text, text, text, text, integer, text, boolean,
  text, text, boolean, boolean
) to authenticated;
grant execute on function public.admin_ai_assistant_can_test_key() to authenticated;
grant execute on function public.assistant_runtime_config() to service_role;

notify pgrst, 'reload schema';
