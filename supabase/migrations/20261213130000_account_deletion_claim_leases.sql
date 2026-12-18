-- Serialize account-deletion workers and make stale worker completions safe.
-- The external Auth deletion may outlive this transaction, so each claim owns
-- a short lease token that is required by the completion RPC.

ALTER TABLE identity.account_deletion_requests
  ADD COLUMN IF NOT EXISTS claim_token uuid,
  ADD COLUMN IF NOT EXISTS claim_expires_at timestamptz;

-- Give in-flight requests claimed by the pre-lease Edge Function a short
-- grace window. Its legacy finish RPC remains usable during that window, then
-- v2 may recover the request if the old worker crashed.
UPDATE identity.account_deletion_requests
   SET claim_expires_at = now() + interval '5 minutes'
 WHERE status = 'processing'
   AND claim_token IS NULL
   AND claim_expires_at IS NULL;

CREATE INDEX IF NOT EXISTS account_deletion_processing_lease_idx
  ON identity.account_deletion_requests (claim_expires_at)
  WHERE status = 'processing';

CREATE OR REPLACE FUNCTION public.admin_claim_account_deletion(p_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid;
BEGIN
  IF NOT identity.has_permission('admin.staff.write') THEN
    RAISE insufficient_privilege;
  END IF;

  -- Legacy Edge callers may claim a new pending row, but may not steal an
  -- active or expired leased claim from the token-aware implementation.
  UPDATE identity.account_deletion_requests
     SET status = 'processing',
         claim_expires_at = now() + interval '5 minutes',
         attempt_count = attempt_count + 1,
         last_error = NULL
   WHERE id = p_id
     AND status = 'pending'
     AND claim_token IS NULL
  RETURNING user_id INTO v_user;

  IF v_user IS NULL THEN
    RAISE EXCEPTION 'deletion request not found or closed';
  END IF;
  RETURN v_user;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_claim_account_deletion_v2(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid;
  v_token uuid;
BEGIN
  IF NOT identity.has_permission('admin.staff.write') THEN
    RAISE insufficient_privilege;
  END IF;

  UPDATE identity.account_deletion_requests
     SET status = 'processing',
         claim_token = gen_random_uuid(),
         claim_expires_at = now() + interval '5 minutes',
         attempt_count = attempt_count + 1,
         last_error = NULL
   WHERE id = p_id
     AND (
       status = 'pending'
       OR (status = 'processing' AND claim_expires_at <= now())
     )
  RETURNING user_id, claim_token INTO v_user, v_token;

  IF v_user IS NULL THEN
    RAISE EXCEPTION 'deletion request not found, active, or closed';
  END IF;

  RETURN jsonb_build_object('user_id', v_user, 'claim_token', v_token);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reject_account_deletion(
  p_id uuid,
  p_note text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT identity.has_permission('admin.staff.write') THEN
    RAISE insufficient_privilege;
  END IF;

  UPDATE identity.account_deletion_requests
     SET status = 'rejected',
         processed_at = now(),
         claim_token = NULL,
         claim_expires_at = NULL,
         resolution_note = left(coalesce(p_note, 'Request reviewed by administration'), 300)
   WHERE id = p_id
     AND status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'deletion request not found or closed';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.service_finish_account_deletion(
  p_id uuid,
  p_user uuid,
  p_error text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_finished boolean := false;
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE insufficient_privilege;
  END IF;

  -- Support an in-flight legacy Edge invocation only while no lease token has
  -- replaced its claim. In particular, a stale failure cannot reopen a
  -- completed request or overwrite another worker's active lease.
  IF p_error IS NOT NULL THEN
    UPDATE identity.account_deletion_requests
       SET status = 'pending',
           claim_token = NULL,
           claim_expires_at = NULL,
           last_error = left(p_error, 500)
     WHERE id = p_id
       AND user_id = p_user
       AND status = 'processing'
       AND claim_token IS NULL;
    v_finished := FOUND;
  ELSE
    UPDATE identity.account_deletion_requests
       SET status = 'completed',
           processed_at = now(),
           claim_token = NULL,
           claim_expires_at = NULL,
           last_error = NULL,
           resolution_note = 'Account access revoked; profile anonymized; financial and order records retained.'
     WHERE id = p_id
       AND user_id = p_user
       AND status = 'processing'
       AND claim_token IS NULL;
    v_finished := FOUND;
    IF v_finished THEN
      UPDATE identity.profiles
         SET full_name = 'Deleted account',
             email = NULL,
             phone = NULL,
             avatar_url = NULL,
             branch_id = NULL
       WHERE id = p_user;
    END IF;
  END IF;

  IF NOT v_finished THEN
    RAISE EXCEPTION 'deletion claim expired or superseded';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.service_finish_account_deletion_v2(
  p_id uuid,
  p_user uuid,
  p_claim_token uuid,
  p_error text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_finished boolean := false;
BEGIN
  IF auth.role() <> 'service_role' THEN
    RAISE insufficient_privilege;
  END IF;

  IF p_error IS NOT NULL THEN
    UPDATE identity.account_deletion_requests
       SET status = 'pending',
           claim_token = NULL,
           claim_expires_at = NULL,
           last_error = left(p_error, 500)
     WHERE id = p_id
       AND user_id = p_user
       AND status = 'processing'
       AND claim_token = p_claim_token;
    v_finished := FOUND;
  ELSE
    UPDATE identity.account_deletion_requests
       SET status = 'completed',
           processed_at = now(),
           claim_token = NULL,
           claim_expires_at = NULL,
           last_error = NULL,
           resolution_note = 'Account access revoked; profile anonymized; financial and order records retained.'
     WHERE id = p_id
       AND user_id = p_user
       AND status = 'processing'
       AND claim_token = p_claim_token;
    v_finished := FOUND;
    IF v_finished THEN
      UPDATE identity.profiles
         SET full_name = 'Deleted account',
             email = NULL,
             phone = NULL,
             avatar_url = NULL,
             branch_id = NULL
       WHERE id = p_user;
    END IF;
  END IF;

  IF NOT v_finished THEN
    RAISE EXCEPTION 'deletion claim expired or superseded';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_claim_account_deletion_v2(uuid)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.service_finish_account_deletion_v2(uuid, uuid, uuid, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_claim_account_deletion_v2(uuid)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.service_finish_account_deletion_v2(uuid, uuid, uuid, text)
  TO service_role;
