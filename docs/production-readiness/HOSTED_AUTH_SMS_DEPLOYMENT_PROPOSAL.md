# Hosted authentication and SMS deployment proposal (final preflight: database deployment blocked)

## Local candidate migration order (not a verified hosted pending list)
1. `20261213110000_secure_public_bundle_view.sql` — restore caller security for `public.bundles`, enforce the base `catalog.bundles` RLS policy and remove excess anonymous writes/private-table grants.
2. `20261215120000_customer_contact_phone_signup.sql` — additive contact field, normalization and signup trigger.
3. `20261215130000_customer_verification_policy.sql` — versioned policy and server enforcement.
4. `20261215140000_sms_hook_delivery_deduplication.sql` — service-role webhook replay claims.
5. `20261216100000_sms_operational_controls.sql` — atomic suspension, hashed request budgets, phone resend cooldown, configurable global daily provider-request cap, provider readiness and supported balance observations, explicit attempt outcomes, a final serialized `begin_auth_sms_delivery` suspension check immediately before provider submission, and permission-gated Admin RPCs/audit.
6. `20261216110000_enforce_sensitive_customer_reauthentication.sql` — policy version 2, fixed 300-second recent Auth-method gate, and server-enforced account-deletion reauthentication.

The 2026-12-16 fresh replay used a disposable PostgreSQL 17.12 data directory and applied 504 migration inputs. The latest operational-controls migration and SQL contract passed after application and in the behavior suite; the twelve-request reservation race produced eight reservations and four limits; rollback containment refused removal; payment/suspension concurrency and recent-reauthentication contracts passed. Final result: `Failures: 0`. The replayed controls migration SHA-256 is `85C80CF48E0867B3B240618276E180B3C1BF7D58245A008A2105EC2826B1B3CC`. This is a captured-hosted-state fixture replay, not pristine historical migration provenance.

Take a recoverable hosted backup and capture migration ledger, function definitions, owners, ACLs, Auth hooks/providers and existing payment behavior. Apply migrations in a maintenance window using the normal migration runner. Do not edit hosted schema manually.

## Final hosted preflight (2026-12-16)

The exact target is the existing healthy project `cofee-resturant-new-app`, ref `webzzasosevzymftgszn`, region `ap-northeast-2`, PostgreSQL 17.11. It matches the local Supabase project reference. No new project or paid environment was created.

Database deployment is stopped at the required recoverability gate. The project is on the Free plan; the dashboard states project backups are not included and shows no backup. No verified recoverable backup exists. The Supabase CLI is also absent locally. The hosted ledger contains 491 entries, while the local migrations directory contains 532 SQL files including legacy inputs. Reconciliation found 113 local versions without an exact remote-ledger match, 72 remote versions without an exact local-version counterpart, and 22 duplicate/malformed/legacy prefixes requiring classification. The six feature/security migration files above were each absent from the exact remote version ledger, but they do not constitute a complete pending list. Consequently, the exact pending set and its complete dependency/checksum chain cannot be established from this checkout. No migrations were applied, no ledger rows were changed, and no hosted business-row data was read.

The existing Edge Function inventory contains `send-sms` v22 (`verify_jwt=false`); `admin-sms-provider-status` is absent. No functions were deployed. Existing Moyasar functions remain active and unchanged. Secret values are not exposed by the available read-only Supabase tools, so the effective server-side Moyasar mode could not be independently verified. No payment, refund, order, or balance operation was invoked.

The owner authorized keeping SMS unavailable. In the existing Auth dashboard, Phone Auth and the Send SMS Auth Hook are disabled. Email with email confirmation and Google remain enabled; Apple and manual identity linking remain disabled. The hook endpoint and secret were preserved, not rotated. Send Email remains enabled. No SMS or OTP was sent. The prior `send-sms` v22 Edge binary is still present, so the dashboard hook-disable and Phone Auth-disable settings are the current containment; do not restore an older function. Before any legacy binary recovery, independently verify both hook disablement and provider-credential revocation in their respective control planes.

