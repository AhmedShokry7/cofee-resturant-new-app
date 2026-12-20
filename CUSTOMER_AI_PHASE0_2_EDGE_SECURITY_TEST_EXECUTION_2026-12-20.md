# Customer AI — Phase 0.2 Edge Security Test Execution

**Date:** 2026-12-20  
**Purpose:** Execute the unverified Phase 0.1 Edge security tests without functional changes.

## Environment result

**Deno availability check: PASS — Deno is absent from the current Codex execution environment.**

- Codex command execution is PowerShell 7.7 on Windows (`SHOKRY`, Windows 10.0.26300), at `D:\final app\new_cofee`; it is not running under WSL.
- The PowerShell profile was loaded. `Get-Command deno -All` and `where.exe deno` returned no executable; `deno --version` could not run.
- Current and persistent user PATH contain `D:\final app\new_cofee\.tmp\deno\bin` and `%LOCALAPPDATA%\Temp\codex-deno-run\bin`; both directories are absent. Machine PATH has no Deno entry.
- Common user, Program Files, and WinGet locations contained no `deno.exe`. `winget list --id DenoLand.Deno --exact` reported no installed package.
- `wsl.exe --list --quiet` reported that WSL is not installed.

This checks the same Windows host and user PATH visible to this Codex process. No alternate connected Terminal or WSL environment with Deno was available to invoke. No install or system setting was changed.

## Edge test status

| Check | Result | Evidence |
| --- | --- | --- |
| Shop data label forgery | **NOT VERIFIED** | Negative case exists in `index.test.ts:2124-2154`; runtime unavailable. |
| Names, phone numbers, and addresses | **NOT VERIFIED** | Negative answer cases exist in `index.test.ts:2039-2069`; runtime unavailable. |
| Order identifiers and changing order context | **NOT VERIFIED** | Negative cases exist in `index.test.ts:2000-2037,2039-2069`; runtime unavailable. |
| Variable prices | **NOT VERIFIED** | Negative answer cases exist in `index.test.ts:2039-2069`; runtime unavailable. |
| Caller `questionKey` tampering | **NOT VERIFIED** | Server-derived v2 key assertions exist in `index.test.ts:1931-1976`; runtime unavailable. |
| `learn=true` on ineligible context | **NOT VERIFIED** | Dynamic/private context cases exist in `index.test.ts:2000-2037`; runtime unavailable. |
| v2 exact recall and legacy answer isolation | **NOT VERIFIED** | Tests exist in `index.test.ts:1884-1929,2071-2122`; runtime unavailable. |
| Arabic question normalization | **NOT VERIFIED** | Distinct Arabic letter-form test exists in `index.test.ts:1978-1998`; runtime unavailable. |
| Admin AI isolation | **NOT VERIFIED** | `admin_chat` negative-learning test exists in `index.test.ts:1761-1850`; runtime unavailable. Source gate at `handler.ts:2844-2855` explicitly excludes admin modes from customer shared learning. |
| Deno typecheck | **NOT VERIFIED** | Could not run without a Deno executable. |

The Deno test file injects an in-memory RPC/provider dependency in its shared fixture (`index.test.ts:564-627`). Its RPC transport test also replaces `globalThis.fetch` and uses loopback-only request data (`index.test.ts:48-103`). The Admin test uses injected dependencies. These are source observations, not executed evidence.

## Commands not run

```powershell
deno test --config supabase/functions/deno.json --allow-env supabase/functions/ai-assistant/index.test.ts
deno check --config supabase/functions/deno.json supabase/functions/ai-assistant/handler.ts supabase/functions/ai-assistant/index.test.ts
```

No Deno version can be reported because the executable is unavailable. The project config freezes `deno.lock` but does not pin a runtime version.

## Regression evidence and scope

- The final Phase 0.1 workspace run passed the Customer AI Flutter batch: **229/229 tests**. No functional file changed in Phase 0.2, so this batch was not rerun.
- The Phase 0.1 targeted Flutter analysis passed with **No issues found**. The full-project analysis had 91 project-wide diagnostics; it is not evidence against the Deno runtime.
- `git diff --check` was run in Phase 0.2 and found no whitespace errors; Git printed only line-ending conversion notices.
- No source/test behavior was changed in Phase 0.2. No SQL, migration, live Supabase data, real AI provider, or deployment was used.

## Decision

The Edge security suite and Edge typecheck remain **NOT VERIFIED**. Phase 0.2 cannot close the security review until the two commands above pass in a connected approved environment that has Deno and no live Supabase/provider credentials.
