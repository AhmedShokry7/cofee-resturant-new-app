# Phase 3 — Benchmark Results

**Status: LIVE BENCHMARKS NOT RUN.**

| Benchmark | Required cases | Executed | Score | Why |
|---|---:|---:|---:|---|
| Customer AI | 100 | 0 | N/A | No synthetic DB fixture and no live provider request; actual ingredient knowledge is empty for all 75 active products |
| Admin AI | 110 | 0 | N/A | No synthetic orders/history or authenticated staff session; no provider request |

## Actual local tests

- Customer assistant and product snapshot Flutter tests: **248/248 PASS**.
- Admin assistant Flutter tests: **86/86 PASS**.
- Customer and Admin targeted Flutter analysis: **PASS**, no issues.
- Deno Edge tests/checks: **NOT VERIFIED**. `.github/workflows/deno-ai-edge.yml` was added but has not run.
- `git diff --check`: **PASS**.

These unit tests are not the requested intelligence benchmarks. The repository's Admin evaluation corpus contains 200+ unique multilingual cases by its own test definition, but its Deno test was not run and no live scores exist.

## Security evidence

- Direct unauthenticated `admin_assistant_order_metrics` call was denied with `42501 missing permission: orders.read`.
- Customer deployed Edge version 61 does not contain the local `v2:` shared-memory policy. Until the Deno gate passes and the function is deployed, local Phase 0.1 memory fixes are not live.
- No live prompt-injection, branch-scope, provider privacy, preview-confirmation, or account-isolation benchmark was run.