Read-only Supabase checks confirmed the critical `public.bundles` finding: it is owner-executed with `security_invoker=false`, anonymous SELECT is granted, and the base `catalog.bundles` table has RLS with an `is_active` read policy. The view has no active-row predicate, so the owner view bypasses that policy. The local forward fix and regression contract already exist in `20261213110000_secure_public_bundle_view.sql` and `supabase/tests/public_bundle_view_security_test.sql`; the SQL contract previously passed on the isolated PostgreSQL replay. The exact migration version is absent from the hosted ledger, so the live issue remains open until a recoverable deployment. The same read-only checks reported 11 anonymous-callable and 570 authenticated-callable SECURITY DEFINER functions, five mutable function search paths, 57 multiple-permissive-policy findings, 23 Auth RLS initialization-plan findings, and leaked-password protection disabled. Health advisors returned no findings. No hosted schema or password-security setting was changed. References: [SECURITY DEFINER view](https://supabase.com/docs/guides/database/database-linter?lint=0010_security_definer_view), [anonymous SECURITY DEFINER functions](https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable), [mutable search path](https://supabase.com/docs/guides/database/database-linter?lint=0011_function_search_path_mutable), [leaked password protection](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection).

Hosted migration deployment may resume only after a verified backup/restore path exists and a complete ledger comparison explains every local and remote version, with dependency order and checksums reviewed. Because paid upgrades are not authorized, this proposal does not upgrade the project. The current auth-provider safety configuration is already applied as recorded above.

## Local release artifacts and validation

These are signed release builds of the current local source. Android package IDs are still the existing placeholders (`com.example.new_coffee`, `com.example.admin_app`); no production ID or signing identity was changed. Android APK/AAB signatures verified successfully. The Admin certificate matched the externally configured approved-certificate allowlist. The Customer artifact SHA-256 certificate fingerprint is `8fbf66bdf40b7570cb4089081c819ccf2c170ae6d02ef762dfa531af32c8b044`; Admin is `b177226337b0459fc1bbe6c406fa9fd827a0ef2041925eeeaaaf3735d6663037b`. APK/AAB/Web archives contain no `.env`, `.env.flutter.json`, or `key.properties` archive entries; builds used public Supabase client configuration and no server credentials.

| Artifact | Size | SHA-256 |
|---|---:|---|
| Customer APK `build/app/outputs/flutter-apk/app-release.apk` | 84,032,329 bytes | `BEC3C371FFFB8BD83F96E9F9CB15C10CE78AEF685A989E983E502FB385A3C50E` |
| Customer AAB `build/app/outputs/bundle/release/app-release.aab` | 81,299,170 bytes | `07329213F37061FEAE0696C73430D01AAE1650C4525AD3106976F3884D2D5CF0` |
| Admin APK `app/admin_app/build/app/outputs/flutter-apk/app-release.apk` | 109,658,944 bytes | `332B396CC7F8DE968592782827F1BFEEF9DD1775AA03562A7632B8773ECD2475` |
| Admin AAB `app/admin_app/build/app/outputs/bundle/release/app-release.aab` | 100,761,943 bytes | `502FC1CFCA036594C25B0345BB01D9DEB90C5A8A2D83A0482A43EF7C1EC57264` |
| Admin Web ZIP `app/admin_app/build/outputs/admin-web-release.zip` | 20,225,750 bytes | `BDA6FAAF374E8E59E812B2076660683AEE92EB4E97631D52B27D1758070A731A` |

Customer `google-services.json` package matches the current Android application ID. iOS bundle configuration remains `com.newcoffee.customer`; native Sign in with Apple entitlement and local callback schemes are present. This Windows host has no `xcodebuild`, so no iOS binary was produced. On macOS with the existing Xcode signing profile, run `flutter build ios --release` from the repository root. The Flutter builds emit a non-blocking notice that the `flutter_image_compress_common` plugin still applies the legacy Kotlin Gradle plugin.

Test evidence remains local: Customer Flutter suite 1,874 passed/44 skipped; Admin suite 1,821 passed/5 skipped and full Admin analyzer clean; SMS/rate Deno 68/68; Moyasar Edge 48/48; mocked payment Flutter 76/76; focused auth/profile/Apple/identity/cart batch 94/94; latest disposable PostgreSQL captured-state replay 504 migration inputs, `Failures: 0`; SMS request race 8 reserved/4 limited; route preview 39/39 routes across 156 Arabic/English phone/wide variants. Dart formatting checked 32 changed Dart files with zero changes; `git diff --check` exit 0. The root analyzer reports 91 info-level issues and exits 1 for those informational lints; no changed implementation file has an analyzer issue.

Skipped tests are environment-gated, not passed acceptance: Customer's 44 require live Supabase/Auth/schema fixtures. Admin's five are one invitation lookup requiring an explicit test invitation token, two product-image E2E cases and one option-pricing E2E case requiring an authorized staff session/project (they create temporary catalog data), plus one opt-in golden test (`GOLDENS=1`). Ten visual routes need runtime arguments; two map screens need a map runtime; one subscriptions screen needs its backend. These require owner-controlled acceptance and were not run against production data.

For owner-controlled Android smoke testing on a separate test device, install the APK without clearing or replacing an existing app:

```powershell
adb install "D:\final app\new_cofee\build\app\outputs\flutter-apk\app-release.apk"
adb shell monkey -p com.example.new_coffee 1
adb install "D:\final app\new_cofee\app\admin_app\build\app\outputs\flutter-apk\app-release.apk"
adb shell monkey -p com.example.admin_app 1
```

If a package is already installed, `adb install` will refuse replacement; use a separate test device rather than uninstalling the owner's app. For Admin Web, extract `admin-web-release.zip` and serve the extracted folder on an owner-approved internal host. These are build artifacts, not published releases. Because local schema migrations and Edge Functions were not deployed, policy, contact-phone, reservation/checkout, account-deletion and SMS-control changes must be treated as unavailable in a hosted hands-on session. Do not exercise payment or write actions as acceptance while the backend gate is open.

## Edge Functions and secrets
Deploy `send-sms` and `admin-sms-provider-status` only after migrations and RPC checks pass. Required secret names for the signed hook: `SEND_SMS_HOOK_SECRET`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SMS_PROVIDER`, plus the selected adapter's credentials (`INFOBIP_API_KEY`, `INFOBIP_BASE_URL`, `INFOBIP_SENDER`; `TAQNYAT_API_TOKEN`, `TAQNYAT_SENDER`; or `FOURJAWALY_API_KEY`, `FOURJAWALY_API_SECRET`, `FOURJAWALY_SENDER`), and `SMS_BUDGET_HASH_SECRET` (32+ random characters). The Admin status function uses Supabase URL and service role key, and performs read-only provider queries. Values must be entered in the secret manager and are not recorded here. Keep provider selection server-side and the Edge JWT gateway disabled only for the signed Auth hook; the Admin function requires an authenticated Supabase user and `settings.write` before any account query.

The Edge release must include the current `supabase/functions/send-sms/handler.ts`, `_shared/{infobip,fourjawaly,taqnyat}.ts`, and `admin-sms-provider-status`. Reservation, final suspension authorization, and accounting RPC failures stop or fail closed around provider submission; uncertain transport results are not retried; provider acceptance returns `submitted`, never carrier `delivered`. The Admin application uses `admin_sms_operational_status`, `admin_set_sms_suspension`, and `admin_set_sms_daily_request_limit`, gated by `settings.write` and audited in SQL. Provider refreshes are serialized, cooldown-limited, and audited before the Edge function makes an account query. The function currently queries only Taqnyat's read-only `GET /account/balance`; Infobip and 4Jawaly balance/readiness remain explicitly unknown when a supported account API is unavailable or unconfigured. A successful account API check does not establish sender approval, OTP acceptance, or carrier delivery.

Deploy the corresponding Customer/Admin Flutter build only after its auth callback routes, Apple platform preparation, policy version 2, and current Admin SMS RPC contract have been validated. Keep `customerIdentityLinkingEnabled` false until Supabase manual linking is enabled for the project and linked/unlinked recovery acceptance passes. Configure the Apple Sign-In provider/callbacks only after Apple identifiers, keys, domain association and redirect ownership are verified. No credentials belong in the app binary or this proposal.

## Auth and controlled acceptance
Configure Supabase Send SMS Hook to the deployed endpoint with the existing signed-hook secret. Keep phone OTP unavailable until a provider account, sender, usage limit, controlled recipient, rate limits, emergency suspension, and support/recovery path are confirmed. Auth remains the sole OTP generator/verifier. The intended first test is a single owner-controlled Saudi number through an eligible supported provider, in a separately approved test window. The local default daily cap is 100 requests, with a 30-second per-phone cooldown and hourly phone/account caps. These are usage caps, not a currency spend cap; no provider tariff or balance is verified here. Never claim a mocked or isolated local request as carrier delivery.

Before that test, verify an owner-controlled Saudi number can receive the Auth-generated OTP under the provider account's actual sender/trial eligibility, verify provider spend limits, prepare support/recovery steps, and record the Auth hook status. Commercial Registration, sender approval, trial allowlists or provider dashboard restrictions must be resolved with the relevant owner/provider; none are assumed by local tests. Run Auth registration, login, phone change and recovery against configured Supabase Auth test numbers first where the project supports them. A local SDK mock is not that acceptance.

## Compatibility, effects, and risks
Contact phone remains unverified contact data; Auth phone remains verified identity. Existing Auth UUIDs and customer-owned orders, loyalty, wallet, subscriptions, addresses and reservations are preserved. Email-first policy remains the default, online eligibility follows server policy, and COD retains verified-phone protection. Risks include rejected sends after a claimed webhook, stale/unknown provider balance, local-versus-hosted Auth hook differences, and old app versions that do not display new profile prompts.

## Recovery
Prefer forward repair. A pre-gate `send-sms` function cannot enforce suspension,
cooldown, or budgets, so it must never be restored while the Auth hook or a
provider credential can submit messages. If the gate-capable function cannot be
repaired, first disable the Supabase Send SMS hook in the approved control
plane, revoke provider credentials, and independently verify that provider
submission is impossible. Preserve claims, cooldowns, budgets, attempts, and
audit rows. The local rollback script intentionally raises an exception; its
fail-closed behavior is verified by the replay harness. Do not delete dedupe
state or disable OTP verification. Prefer forward repair from a new reviewed
migration and function. Resume only after SQL, hook, Admin-permission,
concurrency, and controlled delivery acceptance pass.

If the control plane or provider account is unavailable, do not restore an old
function. Keep the current function gated or keep the Auth hook disabled and
escalate for those specific external controls.

The local rollback script refusing to remove operational controls does not stop
an already deployed older Edge binary from sending. Before any binary rollback,
verify both that the Auth hook has been disabled and that provider credentials
are revoked/rotated, using independent evidence from both control planes. If
either cannot be independently confirmed, do not restore the older function;
leave the gate-capable handler deployed or leave Auth SMS disabled and forward-
repair. A deployment must not use rollback as a substitute for emergency
suspension. The SQL refusal test is not evidence that a legacy Edge binary is
contained.

## Effects, risks and review gates

- Existing Auth UUIDs, profiles, orders, loyalty, subscriptions, reservations,
  addresses, saved-card references and customer history remain canonical. The
  new contact field is not authentication proof.
- Email-first eligibility permits verified email or an explicitly approved
  trusted identity for authentication, valid contact information where a
  fulfillment step requires it, and preserves COD's verified-Auth-phone gate.
  Online payment still requires server-authenticated identity and the current
  provider/quote/snapshot checks.
- `daily_request_limit` caps provider-request attempts rather than money. Until a tariff
  and provider balance query are verified, a currency cap and available balance
  must stay unavailable/unknown.
- OTP delivery can be rejected or uncertain. A signed webhook ID is claimed
  once; uncertain outcomes cannot safely be retried with the same ID. Provider
  `submitted` means accepted by the API, not delivered by a carrier.
- Rollback risk: pre-gate function code bypasses SQL controls. The required
  external containment is hook disable plus provider credential revocation and
  independent verification; the current local replay tests only prove the SQL
  refusal and state preservation.
- Five-minute `amr` verification is required before account deletion. Apple and
  other Auth providers require external credential/callback preparation; native
  implementation itself is locally tested. Manual identity linking remains
  disabled until project and recovery acceptance.
- Owner approval gates: hosted migrations; Edge deployment; Auth Send SMS hook
  or provider enablement; secret changes; Apple provider credentials/callbacks;
  manual identity linking; controlled OTP delivery and any provider spend; any
  operational Sandbox or real payment.

## Approval gates
The owner authorized hosted deployment subject to the recovery prerequisites in
this proposal. Those prerequisites are not met, so database migrations and
Edge deployments were not made. The only hosted changes were the explicitly
requested disabling of Phone Auth and the Send SMS Auth Hook. No provider
credential was read or changed, no SMS was sent, and no payment operation was
performed. Paid backup upgrades, provider activation/secrets, Apple credentials,
manual identity-link activation, controlled real OTP delivery, real payments,
and public store releases remain outside this authorization.

