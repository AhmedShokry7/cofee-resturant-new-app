# Ghem & Sohob Master Implementation Tracker

Last reconciled: 2026-12-15. Branch `codex/backend-final-closure`. Hosted Supabase, hosted Auth, Edge deployments, SMS activation, and payment environments remain untouched.

## Reconciliation and local checkpoint

- Preserved all owner and previous-session changes in the working tree; no destructive Git operation or process termination was performed. Existing Flutter/Dart tooling, ADB/emulator, Gradle, and application processes remain owner-managed.
- Current local checkpoint is the existing branch head plus preserved uncommitted owner/prior-session work. A filesystem checkpoint of the complete diff and all untracked files was captured at `%LOCALAPPDATA%\\Temp\\ghem-worktree-checkpoint-20261215-final`; no commit or staging change was made.
- Historical broad Customer/Admin/database pass counts remain historical and are not claimed for this modified source checkpoint.
- AUTH-01 trigger behavior was exercised in isolated captured-state PostgreSQL replay; phone normalization (Saudi/international and Arabic/Persian digits), malformed/non-string metadata, duplicate contact phone acceptance, E.164 constraint, no Auth phone confirmation, conflict preservation, trigger security/ownership/ACL, staff separation, existing profile constraints, and public view/RLS contract passed.
- Final captured-state replay completed with 502 migration inputs, AUTH-01, policy, and SMS delivery-claim SQL contracts, selected migration assertions, concurrency cases, and rollback containment checks; `Failures: 0`. The filtered harness selected the SMS SQL contract; AUTH-01 and policy SQL contracts were exercised in the preceding replay. A pristine replay remains blocked by the historical missing migration 303/legacy RPC dependency.
- Local migration SHA-256: AUTH-01 `8A24A7D4820C8ADA5C58CAB55C3907655E364079DCEE29CFD9866E0AC1674B3C`; AUTH-04 `CED80D5C0E1DDFF12536ECE72B91CEF83C3C38B6B0436C0E1D50C407CD7A934D`; SMS dedupe `5691446072218C939E0A8AE9DCE892ACE1806B4D20C361F30CF52E1ECAC9C121`.

## Master implementation tasks

