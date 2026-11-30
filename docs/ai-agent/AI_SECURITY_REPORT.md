# AI Security Report — Initial Assessment

## Verified controls in source

- Provider keys are read server-side; admin client sends messages to the Edge Function.
- Edge function validates a supplied user token and requires authentication for `admin_chat`.
- Business reads/actions use existing scoped RPCs/repositories rather than model-generated SQL.
- Catalog/order writes have server-side preview/confirmation paths and permissions.
- Admin model requests opt out of customer answer memory and web search.

## Gaps requiring implementation/review

- The new model-driven loop is read-only and uses a fixed registry; it has not had a live provider/RPC test yet. Writes are not available through model tools.
- The registry is code-defined; no admin enable/disable surface, persistent task state, or persistent admin conversation store exists.
- Request history and client-provided system content need a documented trust boundary before tool calling is added.
- Confirmation invalidation/idempotency and field-level/customer-data policy need operation-by-operation tests.
- Prompt injection, cross-branch/user isolation, rate/budget enforcement, attachment safety, and customer/admin separation require a dedicated evaluation suite.
- Secret rotation, provider endpoint validation, external provider retention terms, and live policy configuration were not examined here.

The model call is OpenRouter-only by provider-name check; the exact stored model and its tool-call behavior have not been verified. No unrestricted SQL or service-role interface is exposed through registered tools. Security sign-off and live integration tests remain outstanding.

The dedicated endpoint requires the existing server-side `admin_ai_assistant_can_test_key()` check before calling the provider. This currently gates on `settings.write`; it prevents arbitrary authenticated customer calls from using the admin provider, at the cost of temporarily excluding staff who lack that permission.
