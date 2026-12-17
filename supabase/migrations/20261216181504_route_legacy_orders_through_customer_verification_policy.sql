-- Remove the historical unconditional Auth-phone checks from legacy order
-- RPCs. The centralized policy remains the only phone eligibility authority.
-- This preserves Auth ownership proof, contact-phone requirements, order
-- idempotency, rate limits, and all order/amount validation.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

DO $migration$
DECLARE
  v_oid oid;
  v_definition text;
  v_gate_pattern constant text :=
    E'(?i)if\\s+not\\s+identity\\.current_customer_phone_verified\\s*\\(\\s*\\)\\s+then\\s+raise\\s+exception\\s+''verified phone required''\\s+using\\s+errcode\\s*=\\s*''42501''\\s*;\\s+end\\s+if\\s*;';
  v_replacement text := E'\n';
BEGIN
  v_oid := to_regprocedure(
    'orders.place_order(uuid,text,text,uuid,text,text,uuid)'
  );
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'legacy orders.place_order signature is unavailable';
  END IF;
  v_definition := pg_get_functiondef(v_oid);
  IF (SELECT count(*) FROM regexp_matches(v_definition, v_gate_pattern, 'g')) <> 1 THEN
    RAISE EXCEPTION 'expected one historical phone gate in orders.place_order';
  END IF;
  v_definition := regexp_replace(v_definition, v_gate_pattern, v_replacement, 'g');
  IF position('identity.current_customer_phone_verified()' in v_definition) > 0
     OR position('identity.require_customer_verification(' in v_definition) = 0 THEN
    RAISE EXCEPTION 'orders.place_order did not retain centralized enforcement';
  END IF;
  EXECUTE v_definition;

  v_oid := to_regprocedure(
    'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'
  );
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'legacy orders.place_order_with_lines signature is unavailable';
  END IF;
  v_definition := pg_get_functiondef(v_oid);
  IF (SELECT count(*) FROM regexp_matches(v_definition, v_gate_pattern, 'g')) <> 1 THEN
    RAISE EXCEPTION 'expected one historical phone gate in orders.place_order_with_lines';
  END IF;
  v_definition := regexp_replace(v_definition, v_gate_pattern, v_replacement, 'g');
  IF position('identity.current_customer_phone_verified()' in v_definition) > 0 THEN
    RAISE EXCEPTION 'legacy phone gate remains in orders.place_order_with_lines';
  END IF;
  IF position('  if v_uid is null then' in v_definition) = 0 THEN
    RAISE EXCEPTION 'orders.place_order_with_lines authentication guard is unavailable';
  END IF;
  v_definition := replace(
    v_definition,
    '  if v_uid is null then',
    E'  perform identity.require_customer_verification(''cash_on_delivery'');\n  if v_uid is null then'
  );
  IF position('identity.require_customer_verification(''cash_on_delivery'')' in v_definition) = 0 THEN
    RAISE EXCEPTION 'central verification policy was not installed on legacy line checkout';
  END IF;
  EXECUTE v_definition;
END;
$migration$;

COMMIT;
