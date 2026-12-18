# AI Provider Configuration

The Edge Function resolves provider credentials from server environment secrets and may load server-side channel settings. The Flutter admin repository invokes the dedicated `admin-ai-agent` endpoint; it does not receive provider keys. Provider usage totals are recorded through the existing telemetry RPC.

The new tool-calling route requires the stored admin provider to be explicitly `openrouter`, and does not fall back to another provider. This validates selection in code only; it does not validate the exact stored model or its tool-call support.

**Read-only TEST config check (2026-11-30):** project `webzzasosevzymftgszn` (`cofee-resturant-new-app`) reports admin provider `openrouter`, base URL `https://openrouter.ai/api/v1`, model `gemini-3.8-flash`, and `use_admin_key=true`. The key is stored in Vault and was not read or exposed.

The stored short name is not OpenRouter's canonical slug. The server now canonicalizes this legacy Gemini alias to `google/gemini-3.8-flash` for admin requests and the provider test, while leaving the database setting untouched. OpenRouter's public model page currently lists that slug and states native tool calls and JSON-schema structured output are supported, with a 1,048,576-token context and up to 65,536 completion tokens. It lists paid standard rates of $0.75/M input and $3.75/M output. See [OpenRouter model details](https://openrouter.ai/google/gemini-3.8-flash).

**Validation status:** configuration and public model metadata are verified; a credentialed connection was not performed. No authorized admin session was available for the existing provider-test flow. Arabic/Saudi dialect quality, account-specific rate limits, streaming behavior through this app, and actual tool-call responses remain untested. The new endpoint refuses other configured providers rather than silently falling back. Customer and admin channels remain isolated.
