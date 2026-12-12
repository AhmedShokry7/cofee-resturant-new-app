-- Independently removable AI operational history only.
-- Execute with psql -X -v ON_ERROR_STOP=1 -f after fresh DB/Storage backups.
-- Entire transaction rolls back on a missing table, external FK, or failure.
BEGIN;
SELECT pg_advisory_xact_lock(hashtext('new-coffee-operational-reset'));
DO $guard$
DECLARE
  candidates text[] := ARRAY[
    'ai.assistant_conversations','ai.assistant_feedback',
    'ai.assistant_knowledge_gaps','ai.assistant_learning_candidates',
    'ai.assistant_memory_consent','ai.assistant_messages',
    'ai.assistant_provider_request_history','ai.assistant_provider_usage_daily',
    'ai.conversation_feedback','ai.conversation_patterns','ai.conversations',
    'ai.customer_memory'
  ];
  item text;
  blocked text;
BEGIN
  IF current_database() <> 'postgres' OR
     (SELECT count(*) FROM auth.users WHERE lower(email)='admin@test.local') <> 1
  THEN RAISE EXCEPTION 'Target database or Owner precondition failed'; END IF;
  FOREACH item IN ARRAY candidates LOOP
    IF to_regclass(item) IS NULL THEN
      RAISE EXCEPTION 'Missing expected table %', item;
    END IF;
  END LOOP;
  SELECT format('%I.%I -> %I.%I',cn.nspname,c.relname,pn.nspname,p.relname)
    INTO blocked
  FROM pg_constraint fk
  JOIN pg_class c ON c.oid=fk.conrelid
  JOIN pg_namespace cn ON cn.oid=c.relnamespace
  JOIN pg_class p ON p.oid=fk.confrelid
  JOIN pg_namespace pn ON pn.oid=p.relnamespace
  WHERE fk.contype='f'
    AND format('%I.%I',pn.nspname,p.relname)=ANY(candidates)
    AND NOT format('%I.%I',cn.nspname,c.relname)=ANY(candidates)
  LIMIT 1;
  IF blocked IS NOT NULL THEN
    RAISE EXCEPTION 'External FK into AI history candidate: %',blocked;
  END IF;
END $guard$;

-- Leaf rows first. No DDL, constraint changes, or RLS changes.
DELETE FROM ai.assistant_learning_candidates;
DELETE FROM ai.assistant_feedback;
DELETE FROM ai.assistant_messages;
DELETE FROM ai.customer_memory;
DELETE FROM ai.assistant_conversations;
DELETE FROM ai.conversation_feedback;
DELETE FROM ai.conversations;
DELETE FROM ai.assistant_knowledge_gaps;
DELETE FROM ai.assistant_memory_consent;
DELETE FROM ai.assistant_provider_request_history;
DELETE FROM ai.assistant_provider_usage_daily;
DELETE FROM ai.conversation_patterns;

DO $verify$
BEGIN
  IF EXISTS (SELECT 1 FROM ai.assistant_conversations) OR
     EXISTS (SELECT 1 FROM ai.assistant_messages) OR
     EXISTS (SELECT 1 FROM ai.conversations) OR
     EXISTS (SELECT 1 FROM ai.customer_memory) THEN
    RAISE EXCEPTION 'AI history cleanup postcondition failed';
  END IF;
END $verify$;
COMMIT;
