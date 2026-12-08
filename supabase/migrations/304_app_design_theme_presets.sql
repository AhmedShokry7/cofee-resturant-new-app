-- Shared Theme Studio library. Classic remains the renderer fallback and
-- Modern is still protected by the existing owner-approval publish trigger.
-- Theme presets are saved as the theme block only; page documents and the
-- published design are never changed by these RPCs.

create table if not exists core.app_design_theme_presets (
  id uuid not null default gen_random_uuid(),
  name text not null,
  schema_version integer not null,
  theme jsonb not null,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint pk_app_design_theme_presets primary key (id),
  constraint ck_app_design_theme_presets_name
    check (char_length(btrim(name)) between 1 and 48),
  constraint ck_app_design_theme_presets_schema
    check (schema_version > 0),
  constraint ck_app_design_theme_presets_theme
    check (jsonb_typeof(theme) = 'object')
);

comment on table core.app_design_theme_presets is
  'Shared, validated theme-only presets managed through audited Theme Studio RPCs (304).';

alter table core.app_design_theme_presets enable row level security;
revoke all on core.app_design_theme_presets from public, anon, authenticated;

create index if not exists ix_app_design_theme_presets_updated_at
  on core.app_design_theme_presets (updated_at desc, id);

create or replace function public.admin_list_app_design_theme_presets()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_rows jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('design.edit') then
    raise exception 'missing permission: design.edit' using errcode = '42501';
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', p.id,
        'name', p.name,
        'schema_version', p.schema_version,
        'theme', p.theme,
        'created_at', p.created_at,
        'updated_at', p.updated_at
      ) order by p.updated_at desc, p.id
    ),
    '[]'::jsonb
  )
    into v_rows
    from core.app_design_theme_presets p;

  return v_rows;
end;
$fn$;

revoke all on function public.admin_list_app_design_theme_presets()
  from public, anon;
grant execute on function public.admin_list_app_design_theme_presets()
  to authenticated;

create or replace function public.admin_save_app_design_theme_preset(
  p_id uuid,
  p_name text,
  p_theme jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_name text := btrim(coalesce(p_name, ''));
  v_base jsonb;
  v_candidate jsonb;
  v_bad text;
  v_id uuid;
  v_now timestamptz;
  v_schema integer := 3;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('design.edit') then
    raise exception 'missing permission: design.edit' using errcode = '42501';
  end if;
  if v_name = '' or char_length(v_name) > 48 then
    raise exception 'theme preset name must be 1-48 characters'
      using errcode = '22023';
  end if;
  if p_theme is null or jsonb_typeof(p_theme) <> 'object' then
    raise exception 'theme preset must be a JSON object'
      using errcode = '22023';
  end if;

  -- Reuse the exact validator that guards drafts and publication. The theme
  -- is checked against the latest valid document while preserving its pages.
  select s.value
    into v_base
    from core.app_settings s
   where s.key in ('app_design_draft', 'app_design_published')
   order by case s.key when 'app_design_draft' then 0 else 1 end
   limit 1;

  if v_base is null then
    raise exception 'an app design document is required to validate a theme'
      using errcode = '55000';
  end if;

  v_candidate := jsonb_set(
    jsonb_set(v_base, '{schema_version}', to_jsonb(v_schema), true),
    '{theme}',
    p_theme,
    true
  );
  v_bad := core.app_design_is_valid(v_candidate);
  if v_bad is not null then
    raise exception 'theme preset is not valid: %', v_bad
      using errcode = '22023';
  end if;

  if p_id is not null then
    perform 1
      from core.app_design_theme_presets
     where id = p_id
     for update;
    if not found then
      raise exception 'theme preset not found' using errcode = 'P0001';
    end if;
  end if;

  insert into core.app_design_theme_presets (
    id, name, schema_version, theme, created_by
  )
  values (
    coalesce(p_id, gen_random_uuid()),
    v_name,
    v_schema,
    p_theme,
    auth.uid()
  )
  on conflict (id) do update
    set name = excluded.name,
        schema_version = excluded.schema_version,
        theme = excluded.theme,
        updated_at = now()
  returning id, updated_at into v_id, v_now;

  perform identity.audit(
    'core.app_design.theme_preset.save',
    'app_design_theme_preset',
    v_id,
    jsonb_build_object('overwritten', p_id is not null),
    jsonb_build_object('name', v_name, 'schema_version', v_schema),
    null
  );

  return jsonb_build_object(
    'id', v_id,
    'name', v_name,
    'schema_version', v_schema,
    'theme', p_theme,
    'updated_at', v_now
  );
end;
$fn$;

revoke all on function public.admin_save_app_design_theme_preset(uuid, text, jsonb)
  from public, anon;
grant execute on function public.admin_save_app_design_theme_preset(uuid, text, jsonb)
  to authenticated;

create or replace function public.admin_delete_app_design_theme_preset(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_name text;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('design.edit') then
    raise exception 'missing permission: design.edit' using errcode = '42501';
  end if;

  delete from core.app_design_theme_presets p
   where p.id = p_id
   returning p.name into v_name;
  if v_name is null then
    raise exception 'theme preset not found' using errcode = 'P0001';
  end if;

  perform identity.audit(
    'core.app_design.theme_preset.delete',
    'app_design_theme_preset',
    p_id,
    null,
    jsonb_build_object('name', v_name),
    null
  );
  return jsonb_build_object('deleted', true);
end;
$fn$;

revoke all on function public.admin_delete_app_design_theme_preset(uuid)
  from public, anon;
grant execute on function public.admin_delete_app_design_theme_preset(uuid)
  to authenticated;

notify pgrst, 'reload schema';
