-- Local contract tests for 20261206223033_dynamic_theme_engine_v3.sql.
-- This file only invokes the immutable validator; it does not insert data,
-- change a schema, or publish a design. Run on an isolated database after the
-- migration has been applied there. Never apply to the linked production DB.
do $$
declare
  v_answer text;
  v_base jsonb := '{
    "pages":[{"page":"home","root":{"id":"page-home","type":"page","visible":true,"properties":{},"children":[]}}]
  }'::jsonb;
begin
  -- Version 1 with no theme remains valid and therefore retains Classic.
  v_answer := core.app_design_is_valid(
    jsonb_set(v_base, '{schema_version}', '1'::jsonb)
  );
  if v_answer is not null then
    raise exception 'FAIL: legacy v1 Classic document rejected: %', v_answer;
  end if;

  -- Version 2 retains its existing theme contract.
  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '2'::jsonb),
      '{theme}', '{"colors":{"primary":"#087F68"},"radius_scale":"soft"}'::jsonb
    )
  );
  if v_answer is not null then
    raise exception 'FAIL: legacy v2 Classic document rejected: %', v_answer;
  end if;

  -- v3 accepts only named built-in renderer choices.
  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '3'::jsonb),
      '{theme}', '{
        "preset":"modern",
        "spacing_scale":"spacious",
        "motion_preset":"expressive",
        "component_variants":{
          "product_card":"editorial",
          "home_header":"editorial",
          "bottom_navigation":"floating"
        }
      }'::jsonb
    )
  );
  if v_answer is not null then
    raise exception 'FAIL: valid modern v3 configuration rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '2'::jsonb),
      '{theme}', '{"preset":"modern"}'::jsonb
    )
  );
  if v_answer <> 'theme_version' then
    raise exception 'FAIL: v2 unexpectedly accepted v3 preset: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '3'::jsonb),
      '{theme}', '{"preset":"remote_widget"}'::jsonb
    )
  );
  if v_answer <> 'theme_preset' then
    raise exception 'FAIL: unknown preset was not rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '3'::jsonb),
      '{theme}', '{"component_variants":{"product_card":"remote_code"}}'::jsonb
    )
  );
  if v_answer <> 'theme_component_variant' then
    raise exception 'FAIL: unknown component variant was not rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '3'::jsonb),
      '{theme}', '{"component_variants":{"unregistered":"classic"}}'::jsonb
    )
  );
  if v_answer <> 'theme_component_variant' then
    raise exception 'FAIL: unregistered component was not rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '3'::jsonb),
      '{theme}', '{"source":"import dart:mirrors;"}'::jsonb
    )
  );
  if v_answer <> 'theme_key' then
    raise exception 'FAIL: executable/unknown theme field was not rejected: %', v_answer;
  end if;
end;
$$;
