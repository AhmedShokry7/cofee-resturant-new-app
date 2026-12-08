# Differential Security Review — Assistant Memory Failure Handling

**Review date:** 2026-12-08  
**Scope:** Uncommitted assistant server-memory failure semantics, memory settings Cubit/page, and chat memory loading.  
**Baseline:** Store behavior introduced in `c382bdea` (2026-11-07); current checkout has additional uncommitted app changes.  
**Risk:** Medium. The changes touch customer privacy controls and authenticated RPCs.  
**Recommendation:** Approve within the reviewed local scope; no confirmed vulnerability found. Hosted Supabase behavior remains unverified.

## Severity summary

| Severity | Confirmed findings |
| --- | ---: |
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 0 |

## What changed

The store now propagates failures from signed-in consent reads, consent writes, single-memory deletion, and erase-all. Optional `remember`, `recall`, conversation logging, and feedback retain best-effort behavior where applicable. The memory settings Cubit serializes mutations, preserves confirmed rows/choices after failures, and shows generic retry feedback. Chat catches consent/read failures and fails closed with memory disabled and no server-derived items. The review page exposes retry for failed initial loads and only reports erase success after the RPC completes.

The store's prior blanket `_call`/`_ignore` behavior dates to `c382bdea`. This change narrows fail-open behavior instead of removing the database ownership boundary. Migration 230 still checks `auth.uid()` (or service role) against the requested customer for every memory RPC; the local runtime SQL contract now covers consent gating, cross-account recall/deletion denial, consent revocation, and account-scoped erasure. The PostgREST default request timeout is unset, so customer privacy RPCs now set a 20-second per-attempt abort and disable automatic retries. Consent writes, delete-one, and erase-all are idempotent RPCs; the Cubit's ordered mutation queue remains blocked until the abort/failure is delivered. The timeout is reported as an unresolved request outcome and never as success.

## Trust boundaries and caller reach

- Consent is read in chat initialization and by the customer memory review flow. Consent writes are reached from the assistant and memory settings flows.
- Forget and erase are reached only from the customer's memory review/settings controls.
- All calls use the authenticated user's Supabase client; customer identity is not accepted from these Dart call paths.
- Chat's catch path keeps local responses available but clears remote memories and defaults consent off. The review page distinguishes a failed consent load from a confirmed empty/disabled result.
- No UI redesign, remote RPC call, hosted migration, provider call, or production-data operation was performed by this review.

## Adversarial checks

1. **RPC outage during opt-out:** the write failure is surfaced and the existing confirmed toggle/memory list stays visible with a generic error; the app does not claim deletion succeeded.
2. **RPC outage during delete-one or erase-all:** the row/list remains and no deletion success message is shown.
3. **Consent lookup outage in chat:** catch path sets default-off consent and an empty remote memory list; it does not supply stale or cross-account memories to the model path.
4. **Cross-customer RPC attempt:** migration 230's ownership predicate rejects cross-customer writes/deletes and returns no cross-account recall rows; the rollback-only runtime contract exercises this as the actual `authenticated` database role.
5. **Privilege boundary:** the contract confirms authenticated cannot directly access `ai.customer_memory` and anon cannot execute the consent-read or memory RPCs.
6. **Optional learning write failure:** best-effort behavior remains for personalization and does not block the already available response.

No concrete exploit path was identified in the reviewed source. A provider outage can still make the privacy settings unavailable until retry; the current state is explicit and does not falsely confirm the request.

## Coverage and limits

- Provider-backed failure-injection and privacy transport tests: **2/2**, including a stalled RPC that is aborted at the injected short deadline.
- Full assistant subsystem batch: **205/205 across 25 files**.
- Scoped Dart analysis of the store, both Cubits, page, and privacy tests: no issues. Formatting and scoped `git diff --check` pass.
- Database runtime: isolated PostgreSQL full replay passed 457 migrations, 35 schema assertions, 30 SQL behavior contracts, 2 multi-session concurrency checks, zero failures. The assistant contract invokes RPCs as `authenticated` and separately verifies no direct access to `ai.customer_memory` and anon denial of the consent-read and memory RPCs. Transcript: `.tmp/db-replay-assistant-anon-complete-20261208/replay-report.txt`, SHA-256 `FB5F5FBC7E0AAF23CA44978A93F4B213D4043B44A33F93A53B0C83A0DF8E28A6`.
- Scoped Dart analysis and formatting were recorded clean for changed assistant files.
- These checks do not establish current hosted RPC grants/policies, service-role JWT validation, network outage behavior on device, or remote migration state. Do not infer hosted authorization from local synthetic results.
