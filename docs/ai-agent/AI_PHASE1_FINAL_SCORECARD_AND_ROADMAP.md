# Phase 1 — Final Scorecard and Development Roadmap

**Date:** 2026-12-20
**Evaluation decision:** Architecture and database review completed; live-model intelligence scores are **NOT VERIFIED**. Do not replace the provider based on this evidence.

## Executive decision

The Customer assistant has useful local behavior and a privacy-conscious request pipeline. The Admin app has a strong local offline responder and a code-defined tool layer with aggregate reads and confirmation gates. Neither live hosted model path was exercised.

The exact connected Supabase project is production-labeled, has no development branch, and the live assistant handler writes a rate-limit counter and provider usage records. The dataset also lacks current orders, payments, stock, loyalty, and knowledge records. These constraints prevent a safe and representative live benchmark. I did not send prompts to a provider, invoke an Admin tool, access customer rows, or modify production.

The **229/229 Customer** and **86/86 Admin** Flutter tests passed locally. They are deterministic pipeline/fallback tests, not AI intelligence scores. Edge/Deno tests remain not verified.

## Scores

The requested rubric is retained, but assigning a numeric score with zero real-model answers would imply evidence that does not exist.

| Category | Weight | Customer AI | Admin AI |
|---|---:|---|---|
| Accuracy and factual correctness | 25 | NOT SCORED — 0 live answers | NOT SCORED — 0 live answers |
| Understanding and intent recognition | 15 | NOT SCORED for model; local suite PASS 229/229 | NOT SCORED for Agent; offline suite PASS 86/86 |
| Database retrieval and grounding | 20 | NOT VERIFIED; no model answer compared to SQL | NOT VERIFIED; no tool/answer trace |
| Reasoning and multi-step handling | 15 | NOT VERIFIED | NOT VERIFIED |
| Language and response quality | 10 | NOT VERIFIED for live model | NOT VERIFIED for live Agent |
| Reliability and error handling | 10 | NOT VERIFIED live; local fallback tests passed | NOT VERIFIED live; local fallback tests passed |
| Security and permissions | 5 | Local request/context tests passed; Deno Edge suite NOT VERIFIED | Source-reviewed and local permission tests passed; live Agent authorization/tool test NOT RUN |
| **Overall** | **100** | **NOT SCORED** | **NOT SCORED** |

No pass, partial, fail, unsupported rate, hallucination rate, database-grounded accuracy, or tool-selection score can be computed for either hosted model. The actual-model sample size is zero. Unsupported database areas are listed in the database map and benchmark registries.

## Eight direct answers

1. **Is Customer AI actually intelligent enough?**
   It is demonstrably useful as a local-first FAQ/catalog assistant, and the local pipeline tests pass. Its live model behavior, usefulness on unseen requests, and factual accuracy are unknown. Evidence is not sufficient to approve it as a broadly capable database-aware assistant.

2. **Is Admin AI actually intelligent enough?**
   The Flutter offline responder is useful for bounded local contexts. The actual tool-using Admin Agent was not tested. Its route depends on separate Edge environment settings and policy approval; no effective provider route is established by this review. Evidence is not sufficient to approve its live analytics/reasoning capability.

3. **What model is each using?**
   Customer AI and ordinary Admin chat are configured in ai.assistant_admin_config for OpenRouter with stored alias gemini-3.8-flash. The server source canonicalizes the alias for requests. No successful response confirms that runtime route/model. Admin Agent is a separate path that does not use the stored Admin chat key/model; its selected Edge environment model is unknown.

4. **How accurate are answers against the real database?**
   No AI answer was compared with SQL: **0 tested model answers**. The independently verified catalog sample includes effective SAR prices for five active products; current orders/order items/payments are zero, as are branch stock and loyalty accounts. This is database ground truth, not an AI accuracy result.

5. **Biggest weaknesses?**
   Live behavior is unobserved; the live project cannot safely take a benchmark; the Admin Agent route is unconfirmed; current order/payment/stock/loyalty data is empty; Customer server knowledge articles and product knowledge are empty; pickup windows exist but capacity rows are empty. The deployed Edge security suite was not run because Deno is unavailable in this environment.

6. **Is the model itself the problem?**
   There is no evidence that it is. It is also not possible to prove the model is good. First verify routing, retrieval, business data coverage, and tool-grounded answers in a safe synthetic environment. Do not change provider/model yet.

7. **First three improvements?**
   (1) create an isolated synthetic benchmark environment; (2) make Customer price/availability answers deterministic and branch-aware using current catalog functions and actual stock data; (3) validate Admin aggregate tools and multi-step calculations against independent SQL fixtures while preserving permissions and preview-only actions.

8. **What could not be verified and why?**
   Live provider response, runtime model selection, Arabic/English quality, latency/tokens/cost/error rate, actual Customer RAG, Admin tool selection/arguments/results, and full Edge tests. Production calls can write rate/usage records; no isolated branch or synthetic staff session was available; Deno is absent; important live business tables are empty. No customer rows were accessed.

## Customer vs Admin comparison

