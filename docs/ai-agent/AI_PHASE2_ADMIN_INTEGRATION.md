# Phase 2 — Admin AI Integration

> **Phase 3 follow-up (2026-12-20):** The exact connected project is now explicitly authorized as the under-construction development target. The Admin Flutter repository already calls `admin-ai-agent`, the checkout contains 52 Agent tool definitions, and the connected database exposes 65 `admin_assistant_*` RPCs. These facts do not prove a successful authenticated Agent call. No synthetic staff JWT or live provider-backed Admin request has been exercised; see `AI_PHASE3_ADMIN_IMPLEMENTATION.md`.

**Status:** no new Admin code or database integration was changed in Phase 2. Existing local paths were checked without calling hosted tools.

## Source and local validation

- The repository defines a code-owned Admin Agent registry and permission-scoped RPC wrappers. Its current inventory document describes 52 tools (35 reads and 17 preview/confirmation writes). This is source documentation, not a count of runtime-verified database tools.
- Existing Admin chat/fallback uses permission-scoped aggregate data, distinguishes unavailable from zero, and withholds customer-specific snapshots from model context. Existing action code has preview/confirmation paths.
- The full local assistant-related Admin Flutter suite passed **86/86** using local fakes/stubs. `flutter analyze lib/features/admin_assistant` reported **no issues**.
- These results do not exercise the hosted Edge Agent, staff JWT authorization, live RPCs, SQL formulas, branch restrictions, provider use, or confirmation execution against Supabase.

## Why no Admin code or data tool was exercised

The connected project is not conclusively development and has no development branches. The Admin route requires a synthetic staff identity with a known permission/branch scope and an approved Edge provider route. No synthetic staff session is available. Invoking an Admin tool could query or write the connected project, so no live Admin chat or Agent request was made.

## Remaining Admin validation

- Seed the fixture from `AI_PHASE2_SYNTHETIC_DATA_DESIGN.md` in an isolated dev target, then compare each read RPC with `AI_PHASE2_GROUND_TRUTH_QUERIES.md`.
- Exercise two staff scopes: one branch-limited role and one role allowed both branches; assert unauthorized branches return permission denied, not zero.
- Test sales, product performance, stock, payment, refund, coupon, loyalty, subscription, and pickup results with explicit periods and branch IDs.
- Test preview, cancellation, stale-state rejection, confirmation, and final readback with fixture records. No consequential business action should be confirmed in a pilot unless that test is specifically authorized.
- Distinguish existing locally tested features from tools backed only by local migrations or source definitions; the latter remain unverified against the connected database.
