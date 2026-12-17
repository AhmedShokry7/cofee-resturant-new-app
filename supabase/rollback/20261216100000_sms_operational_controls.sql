-- SMS control rollback is intentionally forward-only. Dropping the reservation
-- RPC or counters while send-sms is deployed reopens SMS abuse and can bypass
-- emergency suspension. Disable the Auth hook and revoke provider credentials
-- through the approved control plane before any deliberate rollback. This file
-- never drops state, claims, counters, or functions.
DO $rollback$
BEGIN
  RAISE EXCEPTION 'SMS operational controls rollback refused; keep the fail-closed gate and deploy a forward repair';
END;
$rollback$;
