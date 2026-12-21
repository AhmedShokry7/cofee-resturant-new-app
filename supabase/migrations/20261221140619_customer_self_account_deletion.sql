-- Let a customer process their own freshly reauthenticated deletion request.
-- Administrators retain the existing ability to process requests they review.
CREATE OR REPLACE FUNCTION public.admin_claim_account_deletion_v2(p_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user uuid;
  v_token uuid;
  v_is_admin boolean := coalesce(
    identity.has_permission('admin.staff.write'),
    false
  );
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE insufficient_privilege;
  END IF;

  IF NOT v_is_admin THEN
    -- The customer path is limited to their own row and a recent Auth proof.
    IF NOT EXISTS (
      SELECT 1
        FROM identity.account_deletion_requests AS deletion_request
       WHERE deletion_request.id = p_id
         AND deletion_request.user_id = auth.uid()
    ) THEN
      RAISE insufficient_privilege;
    END IF;
    PERFORM identity.require_recent_customer_authentication();
  END IF;

  UPDATE identity.account_deletion_requests
     SET status = 'processing',
         claim_token = gen_random_uuid(),
         claim_expires_at = now() + interval '5 minutes',
         attempt_count = attempt_count + 1,
         last_error = NULL
   WHERE id = p_id
     AND (v_is_admin OR user_id = auth.uid())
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

REVOKE ALL ON FUNCTION public.admin_claim_account_deletion_v2(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_claim_account_deletion_v2(uuid)
  TO authenticated;
