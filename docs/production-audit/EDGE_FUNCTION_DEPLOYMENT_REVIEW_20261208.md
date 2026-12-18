# Edge Function Comparison and Deployment Review — 2026-12-08

Project: `webzzasosevzymftgszn` (existing production project). Status: the owner-approved exact 13-function batch was deployed and verified; final results are recorded at the end of this review.

## Inventory result

The authenticated remote inventory contains 17 active functions. The local tree contains 27 function directories including `_shared` (26 deployable directories). Remote source recovery is preserved under ignored `.tmp/verified-recovery-20261208-113203/function-source/`; the pre-deployment list and source checksums remain alongside the backup artifacts.

| Classification | Functions | Decision |
|---|---|---|
| Local-only, app-required | `catalog-search`, `process-account-deletion` | Include in approval batch. Customer catalog invokes the first; Admin deletion-request flow invokes the second. |
| Local-only, test/legacy/unreferenced | `moyasar-checkout-refunding-guard`, `moyasar-setup-test-webhook`, `tap-create-charge`, `tap-delete-card`, `tap-refund`, `tap-tokenize-card`, `tap-verify-charge`, `tap-webhook` | Exclude. No active Customer/Admin call sites found; Tap is not the configured payment integration. Do not deploy test helpers. |
| Remote and local source differs | `ai-assistant`, `invoice-documents`, `moyasar-charge-saved-card`, `moyasar-prepare-payment`, `moyasar-refund-order`, `moyasar-verify-payment`, `moyasar-webhook`, `rate-limit`, `send-email`, `send-push`, `send-sms` | Include in approval batch after the exact local source/secret review below. |
| Remote and local source identical | `admin-ai-agent`, `moyasar-delete-card`, `moyasar-save-card`, `moyasar-token-callback` | Exclude; preserve deployed behavior. |
| Test harnesses present both places | `phase13-test-checkout`, `phase13-test-payment` | Exclude from production deployment. |

The remote JWT configuration at inventory time was: `moyasar-token-callback=false`, `ai-assistant=false`, `moyasar-charge-saved-card=true`, `phase13-test-checkout=true`, `send-push=false`, `admin-ai-agent=true`, `moyasar-refund-order=true`, `rate-limit=true`, `phase13-test-payment=true`, `send-email=false`, `moyasar-delete-card=true`, `moyasar-verify-payment=true`, `send-sms=false`, `moyasar-save-card=true`, `moyasar-prepare-payment=true`, `moyasar-webhook=false`, `invoice-documents=true`. `supabase/config.toml` now explicitly matches relevant current settings, including `send-push=false`, `rate-limit=true`, and `process-account-deletion=true`; `catalog-search=false` is intentional because the handler independently verifies bearer identities and supports bounded guest requests.

## Backend contracts and controls

- `catalog-search` verifies authenticated users through Supabase Auth; guests are bounded and rate-limited. Its service-role requests call existing `increment_catalog_search_rate_limit` and `search_products`; live catalog checks confirmed both RPCs exist and are executable by service role. It does not trust caller-supplied user identity. `verify_jwt=false` is required for guest requests; the handler checks bearer credentials itself.
- `process-account-deletion` requires a valid Auth bearer, strict UUID request, and successful `admin_claim_account_deletion` before any service-role data or Auth deletion. `service_finish_account_deletion` is service-role only. `admin_claim_account_deletion` is authenticated and checks `admin.staff.write`; the deployment preflight must re-check actual ACLs, pinned search paths, and the claim RPC body. `verify_jwt=true` is configured as defense in depth. Never call this endpoint in verification; tests inject local fakes and synthetic UUIDs.
- Payment functions retain JWT requirements as listed above and use existing Moyasar secrets. No real payment/refund provider call was made. Verify webhook signing and idempotency against the deployed contract before activation.
- Email/push/SMS handlers use configured provider secrets and internal webhook secrets as applicable. Secret names were inspected only; secret values were not output. `FOURJAWALY_*` secrets are absent, so `send-sms` must retain its default Infobip path and must not be configured to 4Jawaly in this batch.
- `_shared` dependency source changed for `assistant-guard.ts`, `brevo.ts`, `fcm.ts`, `infobip.ts`, and `resend.ts`; unchanged helpers include `moyasar.ts` and `storage_url.ts`. `fourjawaly.ts` is local-only and unused by the configured provider; keep it out of deployment until credentials and an explicit provider decision exist.
- Supabase Edge Functions should receive secrets through project secrets configuration; the current deployment batch must not reset or print values. Compare only required secret *names* before deployment. If required names are missing, stop that function instead of deploying a broken handler.

## Focused implementation and tests

`process-account-deletion` was split into dependency-injected `handler.ts` and minimal `index.ts` wiring so tests cannot instantiate a live Auth client. Tests prove unauthenticated, malformed, and denied claims never reach sign-out/delete; the authorized synthetic path checks operation order. The deletion spy is an in-memory fake and no account endpoint was called.

Command results: `deno test supabase/functions/process-account-deletion/index.test.ts supabase/functions/catalog-search/index.test.ts` — 14 passed, 0 failed. `deno check` for both function entrypoints passed. No hosted calls, account deletion, payments, refunds, notifications, or provider actions occurred.

## Exact batch presented for approval

Deploy these 13 function directories together, with source from the current reviewed checkout and the matching `supabase/config.toml` settings:

