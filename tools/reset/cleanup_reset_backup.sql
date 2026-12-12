-- Authorized removal of old operational snapshots from the active database.
-- Run only after checking the fresh external database and Storage backup.
\set ON_ERROR_STOP on
BEGIN;
SELECT pg_advisory_xact_lock(hashtext('new-coffee-operational-reset'));
DO $purge$
DECLARE
  item record;
  table_count integer;
  fk_count integer;
  trigger_count integer;
  removed bigint := 0;
  affected bigint;
  remaining bigint;
BEGIN
  IF current_database() <> 'postgres' OR current_user <> 'postgres' OR
     (SELECT count(*) FROM auth.users WHERE lower(email) = 'admin@test.local') <> 1 THEN
    RAISE EXCEPTION 'Reset target or Owner precondition failed';
  END IF;
  SELECT count(*) INTO table_count FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='_reset_backup' AND c.relkind='r';
  SELECT count(*) INTO fk_count FROM pg_constraint WHERE contype='f' AND
    (conrelid IN (SELECT oid FROM pg_class WHERE relnamespace='_reset_backup'::regnamespace)
     OR confrelid IN (SELECT oid FROM pg_class WHERE relnamespace='_reset_backup'::regnamespace));
  SELECT count(*) INTO trigger_count FROM pg_trigger WHERE NOT tgisinternal AND
    tgrelid IN (SELECT oid FROM pg_class WHERE relnamespace='_reset_backup'::regnamespace);
  IF table_count <> 63 OR fk_count <> 0 OR trigger_count <> 0 THEN
    RAISE EXCEPTION 'Backup schema changed: tables %, FKs %, triggers %', table_count,fk_count,trigger_count;
  END IF;
  FOR item IN SELECT c.relname FROM pg_class c WHERE c.relnamespace='_reset_backup'::regnamespace
              AND c.relkind='r' ORDER BY c.relname LOOP
    EXECUTE format('DELETE FROM _reset_backup.%I', item.relname);
    GET DIAGNOSTICS affected = ROW_COUNT;
    removed := removed + affected;
  END LOOP;
  IF removed <> 433 THEN RAISE EXCEPTION 'Old backup row count changed: %',removed; END IF;
  FOR item IN SELECT c.relname FROM pg_class c WHERE c.relnamespace='_reset_backup'::regnamespace
              AND c.relkind='r' ORDER BY c.relname LOOP
    EXECUTE format('SELECT count(*) FROM _reset_backup.%I',item.relname) INTO remaining;
    IF remaining <> 0 THEN RAISE EXCEPTION 'Backup table still populated: %',item.relname; END IF;
  END LOOP;
  RAISE NOTICE 'Purged % rows across % _reset_backup tables',removed,table_count;
END $purge$;
COMMIT;
