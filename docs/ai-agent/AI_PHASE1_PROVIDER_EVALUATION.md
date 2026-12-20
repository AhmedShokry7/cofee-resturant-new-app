# Phase 1 — Provider and Model Evaluation

**Date:** 2026-12-20
**Decision:** Configuration can be reported; successful runtime provider use and model quality cannot be confirmed safely in the current project.

## Current configuration evidence

| Surface | Configured provider/model | Credential evidence | Runtime evidence |
|---|---|---|---|
| Customer AI Edge channel | OpenRouter / stored alias gemini-3.8-flash; base URL https://openrouter.ai/api/v1; use_customer_key=true. | Vault existence query returned customer_key_present=true; value was not selected or displayed. | No successful request verified. ai.assistant_provider_request_history and assistant_provider_usage_daily both have 0 rows. |
| Ordinary Admin chat channel | OpenRouter / stored alias gemini-3.8-flash; same base URL; use_admin_key=true. | Vault existence query returned admin_key_present=true; value was not selected or displayed. | No successful request verified. |
| Admin Agent tool route | Not established from DB admin_* settings. Source uses Edge environment provider candidates and enforces free-only/tool-capable business-data routing plus policy approval. | Edge environment key presence/model was not exposed by a safe read-only query. | No route confirmed. The DB provider-policy-acknowledgement table has 0 rows, and no authenticated synthetic staff session was available. |

gemini-3.8-flash is a stored alias. The shared handler canonicalizes short Gemini model identifiers for OpenRouter requests. That source transformation is not evidence that a request reached google/gemini-3.8-flash, or that the provider returned a valid answer.

## Fallback and control behavior

- With a channel-selected DB key, source uses that channel's configured provider/model as the channel route. The fallback environment candidates are constructed in this order when the channel does not select its own key: Groq, Gemini, OpenRouter (subject to configured secrets and server gates).
- Customer client retry is bounded to one transient timeout/5xx retry; rate-limited/rejected requests are not retried. Client call timeout is 35 seconds; Edge provider call timeout is 30 seconds. Provider routes have cooldown/error handling.
- Admin Agent is separate: it ignores the DB-stored Admin chat key, requires an authenticated caller and a zero-cost tool-capable environment route, checks recorded provider/business-data policy approval, and has a bounded 5-iteration / 6-tool-call plan.
- The Admin Agent’s actual Edge secrets, model environment, free-only setting, provider acceptance, latency, token use, structured tool-call quality, and response error rate are all **NOT VERIFIED**.

## Live request decision

No real provider request was sent. Source shows that ai-assistant consumes a database rate-limit counter via increment_assistant_rate_limit and records provider usage via record_assistant_provider_usage; the live path can also write request history. A synthetic prompt would therefore still modify production state. An Admin Agent request would additionally send data through a hosted route and write usage telemetry, and there is no isolated database branch or synthetic authenticated staff session. This conflicts with the no-production-write boundary.

No real customer details or order data were sent to any provider. No provider change, deployment, or production setting change was made.

## Cost estimate for a future isolated pilot

The configured OpenRouter page currently lists standard Gemini 3.8 Flash rates of **$0.75 per million input tokens** and **$3.75 per million output tokens** ([OpenRouter model pricing](https://openrouter.ai/google/gemini-3.8-flash?view=api)). For a five-request pilot at an assumed 3,000 input and 500 output tokens per request:

- Input: 15,000 tokens ≈ $0.01125.
- Output: 2,500 tokens ≈ $0.009375.
- Estimated total: **about $0.021**, excluding route/provider variation and any pricing changes.

This is only a planning estimate. The database config alone does not prove that the live route uses this model or tariff. A 200-request live benchmark was not run.

## Evaluation results

| Measure | Result |
|---|---|
| Arabic / Egyptian dialect quality | **NOT VERIFIED** — no model output observed. |
| Instruction following and context retention | **NOT VERIFIED** — local tests use deterministic fakes. |
| Structured output and Admin tool selection | **NOT VERIFIED** — Edge/Deno tests were not run; no live Agent route. |
| Hallucination resistance | **NOT VERIFIED** against a live model. Local fallback tests cover refusal/grounding examples only. |
| Latency, token consumption, cost, and error rate | **NOT VERIFIED** — telemetry tables are empty and no request was made. |
| Provider availability | **NOT VERIFIED** for the configured runtime. Vault presence proves only that a secret value exists, not that the credential is valid or permitted. |
| Model replacement decision | **No evidence for replacement.** Current model quality is unknown. Improve/verify data grounding and obtain a safe pilot before comparing models. |

## Conditions for the next live evaluation

Use an approved isolated Supabase preview/staging environment with synthetic business fixtures, a synthetic staff JWT, a deliberately approved provider route, no customer PII, a short five-request sample, and explicit token/cost ceilings. Record selected route/model from server diagnostics, latency, token usage, returned tool names/arguments, and independent SQL ground truth. Keep Customer and Admin credentials, memories, and permission scopes separate.
