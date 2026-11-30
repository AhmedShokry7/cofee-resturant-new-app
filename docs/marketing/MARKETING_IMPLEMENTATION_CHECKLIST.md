# Marketing implementation checklist

Updated: 2026-11-30. Scope: New Coffee admin and Supabase marketing platform. This checklist is a continuing build record; it does not certify production readiness.

## Phase 1 — Foundation
- [x] Replace the shell destination with the Marketing Workspace.
- [x] Add grouped navigation for intelligence, campaigns, growth, automation, content, advertising, channels, and administration.
- [x] Add Arabic/English responsive layouts and campaign builder draft flow.
- [x] Add additive schema for events, providers, workflows, jobs, recovery attempts, and audit records.
- [ ] Finish complete desktop/tablet/narrow visual review in both languages and themes.

## Phase 2 — Data and operations
- [x] First-party marketing event table and client event RPC (purchase is server-only).
- [x] Verified completed-order purchase recorder and dedupe index.
- [x] Existing-cart abandoned view with branch authorization and product snapshots.
- [x] Audience rule persistence and server-side count preview for registration/last-order windows, order metrics, branch/product/category, loyalty, subscription, coupon/cart, inactivity, and consent.
- [ ] Extend the one-rule segment editor to multi-rule AND/OR groups and add RFM membership materialization.
- [x] Campaign draft and bilingual version creation.
- [ ] Extend the customer app to emit consent-aware cart, checkout, preference, deep-link, and notification events.
- [ ] Implement the complete segmentation field/operator matrix and RFM memberships.
- [ ] Add campaign approval/version history audit coverage and full multi-channel campaign orchestration.

## Phase 3 — Content and automation
- [x] Workflow draft persistence and graph validation (one trigger, known nodes, valid edges, no cycles).
- [x] Disabled automation template starter UI.
- [ ] Implement durable worker/cron claim, lock renewal, retry, dead-letter, consent and frequency checks.
- [ ] Build interactive drag/pan/zoom visual workflow editor and run history.
- [ ] Implement server-side scheduling, media storage, rich email design, autosave, and publish recovery.

## Phase 4 — Providers
- [x] Provider catalog/setup states and metadata-only setup wizard.
- [ ] Implement secure OAuth callback/token storage and provider adapters.
- [ ] Implement provider account discovery, refresh, health checks, webhooks, signature verification, and API operations.
- [ ] Owner-supplied platform credentials and approvals are required before live connection testing.

## Phase 5 — Analytics/ads/AI
- [x] First-party event analytics summary with verified order attribution only.
- [ ] Add attribution windows, UTM capture, conversion/funnel/channel/branch retention reports, and advertising metrics ingestion.
- [ ] Build ad drafting/approval/account/budget workflow; activation remains disabled until provider support and explicit approval.
- [ ] Connect existing approved AI architecture to verified catalog/branch/offer data; generated output stays draft.

## Phase 6 — Verification/deployment
- [x] Focused admin/navigation/marketing regression tests passed (see `MARKETING_TEST_RESULTS.md`).
- [ ] Add database integration, RLS/branch isolation, event idempotency, workflow queue, and provider adapter tests.
- [x] Inspect linked remote migration ledger; it resolves to production and does not contain the new migration. Do not apply it there.
- [ ] Confirm the development project link and verify its backup/recovery evidence before applying the forward migration.
- [x] Build current web release bundle after audience editor changes.
- [ ] Capture requested browser screenshots in both locales, themes, and viewport classes; current preview URL remains on Flutter loading screen.
