# AI Agent capability assessment

**Evidence date:** 2026-12-30. This report separates deployed behavior,
local-only behavior, and claims that remain unverified.

## Current deployed state

- Zurich project `rvmrcmxktkfjaknohopv` has `ai-assistant` v16,
  `admin-ai-agent` v16, and `admin-ai-agent-worker` v3. The narrow deploy
  verified project identity and access and touched only the two v16 functions.
- Migration `20261230205000_admin_ai_agent_result_terminal_state` is applied
  and ledger-verified. A task remains `running` until its server-owned result
  checkpoint succeeds, preventing a completed-step task from appearing
  finished before its result is readable.
- External model calls remain optional and were not used in the live checks.

## Capability matrix

| Capability | Customer assistant | Admin assistant | Evidence and limits |
|---|---|---|---|
| Language and intent | Local Arabic, Egyptian Arabic, Saudi Arabic, and English intent routing | Same four local evaluation lanes | 160/160 local intent classifications per app (40 per language lane). This is not answer accuracy. |
| Context | Current conversation, app state, live catalogue context, and the customer’s own order context in supported paths | Saved staff conversation, date-range follow-ups, and reviewed task plans | Live Customer catalogue/recommendation smoke checks were observed earlier. A contextual Admin date-range follow-up was answered live. |
| Keyless business reads | App-local catalogue and product recommendations; supported customer/order paths | Durable order, product-performance, and payment aggregate reads | Authenticated Admin reads completed and persisted without model-provider calls. Inventory read was denied for the test staff role and returned a persisted blocked task with no data. Other domains are not live-verified here. |
| Multi-step execution | No live Customer durable-worker workflow established | Reviewed read-only plans can run as durable tasks with delegated staff and branch scope | A two-step Admin read completed in the earlier live set; the latest post-deploy order read completed with one step. No write or payment action was performed. |
| Background and recovery | Customer task code exists, but live worker recovery was not verified | Immediate dispatch plus the one-minute cron worker; live cancellation was previously verified | 23/23 sampled worker invocations returned HTTP 200. A forced live crash/restart recovery was not performed. |
| Memory | Local conversation behavior; server memory requires the account’s consent setting | Staff conversation persistence and recall; no verified semantic memory | Customer test-account memory consent is off and was not changed. Admin conversation recall was verified, which does not prove long-term semantic memory. |
| Learning | Explicit, high-confidence read-only corrections can teach local intent behavior when memory consent is on | Governed examples and operational feedback are advisory/model-path dependent | Customer correction behavior has local tests only. No independent held-out learning gain has been measured. |

The Customer Edge `customer_agent` route still requires an approved free
provider. Without one it fails closed. The Customer Flutter assistant remains
useful through its deterministic, local-first paths; it does not provide the
same durable autonomous business worker as Admin. Neither app uses on-device
LLM inference.

## Accuracy, latency, and provider use

- Broad factual answer accuracy, hallucination rate, and learning effectiveness
  are **not measured**. The 320-case local suite measures intent selection only.
- One post-deployment authenticated Admin order request returned HTTP 202 in
  **6.0 s** at the client boundary. Its saved task measured 4.285 s dispatch
  delay, 1.344 s worker execution, and 5.919 s total from task creation. This
  is one synthetic read-only sample; the 1–3 s response target is not met.
- A 20-minute Edge log sample contained 4 Admin-agent invocations (1 HTTP 200,
  3 HTTP 202), with function execution p50/p95 **4.712/9.512 s**. This measures
  Edge invocation lifetime, not just the client-visible response. The worker
  sample contained 23/23 HTTP 200 calls, runtime p50/p95 **209/6,188 ms**;
  most were short idle heartbeats, so this is not a business-task latency
  benchmark.
- Across the earlier five-request live sample, client response p50/p95 was
  **3.477/7.665 s**, and durable response-to-result p50/p95 was
  **2.229/3.534 s**. Samples are small and mix warm/cold starts.
- Observed live assistant workflows made zero external model calls. No paid
  model or unrestricted billing path was enabled.

## Verification and installable builds

- Current focused Edge tests: 228 passed; `deno check` passed for the handler,
  Admin agent, worker adapter, and worker entrypoint. The PGlite migration,
  result-state contract, and rollback rehearsal passed locally; this is not a
  production database replay.
- Latest recorded full Flutter suites: Customer 2,152 passed / 45 skipped;
  Admin 1,997 passed / 5 skipped. The skips are environment-dependent.
- Updated Android debug APKs built and were installed and launched on the
  Android 17 emulator. They are manual-test builds, not releases:
  - Customer: `build/app/outputs/flutter-apk/app-debug.apk` — 218,778,364 bytes
  - Admin: `app/admin_app/build/app/outputs/flutter-apk/app-debug.apk` — 252,262,679 bytes
- Both builds emitted a non-blocking `flutter_image_compress_common` Kotlin
  Gradle Plugin compatibility warning. Emulator app launch was verified;
  authenticated UI sign-in and screen-by-screen acceptance were not performed.

## Remaining work

1. Obtain the Customer test account owner’s consent in app settings before
   verifying server memory creation, retrieval, correction, and deletion.
2. Measure factual answer accuracy and hallucinations on independent held-out
   questions; measure correction learning separately from intent routing.
3. Reduce and remeasure Admin request latency; current simple-query sample is
   above target.
4. Force a safe live worker recovery/restart test and verify idempotent result
   persistence.
5. Live-verify more authorized Admin domains. Do not treat the inventory
   permission denial as a successful inventory data read.
6. Sign in to both installed test apps and finish authenticated UI-level
   acceptance. The current evidence does not establish that final step.
