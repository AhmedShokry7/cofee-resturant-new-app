# AI Agent Architecture — Verified Baseline

**Status:** Implementation baseline, 2026-11-30. The read-only tool loop is implemented; this is not a claim that the target agent is complete.

## Current request path

The customer assistant and admin assistant call the `ai-assistant` Supabase Edge Function. Provider keys remain server-side. Admin chat now has an `admin_agent` mode with a bounded native OpenRouter function-call loop and four reviewed aggregate read tools. The Edge Function invokes each tool using the authenticated caller JWT; the RPC remains responsible for staff, permission and branch checks. Flutter still handles catalog/order write previews before this route. Other reads can fall back to the prior permission-scoped Flutter repository if the agent is unavailable.

## Target architecture

1. Flutter sends an authenticated conversation turn plus trusted UI context identifiers (never client asserted roles or permissions).
2. The server validates the session and loads current role, organization, branch scope, and permissions.
3. A versioned registry ranks reviewed tool definitions; only relevant definitions are supplied to the model.
4. The model may request a structured tool call. The server validates its schema and policy, then invokes a reviewed operation using the caller's JWT/RLS context.
5. Consequential operations return a preview bound to actor, exact parameters, current record state, scope, expiry, and idempotency key. A separate explicit confirmation executes it.
6. Results are re-read and verified before a structured response is returned. Tool progress, errors, and audit events are persisted without unnecessary sensitive prompts.
7. Persistent conversations/tasks and admin monitoring use additive, user-isolated schema only after database safeguards are satisfied.

## Implemented foundation

- Server-side provider proxy and provider usage recording: `supabase/functions/ai-assistant/handler.ts`.
- Scoped admin reads and operational metrics: `app/admin_app/lib/features/admin_assistant/data/admin_assistant_live_data_repository.dart` and the `admin_assistant_*` RPC migrations.
- Product/category/coupon preview and execution RPCs: `supabase/migrations/276_admin_assistant_catalog_coupon_actions.sql`.
- Order previews/actions and POS order approval: migrations 273–277.
- `supabase/functions/ai-assistant/admin-agent.ts` implements the bounded loop, argument validation, and four read-only registry entries. Native tool call parsing lives in `handler.ts`.
- `supabase/functions/admin-ai-agent/index.ts` is the dedicated JWT-verified route; it isolates admin requests from any older deployed customer endpoint. It is source-complete but has not been deployed or live-tested.
- No write tools are model-invokable yet. Product creation through natural conversation remains on the existing deterministic preview path; the requested new-product scenario has not been executed end-to-end.
- Provider/model tool compatibility has not been live-tested. The function deliberately refuses the agent route unless the selected configured provider is OpenRouter.

## Next implementation boundary

Next, add mocked handler tests, expose structured execution states in the Flutter panel, then integrate prepared write previews with caller-bound confirmation. Add persistent admin conversations only after a restorable backup and migration-chain reconciliation. Do not send service-role credentials or arbitrary SQL to a model.
