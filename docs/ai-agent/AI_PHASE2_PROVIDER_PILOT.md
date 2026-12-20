# Phase 2 — Provider Pilot

> **Phase 3 follow-up (2026-12-20):** The database still records no provider request history, daily usage, or provider-policy acknowledgement rows. The channel config is enabled for OpenRouter with the `gemini-3.8-flash` alias, but that is configuration evidence only. No key values were read and no inference was sent because the approved low-cost route and effective spending ceiling could not be established. See `AI_PHASE3_PROVIDER_RESULTS.md`.

**Status:** **NOT RUN**. No provider request was made.

## Execution paths

| Path | Route/source evidence | Actual provider/model answer | Latency / tokens / cost |
|---|---|---|---|
| Customer AI | Customer client targets the `ai-assistant` Edge route; the local fallback remains available. | NOT VERIFIED in this phase | Not measured |
| Ordinary Admin AI chat | Separate Admin chat path and provider configuration. A configured alias is not evidence of an accepted runtime request. | NOT VERIFIED in this phase | Not measured |
| Admin AI Agent | Separate authenticated tool-using Edge route; source registry and tool policies exist. | NOT VERIFIED in this phase | Not measured |

Phase 1 source review recorded an OpenRouter configuration alias for the Customer/Admin chat path, but no successful response confirmed the runtime provider or canonical model. The Agent path has a separate route/configuration. This phase did not inspect or change secrets, provider settings, or deployed function settings.

## Safety decision

The only connected project is `cofee-resturant-new-app` / `webzzasosevzymftgszn`; its repo configuration labels it production and Supabase lists no development branch. Customer AI requests can write rate-limit and provider-usage state. Admin Agent requests require staff auth, policy approval, and a provider route. The available data is not a synthetic pilot dataset. A real prompt would therefore be unsafe and not representative.

## Pilot record status

All five Customer and five Admin pilot cases from Phase 2 remain **NOT RUN**. Exact prompt/response pairs, tool traces, retrieved rows, runtime provider/model, latency, token counts, estimated cost, fallback, and SQL comparison are all unavailable. No accuracy or cost figure is claimed.

Before a pilot, provision an isolated synthetic target and synthetic staff/customer sessions, confirm the provider policy and strict cost ceiling, ensure function usage telemetry cannot write to production, and verify that a failed provider request falls back without exposing private context. Stop if the first request exceeds the approved budget.
