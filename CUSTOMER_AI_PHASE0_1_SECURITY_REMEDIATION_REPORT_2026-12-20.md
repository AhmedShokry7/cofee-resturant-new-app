# Customer AI — Phase 0.1 Security Remediation Report

**Date:** 2026-12-20  
**Scope:** Customer AI race protection, model request history minimization, and shared learned-answer eligibility.

## Decision

The Flutter-side regressions are fixed and the complete Customer AI Flutter test batch passes. The Edge Function changes and negative tests are present, but **Deno is unavailable in this environment**, so those tests and the Edge typecheck were not run. Phase 0.1 is therefore **not ready for final security sign-off**.

No SQL, migration, Supabase project, live customer data, live AI provider, or Edge deployment was used. Existing unrelated working-tree changes were preserved.

## Results

| Area | Result | Evidence | Tests |
| --- | --- | --- | --- |
| Account-scoped memory and async races | **PASS (local Flutter paths)** | `assistant_cubit.dart:212-345,396-412,541-609,846-949` captures a revision, UID scope, and scoped stores; stale continuations are rejected before publishing or starting follow-on writes. `assistant_memory_cubit.dart:62-135,137-210,266-283` clears state on identity changes and fences late loads and queued mutations. | Full Customer AI Flutter batch: **229/229 passed**, including account A→B, logout with a pending model reply, A→B→A, simultaneous account cubits, delayed memory load, and logout during consent mutation. |
| Model history and actual request payload | **PASS (captured Flutter payload)** | `assistant_cubit.dart:1192-1241` sends no transcript history by default; a clear product follow-up may include only the public catalogue product name. The request transport in `supabase_llm_client.dart:8-115` is injectable for tests. | `assistant_learning_test.dart` verifies name, previous order, previous cart, and long mixed history do not enter the prompt; it captures the actual `ai-assistant` request body and verifies old name/order text is absent. **229/229 passed.** |
| Shared learned-answer eligibility and recall | **NOT VERIFIED** | `handler.ts:603-737,2838-2888,3700-3712` derives a versioned key from the actual final user message, requires one isolated user message and an allowlisted stable coffee-education question, ignores caller `questionKey`, rejects unsafe answers, and uses exact-only v2 recall. | Negative Deno cases were added for forged labels, names, phone formats, order IDs, prices, addresses, legacy answers, and Arabic normalization, but were **not executed**. |
| Edge Function runtime | **NOT VERIFIED** | `Get-Command deno` and `where.exe deno` found no executable. The two Deno-named entries in `PATH` point to missing directories. `supabase/functions/deno.json` pins a frozen lockfile but does not declare a Deno runtime version. | `deno test` and `deno check` were not run. |
| Flutter analysis | **PASS (Customer AI targets)** | Targeted analysis covered `lib/features/assistant` and all `test/assistant*_test.dart` files. | `flutter analyze --no-pub lib/features/assistant <assistant test paths>`: **No issues found** (77.4s). Full-project `flutter analyze --no-pub` completed with **91 project-wide diagnostics** and exit code 1; the assistant-targeted run was clean. |
| Formatting and diff hygiene | **PASS** | Dart formatter reported no changes. | `dart format` on six modified Customer AI Dart files: **0 changed**. `git diff --check`: no whitespace errors (Git emitted existing LF/CRLF conversion notices). |

## Root causes and remediation

### 1. Account-scope race

The previous send path resumed after an `await` and used mutable Cubit fields that could already point at another account. A late model reply could therefore continue under the new in-memory scope.

Each operation now captures an immutable lease containing the scope revision, UID namespace, and storage objects. Scope and turn checks run after awaits and before writes or state emissions. Account changes clear active state, increment the revision, and load only the new namespace. Local stores remain bound to the captured UID/Guest key, so a stale continuation cannot redirect a write to another account.

**Limit:** a local or server write that was already submitted while its lease was valid cannot be recalled after submission. The tests prove that late network/model responses do not initiate subsequent writes and that completed scoped local writes do not cross into another namespace. Live server RLS behavior was not exercised.

### 2. Transcript leakage to the model

The previous request builder copied earlier user and assistant messages into every model call, including names and old order/cart questions.

Local display history is now separate from model history. General questions send no prior transcript. A recognized follow-up may include a product name re-read from the public catalogue; prior raw messages, order details, and cart text are excluded. A test transport captures the final Edge request body rather than checking intent classification alone.

### 3. Shared learned-answer bypass

The previous server policy treated a client-provided `Shop data (...)` label as evidence that context was safe and accepted a caller-selected question key.

The Edge handler now ignores `questionKey`, accepts shared recall/write only for one isolated user question in a narrow public coffee-education allowlist, and derives a `v2:` key on the server. It checks recalled and generated answers using layered contact, identifier, dynamic-fact, name-label, and address checks. Exact-only recall avoids fuzzy matches from the older policy generation. Caller labels and `learn=true` cannot make an ineligible question eligible.

**Residual risks:** the answer checks are heuristics and cannot prove detection of every possible personal name or unsupported claim. The current learned-answer schema has no expiry/version column; SQL changes were out of scope, so v2 policy isolation replaces old fuzzy answers but does not provide a time-based TTL. These behaviors need the added Deno tests to run before sign-off.

## Edge test command for CI or an approved Deno environment

Use an environment with Deno available and no Supabase or AI-provider secrets. The tests use stubs and should not be given access to live services:

```powershell
deno test --config supabase/functions/deno.json --allow-env supabase/functions/ai-assistant/index.test.ts
deno check --config supabase/functions/deno.json supabase/functions/ai-assistant/handler.ts supabase/functions/ai-assistant/index.test.ts
```

No Deno installation or system setting was changed for this run.

## Compatibility and scope

- The local Customer AI fallback remains in place; the Flutter regression batch, including cart authorization and memory consent coverage, passes.
- The shared Edge handler explicitly excludes `admin_chat` and `admin_agent` from customer shared learning. No Admin AI application source was changed by this remediation. Full Edge/Admin compatibility remains unverified until Deno checks run.
- Catalog and price sources were not modified by this remediation. No database or RLS claim is made beyond source inspection.
- The working tree already contained broad changes outside Customer AI, including Admin HR, checkout, bundles, and migrations. They were not removed, replaced, or included in the remediation report as changes made here.

## Required before Phase 1

1. Run the two Deno commands above in CI or an approved development environment and retain their results.
2. Review any Deno failures and re-run the Customer AI Flutter batch if Edge changes are adjusted.
3. Reassess answer expiry and stronger name/claim validation in a separately authorized schema or policy change if required; this remediation did not alter SQL.

There is no deployment, migration, or external approval action in this report.