| SMS-01 signed Auth SMS hook | TESTED_LOCAL | Codex | Supabase Auth hook and provider | Server-side provider transport; Supabase remains OTP authority | Handler suite 38/38; signature/locale/provider error/timeout and dedupe cases; no SMS sent | Hosted hook/runtime untouched |
| SMS-02 Saudi provider research | RESEARCHED_LOCAL | Codex | Commercial eligibility | Compare Saudi/international providers, price, trial, CR/sender rules | [Research and cost model](SMS_PROVIDER_RESEARCH.md) | Owner/vendor confirmation before account activation or spend |
| SMS-03 Taqnyat adapter | TESTED_MOCK | Codex | SMS-01 | Supabase OTP through provider custom-message API | Request/response mocked tests; no live request | Eligible account and approved sender unavailable |
| SMS-04 localized SMS content | TESTED_MOCK | Codex | SMS-01 | Short Arabic/English verification content from saved locale | Handler locale contract tests; no marketing content | Live encoding and delivery acceptance unavailable |
| SMS-05 idempotent hook delivery | TESTED_LOCAL | Codex | SMS-01, database | Durable signed webhook ID claim before send | Direct SQL claim test and handler retry test pass; final 502-input replay `Failures: 0` | Migration and RPC not hosted |
| SMS-06 failure recovery | DOCUMENTED_LOCAL | Codex | SMS-05 | Bounded timeouts, no blind retry, user requests fresh OTP after uncertain delivery | Mock tests and function README | Live provider receipts/failure behavior not verified |
| SMS-07 provider/Auth config inventory | BLOCKED_EXTERNAL | Codex | Connected admin access | Read provider selection, hook setup, secret names without reading values | Hosted `send-sms` v22 active, `verify_jwt=false`; connector cannot enumerate Auth hook or secret metadata | Owner dashboard or authorized API inspection required |
| SMS-08 Admin SMS operational controls | NOT_IMPLEMENTED | Codex | Server status API and permissions | View provider health/balance without revealing credentials | No backend operational-status contract exists | Build after safe server-authoritative contract exists |
| SMS-09 trial/live carrier acceptance | BLOCKED_EXTERNAL | Owner/Codex | Eligible sender/account and controlled recipient | Confirm OTP delivery and receipts | No account, sender, secret, or SMS action performed | Owner approval of eligibility, recipient and any cost required |
| SMS-10 hosted rollout | OUT_OF_SCOPE | Owner | Separate hosted approval | Migration, hook, Edge Function and secrets in verified order | Hosted config/schema unchanged | Requires explicit deployment authorization |
| SMS-11 rollback/forward recovery | DOCUMENTED_LOCAL | Codex | SMS-05 | Preserve claim data and recover forward | Rollback intentionally refuses destructive removal; local docs specify uncertain-send behavior | Hosted runbook needs runtime evidence before activation |
| AUTH-01 signup contact field | TESTED | Codex | Trigger/profile bridge | `identity.profiles.contact_phone` is normalized signup contact, distinct from Auth verified phone; bridge view and Customer profile read updated | Final captured replay AUTH-01 contract passed; focused auth tests 25/25; scoped analyzer clean | Hosted apply remains explicitly out of scope |
| AUTH-01A trigger preservation / recovery | TESTED | Codex | AUTH-01 | Trigger function security definer, empty search path, owner/ACL/trigger unchanged; profile UUID PK, conflict handling, customer/staff separation and existing constraints retained | Source comparison against migrations 003, 188, 20261208150000; isolated trigger contract passes | Rollback preflight refuses if data/dependencies exist; no destructive rollback run. Forward recovery is preferred and documented below |
| AUTH-02 provider availability and flows | IN_PROGRESS | Codex | External provider settings | Email/password, email OTP, Google, phone OTP paths resolve through canonical Auth UUID/profile; provider metadata safely fills only empty profile fields. Phone OTP remains gated off by default. | Supabase provider resolver + completion flow; 53 focused tests; no live delivery | Apple integration is unavailable locally (no plugin/callback/entitlement/provider credentials); Facebook unavailable; hosted provider runtime and rate-limit acceptance remain |
| AUTH-03 identity linking | BLOCKED | Codex | Supported provider/configuration and recovery design | Supabase SDK exposes supported link/unlink APIs; app currently does not expose linking | Installed gotrue/supabase APIs inspected; app has no consent/reauth/conflict/recovery UX | Keep disabled until recent reauth, proof of new identity, conflict handling, last-method protection, and account recovery are implemented and tested |
| AUTH-04 versioned server policy | TESTED_LOCAL | Codex | Owner-approved email-first local policy | Versioned singleton, email-first default, audited optimistic update RPC, service enforcement for quote/order, provider prep, settlement, reservation/event; COD stays verified-phone protected | Final captured replay policy contract passed; SMS-enabled alternative simulated; Edge suites 19/19; COD invariant and service-only finalizer checked | Hosted Auth/Edge/runtime config and device acceptance remain out of scope |
| AUTH-05 Customer auth UI/localization | TESTED_LOCAL | Codex | Provider/policy states | Reusable bilingual optional profile prompt after email/password, email OTP, Google, and phone OTP; asks missing name and optional contact; skip remembered per Auth UUID; contact never implies verification | Existing signup/reservation normalization plus progressive profile resolver; 53 focused tests; scoped analyzer clean | Apple path awaits provider integration; checkout contact should be requested only where fulfillment requires it; manual RTL/device acceptance remains |
| AUTH-06 progressive profiling | TESTED_LOCAL | Codex | Canonical customer profile and Auth-04 | Auth UUID stays canonical; provider name/avatar/contact metadata only fills empty fields; existing profile wins; email verification separate; no phone requirement during social auth; guest cart adoption stays in existing CartCubit transition | New `ProgressiveProfileRepository`, safe profile resolver and reusable localized completion sheet; targeted regression suite 53/53; scoped analyzer clean | Need operational provider acceptance for Apple/Google; do not link/merge accounts by contact phone; avatar upload remains existing profile feature |
| ADMIN-01 Admin Auth & Identity settings | TESTED_LOCAL | Codex | AUTH-04, settings.write | Permission-gated bilingual page reads server policy; audited mode update invokes versioned RPC; SMS mode forces phone checks for online/reservation; no provider secrets/config override | Admin shell tests 15/15; identity/shell analyzer clean | Full live server permission scenario requires an authorized hosted runtime; local page is complete |
| PAY-01 payment / checkout | TESTED_LOCAL | Codex | AUTH-04 | Online prep checks policy; prepaid delivery binds immutable snapshot; saved card checkout/subscription and existing order/subscription payment check policy; COD remains protected | Deno payment Edge suites 19/19; SQL replay finalizer/policy checks passed | No operational Sandbox or real payment; wallet/policy mapping requires provider-specific flow audit |
| DB-01 migration integrity | TESTED_LOCAL | Codex | Historical migration provenance | Three additive local migrations; no hosted ledger changes | Captured-state replay applies 502 inputs; SQL contracts, concurrency, rollback containment pass with zero failures | Pristine replay remains blocked historically on missing migration 303/legacy RPC dependency; do not recreate blindly |
| DB-02 backup/restore | BLOCKED | Codex | Disposable restore roles/extensions | Historical restore attempt lacked ADMIN OPTION/pg_cron prerequisites | See historical production audit evidence | Complete isolated restore rehearsal when role/extension prerequisites are available |
| PERF-01 performance runtime | BLOCKED | Codex | Owner emulator/device session | Do not take over active owner emulator | Existing runtime session/processes preserved | Profile-mode captures require authorized device access |
| VIS-01 visual acceptance | IN_PROGRESS | Codex | UI acceptance | Header and exit-dialog refinements capture local screenshots | Goldens were not blindly rewritten; exit dialog pixel test skipped after new controls changed; semantic/layout assertions remain | Inspect rendered captures, confirm current expected image, resolve bundle-editor blank capture |
| UI-01 requested refinements | TESTED_LOCAL | Codex | Safe local visual checkpoint | Greeting typography enlarged, avatar enlarged, premium green decorative pattern; equal-sized Stay/Exit actions, outer Exit outline | Targeted Customer/UI suite passed 25/25; screenshots and semantic/layout assertions preserved | Manual device appearance acceptance awaits owner runtime |
| REL-01 IDs/signing/store | AWAITING_OWNER_APPROVAL | Owner/Codex | Commercial app IDs/accounts | Preserve existing signing identity; current IDs are placeholders | Historical inventory only | Owner selects final IDs; Firebase/OAuth/deep-link/store coordination |
| SEC-01 final security/privacy | IN_PROGRESS | Codex | Auth/policy completion and hosted evidence | Local fail-closed RLS/RPC review | Auth policy design records safeguards and server ACLs | Complete path review, Saudi privacy/legal review and hosted configuration inspection |
| FINAL-01 final acceptance/handover | NOT_STARTED | Codex | Above | Consolidated local regression and release gates | Historical reports referenced below | Run final relevant Customer/Admin, SQL behavior/concurrency/rollback, Edge, localization, visual and signing checks |

