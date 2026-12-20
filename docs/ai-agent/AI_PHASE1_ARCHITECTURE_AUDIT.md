# Phase 1 — AI Architecture Audit

**Date:** 2026-12-20
**Scope:** Customer AI and Admin AI source/runtime configuration, with read-only inspection of the connected Supabase project. No code behavior, database state, provider configuration, or Edge Functions were changed.

## Environment boundary

The connected Supabase project is **cofee-resturant-new-app**, ref **webzzasosevzymftgszn**, PostgreSQL 17.11, status **ACTIVE_HEALTHY**. The repo config names the same ref and describes it as production; current project metadata and later delivery records also label the main project PRODUCTION. No development branches exist. Some older project documents call this shared project TEST, so I treated it as production and limited database reads to schema metadata, counts, public catalog facts, and provider-configuration booleans. I did not read customer rows or invoke either live assistant.

## Customer AI flow

| Layer | Implementation | Evidence and limits |
|---|---|---|
| UI and wiring | lib/features/assistant/presentation/views/assistant_page.dart builds the customer Cubit with SupabaseLlmClient, local catalog/order repositories, server memory, and retrieval. | The Supabase LLM client timeout is 35 seconds at the page call site. |
| Intent and local answer | AssistantCubit.sendMessage first builds a local answer from AssistantEngine, the local catalog snapshot, orders/cart state, and scoped memory. Model escalation is selective; a local answer remains the fallback. | This is a hybrid local-first assistant, not a model call for every turn. Existing local coverage is substantial, but it is not evidence of live model quality. |
| Request construction | _answerWithModel, _promptHistory, and rag_context.dart build a bounded prompt from the current question, a short safe follow-up history, relevant public catalog/context, and only the data required by the request type. | The local suite verifies general questions omit order/cart state, names/order text are removed from history, and selected product context is bounded. |
| Edge API | SupabaseLlmClient calls the ai-assistant Edge Function. It has one bounded retry for timeout/5xx; 429 and rejected requests are not retried. | Edge provider request timeout is 30 seconds. The client has rate-limit and missing-provider cooldowns. |
| Provider/config | The database channel config currently selects OpenRouter and the stored model alias gemini-3.8-flash for both Customer and ordinary Admin chat, with each channel’s Vault key flag enabled. The server canonicalizes the short Gemini alias to google/gemini-3.8-flash where it builds the OpenRouter request. | Configuration and secret-presence booleans are verified; successful calls and actual runtime route are not. The usage and request-history tables are empty. |
| Retrieval and memory | Product context comes from the app catalog snapshot. Signed-in retrieval calls assistant_search_knowledge with the question, branch, and locale. Local memory/conversations use account-scoped storage; server memory requires sign-in/consent. | Live article/product knowledge tables contain zero rows. Retrieval quality against a live user session was not tested. |

Important source files: assistant_page.dart, assistant_cubit.dart, assistant_retrieval.dart, rag_context.dart, supabase_llm_client.dart, and supabase/functions/ai-assistant/handler.ts.

## Admin AI flow

| Layer | Implementation | Evidence and limits |
|---|---|---|
| UI/state | AdminAssistantCubit.send bounds prompt length and recent history, blocks overlapping sends, and can fall back to a local responder. | The UI history is bounded; local tests exercise the offline responder and history behavior. |
| Request | AdminAssistantRepository checks the signed-in admin session and invokes admin-ai-agent with assistantMode=admin_agent, learn:false, personal:true; client timeout is 115 seconds. | No authorized synthetic admin session was available for a real request. |
| Authentication | admin-ai-agent requires JWT (verify_jwt=true in project config); the shared handler checks staff identity and forwards the caller token to database RPCs. | Source-reviewed only. No live tool call was made. |
| Agent and tools | admin-agent.ts defines read/search/aggregate tools and confirmation-gated prepare_* actions. Examples include get_order_metrics, get_product_performance, get_product_stock, get_payment_metrics, and get_branch_pickup_schedule. Tool execution is permission- and branch-scoped server-side. | The model may plan up to 5 iterations and 6 tool calls, with a 60-second inference budget and 8-second tool timeout. The registry and safety boundaries were source-reviewed, not exercised against the live agent. |
| Provider route | Admin Agent does not use the DB admin_* provider key/model path. It uses Edge environment providers, requires the free-only gate and approved business-data policy route, and records usage after inference. | The DB policy-acknowledgement table has zero rows; Edge environment provider selection was not exposed for verification. Therefore no effective Admin Agent model is confirmed. |
| Local fallback | The Flutter offline responder can answer bounded, permission-filtered local context and explain unavailable figures. | Passing offline tests validate this fallback only, not the model/tool agent. |

The active Edge metadata reports ai-assistant version 61 with verify_jwt=false at the platform entry point (the handler performs its own request/auth checks) and admin-ai-agent version 40 with verify_jwt=true. This is deployment metadata, not a live inference test.

## Provider and fallback behavior

For Customer AI and ordinary Admin chat, the stored database channel is OpenRouter / gemini-3.8-flash and the selected channel-key flags are true. The Vault check returned only customer_key_present=true and admin_key_present=true; no value was read or reported.

When no channel-specific DB key is selected, source constructs environment provider candidates in Groq, Gemini, then OpenRouter order, subject to configured keys and route gates. The configured DB channel currently selects one provider entry, so that environment fallback list does not prove which provider has served a real request. Admin Agent has a separate zero-cost/tool route policy and cannot borrow the stored Admin chat key.

## Local tests actually run

| Suite | Result | What it establishes |
|---|---:|---|
| All test/assistant*_test.dart files | **PASS — 229/229** | Customer local intent/fallback, UI, request construction, context minimization, storage scoping, retrieval/client behavior under test doubles. |
| All app/admin_app/test/*assistant*_test.dart files | **PASS — 86/86** | Offline understanding/grounded fallback, aggregate sanitization, permission gates, action parsing, and UI/report components under local fakes/stubs. |
| Edge/Deno tests | **NOT VERIFIED** | Deno remains unavailable in the current Windows Codex environment per CUSTOMER_AI_PHASE0_2_EDGE_SECURITY_TEST_EXECUTION_2026-12-20.md; Phase 1 did not install another runtime or revisit that setup. |
| Live model, live retrieval, Admin Agent tool call | **NOT RUN** | These routes can increment production rate-limit counters and provider-usage records, and would send prompts to a hosted provider. |

## Architecture conclusions

1. Customer AI has a useful local-first fallback and bounded, privacy-aware context construction. Its live model contribution is unmeasured.
2. Admin AI has a meaningful tool layer with read-only aggregates and preview/confirmation gates. The deployed Agent path and provider route are unmeasured; its local Flutter fallback is not equivalent to that Agent.
3. Current source and database show enough public catalog data for grounded catalog tests, but no order/payment/stock/loyalty rows for realistic analytics accuracy testing.
4. The current evidence does not isolate a model-quality problem. Missing live route verification, empty business datasets, and absent AI knowledge articles are larger known evaluation constraints.

See the database facts and data limits in AI_PHASE1_DATABASE_KNOWLEDGE_MAP.md, benchmark registries in the two benchmark reports, and the decision/roadmap in AI_PHASE1_FINAL_SCORECARD_AND_ROADMAP.md.
