-- Local validator contract for 20261207190000_theme_screen_preset_overrides.sql.
-- Execute only on an isolated database after applying local migrations.
do $$
declare
  v_base jsonb := '{
    "schema_version": 3,
    "pages":[{"page":"home","root":{"id":"page-home","type":"page","visible":true,"properties":{},"children":[]}}]
  }'::jsonb;
  v_answer text;
begin
  if not core.app_design_uses_modern_preset(
    '{"theme":{"preset":"classic","screen_overrides":{"checkout":"modern"}}}'::jsonb
  ) then
    raise exception 'FAIL: Modern screen override missed the owner approval gate';
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(v_base, '{theme}', '{"screen_overrides":{"home":"modern","checkout":"classic"}}'::jsonb)
  );
  if v_answer is not null then
    raise exception 'FAIL: allowlisted per-screen presets rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(v_base, '{theme}', '{"screen_overrides":{"admin_console":"modern"}}'::jsonb)
  );
  if v_answer <> 'theme_screen_key' then
    raise exception 'FAIL: unknown screen was not rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(v_base, '{theme}', '{"screen_overrides":{"checkout":"remote_widget"}}'::jsonb)
  );
  if v_answer <> 'theme_screen_preset' then
    raise exception 'FAIL: unknown preset was not rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '2'::jsonb),
      '{theme}', '{"screen_overrides":{"checkout":"modern"}}'::jsonb
    )
  );
  if v_answer <> 'theme_version' then
    raise exception 'FAIL: schema v2 unexpectedly accepted screen overrides: %', v_answer;
  end if;
end;
$$;