## Verification policy matrix (local candidate, version 1)

| Operation | Email-first | SMS-enabled | Enforcement / limits |
|---|---|---|---|
| Email/password and email OTP | Verified email required; explicit trusted providers can be allowlisted | Verified phone can satisfy service identity where the saved service policy requires it; email verification remains on the baseline | Auth project configuration is external; no Auth setting was changed |
| Contact phone | Valid normalized contact accepted without treating it as proof | Same, with separate OTP proof to set verified Auth phone | Saudi national input normalized to E.164 at app and DB boundaries; malformed metadata becomes null; duplicate unverified numbers allowed |
| Online card/mada eligibility | Verified account identity, no verified-phone requirement | Verified phone required by policy | Moyasar provider authentication, allowlist and server amount/quote controls remain in force |
| Reservation/event | Authenticated identity plus valid contact phone; not phone ownership proof | Verified phone plus valid contact | RPC normalizes submitted contact; profile is fallback |
| COD | Verified Auth phone remains required | Verified Auth phone remains required | Admin RPC cannot disable COD verification. Abuse controls remain policy goals, not yet implemented controls |
| Sensitive operations | Recent reauthentication safeguard remains required in policy | Same | Existing flow-by-flow reauth verification is incomplete |
| Prepaid delivery | Allowed after server quote and immutable payment snapshot | Same | Deno tests verify delivery binding; COD stays on verified-phone rule |
| Saved card checkout and subscription | Policy check before charging | Same | Edge mocks verify rejection before provider charge |
| Wallet | Existing provider controls retained | Existing provider controls retained | Provider-specific identity-policy mapping is a remaining audit item |