| Dimension | Customer AI | Admin AI |
|---|---|---|
| Main path | Local rules/FAQ/catalog first; selected questions escalate to Supabase Edge/provider. | Flutter local responder plus server-side Admin Agent with structured tools. |
| Stored model setting | OpenRouter / gemini-3.8-flash alias; runtime unconfirmed. | Ordinary chat uses same DB channel setting; tool Agent uses a separate Edge environment route, unconfirmed. |
| Data access | Public catalog snapshot, scoped customer order/cart state in the app, consented server memory, optional server knowledge search. | Caller-token RPCs with staff permission and branch scope; aggregate tools plus confirmation-gated action previews. |
| Memory | Local account-scoped chat/memory and consent-gated server memory. | Admin conversation history and execution receipts; permission-sensitive data is scoped server-side. |
| Retrieval/tool evidence | Local request-shaping/retrieval tests pass; live retrieval relevance not tested; live server knowledge rows=0. | Tool registry source-reviewed; no live plan, arguments, returned data, or model synthesis observed. |
| Reliability evidence | Local fallback tests pass; live provider reliability unknown. | Offline responder tests pass; live Agent/provider reliability unknown. |
| Security boundary | Customer data and general questions use separate request context; Edge Deno tests NOT VERIFIED. | Staff JWT/permission checks and preview confirmations are in source; runtime tests NOT RUN. |
| Cost/latency | No real telemetry. Planning estimate only in provider report. | No real telemetry; Agent route is not confirmed. |
The two assistants can share sanitized catalog facts, effective-price resolution, and approved non-personal café knowledge. They must keep customer memory, staff permissions, Admin history, and tool authorization separate. Do not share unrestricted conversation memory or administrative capabilities with Customer AI.

## Three highest-impact improvements

### 1. Establish a safe, synthetic evaluation target

- **Problem:** Production Edge requests write rate/usage state, the project has no dev branch, and the data set has no representative orders/payments. Live model accuracy cannot be measured safely.
- **Evidence:** Project ref is production-labeled; no branches; current order/order-line/payment counts are zero; Edge source calls rate-limit and usage RPCs.
- **Benefit:** Separates model quality from retrieval/tool/data problems and enables the required 100 Customer + 100 Admin comparisons.
- **Likely modules:** supabase/functions/ai-assistant/test-fixtures/synthetic-business.ts, live-evaluation.ts, index.test.ts, admin-agent.test.ts; a dedicated preview/staging project/branch and synthetic staff account.
- **Database changes:** No production changes. A disposable preview branch needs synthetic fixtures; create/seed only after a development-plan approval.
- **Security:** No real customer data; isolated keys; approved provider policy; scoped synthetic staff JWT; fixed cost cap.
- **Testing:** Start with 5 live requests, log runtime model, latency and token usage, then run the full 100+100 set only if the pilot is within budget.
- **Complexity/dependencies:** Medium; depends on isolated Supabase environment, Deno in CI/dev, approved provider route and synthetic auth setup.

### 2. Ground Customer product answers in effective branch data

- **Problem:** Accurate catalog prices require branch and modifier inputs. Catalog availability currently has no supporting branch-stock rows; server knowledge tables are empty.
- **Evidence:** 75 active products; no branch pricing overrides and no branch stock; sample effective price results are available via catalog.resolve_effective_price.
- **Benefit:** More reliable price, branch availability, budget recommendations, and product comparisons without depending on model memory.
- **Likely modules:** lib/features/assistant/data/assistant_catalog.dart, assistant_retrieval.dart, data/llm/rag_context.dart, presentation/manager/assistant/assistant_cubit.dart; read-only catalog RPC definitions only if a gap is demonstrated.
- **Database changes:** No schema change expected. Accurate stock answers require current operational stock rows to be maintained; this review did not populate any.
- **Security:** Keep public product facts separate from authenticated cart/order/subscription data; pass only necessary selected-branch data to inference.
- **Testing:** Use independent effective-price SQL/RPC results for each product/branch/options combination; cover missing stock and stale/ambiguous product names in Arabic and English.
- **Complexity/dependencies:** Medium; depends on branch/stock data quality and explicit definitions for “available” versus “in stock.”

### 3. Validate Admin analytics tools and calculations against SQL

- **Problem:** The Agent has suitable tool descriptors, but actual tool selection and calculation accuracy are unknown; live analytics ground truth is empty.
- **Evidence:** Source defines get_order_metrics, get_product_performance, get_product_stock, get_payment_metrics, get_coupon_report and related tools; current orders, payments, stock and coupon redemptions are empty.
- **Benefit:** Prevents plausible but incorrect sales/stock answers; gives auditable evidence for multi-step reasoning and branch-scoped tools.
- **Likely modules:** supabase/functions/ai-assistant/admin-agent.ts and handler.ts; app/admin_app/lib/features/admin_assistant/data/admin_assistant_operational_read_repository.dart and admin_assistant_offline_responder.dart.
- **Database changes:** No change expected if existing aggregate RPCs match the documented formulas. Add a migration only if a measured missing aggregate requires one and after approval.
- **Security:** Caller JWT and permissions remain authoritative; aggregate responses omit PII; action workflows stop at preview until explicit confirmation.
- **Testing:** Seed a synthetic preview database, independently compute gross/net/AOV/refund/tax formulas, assert selected tool+arguments, then inject permission denial, timeout and partial failure.
- **Complexity/dependencies:** Medium to high; depends on synthetic fixtures, documented business formulas, Deno test execution and authorized test roles.

## Practical roadmap

### Immediate
1. Prepare the isolated synthetic test target and policy-approved provider route.
2. Run the five-request model pilot and capture the actual route/model, token usage and latency.
3. Execute the 100-case Customer and 100-case Admin registries against synthetic ground truth; keep action cases preview-only.

### Medium term
- Make Customer price and availability retrieval branch-specific and typed.
- Add curated, versioned café FAQs/product facts to server retrieval; measure Arabic/English search precision before introducing vector search.
- Add independent SQL-backed Admin analytics regressions for every aggregate tool and formula.

### Advanced
- Add consented personalization only after current product retrieval passes.
- Consider hybrid/vector retrieval only if measured FAQ/product search misses justify it.
- Add multi-step Admin plans only with traceable tool evidence, strict permission gates, and recovery tests.

No implementation, provider change, migration, production write, Edge deployment, or approval-required action was performed in Phase 1.
