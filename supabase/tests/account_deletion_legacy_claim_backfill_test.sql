-- Existing pre-lease workers receive a bounded grace period during migration.
-- The synthetic request and migration DDL roll back together.
\set ON_ERROR_STOP on

BEGIN;

INSERT INTO identity.account_deletion_requests (id, user_id, status)
VALUES (
  'ad430000-0000-4000-8000-000000000001',
  'ad130000-0000-4000-8000-000000000099',
  'processing'
);

\ir ../migrations/20261213130000_account_deletion_claim_leases.sql

DO $backfill$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM identity.account_deletion_requests
     WHERE id = 'ad430000-0000-4000-8000-000000000001'
       AND status = 'processing'
       AND claim_token IS NULL
       AND claim_expires_at > now()
  ) THEN
    RAISE EXCEPTION 'FAIL: pre-lease processing request has no grace lease';
  END IF;
END
$backfill$;

ROLLBACK;
