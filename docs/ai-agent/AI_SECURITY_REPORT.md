# AI Security Report — Local Source Review

## Verified controls in source

- Provider credentials are read server-side. The Admin client sends requests to the Edge Function, which validates the caller token and requires active staff authorization for Admin chat and agent modes.
- Model-selected actions are restricted to a code-defined tool registry. Business data access uses caller-scoped RPCs; the model has no generated-SQL or service-role tool.
- Catalog, order, kitchen, and other supported mutations use permission-checked preview/confirmation flows. Final RPCs remain responsible for current permission, branch scope, record state, and transition validation.
- Admin inference opts out of customer answer memory and web search.
- Caller-supplied Admin agent continuation context is now shape-validated then discarded. Each request starts with empty evidence and must reacquire it through authorized tools. Regression coverage verifies a forged order row cannot satisfy the order-preview prerequisite or reach the business RPC. This addresses a forged-preview path; it was not evidence of an unauthorized database write or a confirmed branch-scope bypass.
- `index.test.ts` passes 75/75 and `admin-agent.test.ts` passes 104/104 using `deno test --no-check`. Deno formatting checks pass.

## Remaining security and release gaps

- Provider/RPC integration and Deno type checking were not completed. No live provider request or database call was made.
- Tool confirmation expiry, replay/idempotency, and field-level/customer-data policy still need operation-by-operation review and isolated database tests.
- Prompt-injection evaluations, cross-branch/user isolation, rate/budget enforcement under service failures, attachment safety, and customer/Admin separation need a dedicated evaluation suite.
- Provider endpoint validation, secret rotation, external provider retention terms, and live policy configuration were not independently verified. OpenRouter routing is constrained by provider/model policy checks, but the deployed route and stored model were not inspected.
- The dedicated provider-key test endpoint uses the existing `admin_ai_assistant_can_test_key()` permission gate (`settings.write`).
- The full Admin Flutter regression found five Theme Studio widget test failures caused by missing `AuthBloc` providers in test fixtures; see SEC-13 in the engineering backlog. This needs repair and rerun before release sign-off.

No deployment, remote database query, migration application, or production-data change was performed.
