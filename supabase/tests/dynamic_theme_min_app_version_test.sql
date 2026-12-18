-- Source-only compatibility validator tests for
-- 20261207110000_app_design_min_app_version_gate.sql.
-- Run only on an isolated database after that migration has been applied.
-- This test calls the immutable validator; it writes no rows and publishes no
-- design. Do not apply or run it against the linked production database.
do $$
declare
  v_answer text;
  v_base jsonb := '{
    "schema_version":3,
    "pages":[{"page":"home","root":{"id":"page-home","type":"page","visible":true,"properties":{},"children":[]}}]
  }'::jsonb;
begin
  v_answer := core.app_design_is_valid(
    jsonb_set(
      v_base,
      '{theme}',
      '{"min_app_version":"1.2.0"}'::jsonb
    )
  );
  if v_answer is not null then
    raise exception 'FAIL: valid minimum app version rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      jsonb_set(v_base, '{schema_version}', '2'::jsonb),
      '{theme}',
      '{"min_app_version":"1.2.0"}'::jsonb
    )
  );
  if v_answer <> 'theme_version' then
    raise exception 'FAIL: v2 unexpectedly accepted min app version: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      v_base,
      '{theme}',
      '{"min_app_version":"01.2.0"}'::jsonb
    )
  );
  if v_answer <> 'theme_min_app_version' then
    raise exception 'FAIL: malformed minimum app version was not rejected: %', v_answer;
  end if;

  v_answer := core.app_design_is_valid(
    jsonb_set(
      v_base,
      '{theme}',
      '{"min_app_version":null}'::jsonb
    )
  );
  if v_answer <> 'theme_min_app_version' then
    raise exception 'FAIL: null minimum app version was not rejected: %', v_answer;
  end if;
end;
$$;