1. `catalog-search` — new required Customer function, `verify_jwt=false` with handler-level identity verification.
2. `process-account-deletion` — new required Admin function, `verify_jwt=true`; no live deletion test.
3. `ai-assistant` — update.
4. `invoice-documents` — update.
5. `moyasar-charge-saved-card` — update.
6. `moyasar-prepare-payment` — update.
7. `moyasar-refund-order` — update.
8. `moyasar-verify-payment` — update.
9. `moyasar-webhook` — update.
10. `rate-limit` — update, `verify_jwt=true`.
11. `send-email` — update, `verify_jwt=false` with handler-level secret/auth checks.
12. `send-push` — update, `verify_jwt=false` with `PUSH_WEBHOOK_SECRET` validation.
13. `send-sms` — update with current Infobip provider configuration, `verify_jwt=false` and handler-level controls.

Explicitly excluded: both `phase13-test-*`, all Tap functions, both Moyasar setup/test helpers, and the four functions whose source is already identical. No project-wide `functions deploy` command. Proposed controlled CLI form after approval: one explicit `supabase functions deploy <name> --project-ref webzzasosevzymftgszn` per listed name, preserving secret values and checking CLI output after each function; abort the remaining batch on any failed upload or post-deploy verification. This is not authorization to execute now.

## Preflight, verification and rollback

Before an approved deployment: refresh remote function list/JWT flags and function secret-name inventory; verify the project ref; hash all 13 local trees; inspect current claim RPC ACL/definition and ensure no secret value enters logs. Capture a fresh downloaded source snapshot of all 17 deployed functions and remote version metadata. Confirm no function relies on a missing secret name. Deploy explicitly one at a time and stop on first error.

After each deployment: refresh remote function version/JWT metadata, download the deployed function source and compare hashes, run non-destructive health/authorization probes only. For catalog search use bounded synthetic query/no-match request and verify quota behavior without exposing customer data. For deletion verify only unauthorized/invalid-claim rejection using a non-existent synthetic UUID and test credentials that cannot claim; never use an existing customer/request and never call the successful delete path. For payment and messaging functions verify signature/auth rejection only; never perform provider operations. Validate Admin/customer call compatibility against their RPC contracts. If any check fails, stop later functions and redeploy the captured prior source directory for only the affected function with its original JWT setting; preserve the current sources and logs. Never rely on a migration downgrade or secret rollback to reverse function deployment.

## Approval gate and limits

The owner approved the exact batch and all 13 functions are deployed. Database migrations previously accepted and verified remain intact. The Auth-owned trigger migration is superseded for checkout by the Auth-backed private RPC; the historical packet at `docs/production-audit/MANUAL_AUTH_PHONE_EXECUTION_20261208.sql` is marked superseded and must not be executed.

## Deployment result — 2026-12-08

The owner approved the exact batch and all 13 functions were deployed individually to production with the CLI `--use-api` path. No Docker was used. Final versions and `verify_jwt` values are: catalog-search v1/false; process-account-deletion v1/true; ai-assistant v58/false; invoice-documents v21/true; moyasar-charge-saved-card v19/true; moyasar-prepare-payment v19/true; moyasar-refund-order v2/true; moyasar-verify-payment v20/true; moyasar-webhook v17/false; rate-limit v48/true; send-email v43/false; send-push v39/false; send-sms v21/false. Total active remote functions is 19.

Fresh predeploy source/version/JWT rollback artifacts are in ignored `.tmp/verified-recovery-20261208-113203/edge-predeploy-*`. All 44 runtime files across the postdeployment downloads, including shared dependencies, match the active local reviewed sources. The manifest `edge-active-final-source-integrity.json` has SHA-256 `A57A30A9A578C85E3E0DF367F9DA8ED74A14D1E6208BE8F92FC5E74E2A8BE59F`. The earlier AI v57 postdeploy download is the exact rollback source for its initial deployment; the corrected AI v58 was redeployed after a privacy regression fix. `edge-deployment-results.ndjson`, `edge-approved-final-metadata.json`, and `edge-safe-get-probes.json` contain the deployment and probe evidence. Rollback for preexisting functions is a single-function redeploy from the predeploy snapshot; rollback of the two newly introduced functions is `supabase functions delete <function> --remote=webzzasosevzymftgszn --yes`, after verifying the target name. No unapproved function, secret change, account deletion, provider operation, notification, or theme publish occurred.

Predeploy validation passed 321/321 Deno tests across the approved function suites and `deno check` on all 13 entrypoints. Safe GET probes returned 405 for catalog-search, webhook, email, push, and SMS; 401 for the JWT-protected deletion, invoice, payment, and rate-limit functions; AI health returned only `{"ok":true}`. The two payments/endpoints with no existing isolated handler tests (prepare-payment and refund-order) were type-checked and received the same JWT-gateway 401 probe; no authorized operation request was made.

The deployed AI GET health response was found to disclose configured provider endpoints/model identifiers during postdeploy source review. It was corrected to a generic liveness response, regression-tested (AI suite 77/77), redeployed as v58, source-hash checked, and safely probed: HTTP 200, body `{"ok":true}`.

The Auth table migration remains unapplied. Its checkout requirement was implemented without Auth ownership changes by reading the current caller’s trusted Auth phone fields within a private database function, as documented in `PROJECT_FINALIZATION_TRACKER.md`. Do not paste the prior trigger packet into Dashboard SQL Editor.
