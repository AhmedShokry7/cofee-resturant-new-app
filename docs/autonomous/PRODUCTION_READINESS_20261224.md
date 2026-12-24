# Production readiness assessment — 2026-12-24

Question asked: test the whole application and say whether it is ready to
enter the production stage, with the owner's image being "ready to present
to the client", knowing messaging provider and real payment remain.

## Verdict

**GO for the client demo** (Android, sandbox payment path, live backend).
**NO-GO for a public store launch with real money** until the five items
in §3 are closed. The distinction matters: everything that can be proven
without the payment provider's live credentials is proven; the remaining
items are provider-side switches and one platform (iOS) that cannot be
built or verified from this Windows host.

## 1. Evidence observed in this session (fresh runs, current tree)

| Gate | Result |
|---|---|
| Customer `flutter analyze --no-pub` | No issues (166.6s) |
| Admin `flutter analyze --no-pub` | No issues |
| Customer full test suite (`flutter test --no-pub`, JSON reporter) | **2,100 passed, 0 failed, 0 errors, 44 skipped**, exit 0. First run found 5 failures (stale featured-category test after the Popular.sales redesign, and an Arabic example string with no Arabic); both fixed at the root and the full suite re-run green. The 44 skips are isolated-credential integration cases that need a non-production test environment. |
| Admin full test suite | **1,967 passed, 0 failed, 5 skipped**, exit 0 |
| Deno Edge tests (Moyasar prepare/verify/webhook/cards/refunds/admin-status + send-sms/send-email/send-push) | **164 passed, 0 failed** (`deno test -A --frozen`) |
| Release build | `flutter build apk --release --dart-define-from-file=.env.flutter.json` → `app-release.apk` 86,682,268 bytes, 121.8s Gradle task, signed with the release certificate `CN=New Coffee, OU=Mobile, L=Riyadh, C=SA` (verified with `apksigner verify --print-certs`; not the debug key). `android/key.properties` + `android/new_coffee_release.jks` present and gitignored. |
| Backend objects | 23 Edge Functions ACTIVE (all `moyasar-*` at their latest recorded versions, `send-sms` v23, `send-email` v48, `send-push` v41, `rate-limit` v50); ledger 586 rows incl. `20261224120000_subscription_qr_preview`; code-called RPC inventory was verified 415/415 present in the 2026-12-23 reconciliation and no RPC surface changed since except the additive preview RPC (read back live). |
| Server secrets (names only) | Present: Moyasar secret/mode/methods/webhook token, Infobip (SMS), Brevo + Resend (email), Firebase service account (push), AI providers. `MOYASAR_MODE` digest matches `sandbox`. |
| Client env | `.env.flutter.json` (demo): sandbox + `pk_test_` key — payment UI fully reachable in demo. `.env.production`: **no Moyasar publishable key at all** (no `pk_live_`, no `pk_test_`), so a production-mode build correctly disables payments until the live key is supplied. |
| Security posture | See `PERF_SECURITY_AUDIT_20261224.md`: RLS on every app table, Secure-Storage sessions, no secrets in git history, owner-folder storage policies, anon SECURITY DEFINER surface = 3 intentional functions. |

## 2. What this means for the client presentation

The demo APK built above runs against the live backend: catalogue,
branches, cart, coupons, checkout, sandbox Moyasar payment form, orders,
subscriptions/QR, reservations, notifications plumbing and the Admin app
all pass their full automated suites (4,067 customer+admin tests green).
Presenting this to the client as "the production candidate, payments in
sandbox" is accurate and safe. Do not present it as "taking real payments"
— it cannot, by configuration.

## 3. Blockers before a real public launch (in order)

1. **Moyasar go-live switch (owner-supplied values, ~30 min of work):**
   put the `pk_live_…` publishable key into `.env.production`
   (`MOYASAR_PUBLISHABLE_KEY`, mode `production`); rotate
   `MOYASAR_SECRET_KEY` to the live secret in Supabase Edge secrets;
   set `MOYASAR_MODE=production`; register the live webhook URL
   (`moyasar-webhook`) in the Moyasar dashboard; then run **one real
   small transaction end-to-end** (card + STC Pay + refund) — this exact
   journey has never been executed against the provider and must not be
   first exercised by a real customer.
2. **Messaging end-to-end sends:** provider credentials exist server-side
   (Infobip/Brevo/Resend/Firebase) and all 164 handler tests pass, but no
   live SMS/email/push was sent in this audit. Send one real OTP SMS, one
   order email and one push to test devices and confirm delivery/SMTP
   sender domain (Brevo/Resend domain authentication) before launch.
3. **Supabase plan:** the project is on Free — no backups (largest
   operational risk), 50k MAU, 200 concurrent Realtime connections,
   500 MB database. Upgrade to Pro before public launch; rehearse one
   restore. (Demo unaffected.)
4. **iOS:** not launchable from this host and not configured: no
   `GoogleService-Info.plist` (Firebase iOS), no APNs key, and no
   macOS/Xcode build has ever been produced here. Android-only launch, or
   schedule a macOS build/signing session. Bundle id
   `com.newcoffee.customer` exists in the project.
5. **Auth hardening check (dashboard, 2 min):** password minimum length
   cannot be read via SQL on this project — confirm ≥ 8 in Dashboard →
   Authentication, leaked-password protection on.

Non-blocking debt (documented, does not gate the demo): 120 local-only /
108 remote-only historical migrations (aliases/superseded, recorded in
`FINAL_DEPLOYMENT_CHECKPOINT.md` — never `db push` blindly); 44 skipped
integration tests awaiting an isolated Supabase environment; HR policy
activation awaiting owner-supplied values; app version still `1.0.0+1`
(bump for store submission); store listing assets and a hosted privacy
policy URL are submission-time items.

## 4. Bottom line for the owner

- **Present to the client: YES** — use the release-signed sandbox APK at
  `build/app/outputs/flutter-apk/app-release.apk` built in this session.
- **Open real payments to the public: NOT YET** — needs the Moyasar live
  switch (item 1) plus one verified real transaction, the messaging sends
  (item 2), and the Pro upgrade (item 3). Estimated remaining effort is
  configuration and verification, not development.