## Provider inventory

- Email/password, email OTP, confirmation and password recovery: implemented in Customer repository.
- Google: token exchange exists; hosted client IDs and end-to-end runtime are not verified here.
- Phone OTP and phone change: supported Supabase Auth calls exist but UI/build flag defaults off while SMS is non-operational.
- Apple/Facebook: repository methods currently unavailable; do not present as operational.
- Account linking: supported SDK methods are present, but app security UX/config/recovery prerequisites are not; disabled.

## AUTH-01 reviewed rollback / forward recovery

Preferred recovery is forward repair. First stop only the application rollout (no database writes); inspect the current trigger definition, owner, ACL, `auth.users` trigger binding, `identity.profiles` columns/constraints, public bridge view, and counts of non-null contact phone. Preserve the Auth UUID and all profile/operational rows. Compare the active definitions with migration 003 and contact-phone migration `20261215120000_customer_contact_phone_signup.sql`. Apply a new reviewed additive migration restoring the corrected trigger/bridge, with replay proving existing profiles and staff separation before any hosted approval.

The local rollback script `supabase/rollback/20261215120000_customer_contact_phone_signup.sql` is intentionally guarded: it stops if any function depends on contact_phone or any contact data exists; when clean it restores previous signup trigger semantics and bridge view before removing the local column/helper. It has not been run as a destructive rollback. AUTH-04 depends on contact_phone, so remove/restore that dependency first in a separately reviewed migration. Never use rollback to erase collected contact data.

## AUTH-04 reviewed forward recovery

The policy rollback file is a fail-closed preflight, not an executable destructive rollback. Keep the policy row/data. If a hook fails, restore each function from its latest source migration (for checkout, cart revision/idempotency and immutable Moyasar snapshot migrations), preserve owner/security-definer/search_path/ACLs, reapply the policy call, then rehearse captured-state and behavior tests. Do not replay an older authenticated checkout function. Hosted rollback needs backup, dependency analysis, explicit separate approval, and a reviewed forward migration.

## Deployment order (local artifacts only; not a hosted deployment instruction)

1. `20261215120000_customer_contact_phone_signup.sql` (profile field, bridge, normalizer, trigger).
2. `20261215130000_customer_verification_policy.sql` (policy row/RPC, checkout/provider/reservation enforcement).
3. `20261215140000_sms_hook_delivery_deduplication.sql` (signed-hook replay claim; service role only).
3. Deploy matching Customer/Admin application code and Edge Function together after local acceptance.
4. Hosted application, Auth provider changes, SMS activation, Edge deployment and external payments remain unauthorized and are not performed.

## Historical evidence references

- [Production readiness report](../production-audit/FINAL_PRODUCTION_READINESS_REPORT.md)
- [Payment implementation tracker](../moyasar-payment-implementation-tracker.md)
- [Payment readiness tracker](../payment-production-readiness/IMPLEMENTATION_TRACKER.md)
- [Performance tracker](../performance-optimization/IMPLEMENTATION_TRACKER.md)
- [Project finalization tracker](../production-audit/PROJECT_FINALIZATION_TRACKER.md)







