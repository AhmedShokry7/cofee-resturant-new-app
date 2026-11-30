# Marketing security review (workspace change)

## Positive controls in source
- Provider setup stores labels and notes only; no OAuth secrets are accepted by the Flutter app.
- Client purchase-completion events are rejected; verified purchases require `service_role` and an existing completed order.
- Purchase events dedupe by order ID.
- Cart records are branch scoped and do not expose customer email in the RPC payload.
- New tables use RLS with authenticated direct writes revoked; intended writes go through restricted RPCs/service role.
- Workflow definitions have node/edge/count validation and cycle rejection.
- Segment preview uses fixed field/operator fragments and validates numeric values before dynamic SQL construction.
- New permissions separate analytics, integrations, automation, carts, and audience actions.

## Risks and limitations
- The migration has not been applied or tested against the remote database; referenced schema compatibility remains unverified.
- Full RLS/permission and branch-isolation tests are pending.
- Provider credential Vault integration and webhook signature validation do not exist yet.
- Provider connections table metadata is readable to permitted users; never put secrets in `metadata`.
- The current workflow JSON may need tighter node configuration validation before an execution worker is implemented.
- Segment preview supports only the current UI subset; other saved rule dimensions fail clearly at preview.
- No production readiness or legal/privacy approval is claimed.
