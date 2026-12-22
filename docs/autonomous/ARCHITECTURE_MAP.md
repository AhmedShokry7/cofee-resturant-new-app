# Architecture Map

## Applications

- **Customer Flutter:** root `lib/`; feature-first modules under `lib/features/`.
  Payment and saved cards are under `lib/features/payment/`; customer AI is
  under `lib/features/assistant/`. Tests are under root `test/`.
- **Admin Flutter:** `app/admin_app/lib/`; feature-first modules include
  `admin_assistant`, `ai_knowledge`, `dashboard`, `delivery`, `hr`, `identity`,
  `inventory`, `orders`, `payments`, and business modules. Admin tests are under
  `app/admin_app/test/`.
- **Supabase:** SQL under `supabase/migrations/`, rollback-contained SQL tests
  under `supabase/tests/`, and Edge Functions under `supabase/functions/`.

## Customer UI paths

- Settings is composed by `lib/features/profile/presentation/views/` and reads
  shared `AppColor`, `AppFonts`, `AppSpacing`, and `CardTheme` roles. Its account,
  coffee, and support groups preserve existing destination routes. The header
  shows the account name without an extra subtitle; preference and shortcut
  cards share one local gap constant, with a 12 dp vertical gap between rows.
  The Log Out button now has a 16 dp gap above it and 24 dp trailing list
  padding, both from shared spacing tokens.
- Home sections are ordered in `home_page_body.dart`; the banner uses the
  shared small spacing token on both adjacent edges.
- Profile editing is composed by `EditProfileView` and `EditProfileForm`.
  The form uses the prior direct field layout for first name, last name, email,
  and phone, then exposes save, password change, and account deletion actions.
  Account writes, read-only email behavior, phone verification, and deletion
  reauthentication remain owned by their existing Cubit/repository flows.

## AI request path

Customer and Admin Flutter clients call Supabase Edge Function `ai-assistant`.
Provider keys stay server-side. The handler validates sessions and permissions,
then routes Customer and Admin requests to separate capabilities. Normal Admin
tools invoke database RPCs using the caller JWT. The diagnostics workspace sets
`syntheticDiagnostic` on `admin-ai-agent`; that wrapper forces
`assistantMode=admin_agent`, which the handler authorizes only for an active
staff caller. For synthetic diagnostics, the handler sets its caller client to
null and executes an in-memory tool registry. It does not call scoped SQL
evaluation RPCs.

## Evaluation database path

`ai_eval` holds synthetic fixture records. Authenticated evaluation identities
and branch/capability scopes are checked by scoped read-only RPCs. Direct table
access is denied. Service-role-only routines provision/clean up non-staff
synthetic identities. This identity model does not match the fixture-only
`syntheticDiagnostic` request. A separately gated `syntheticEvaluation` route
now retains operator authorization and forwards a second short-lived synthetic
Auth JWT only to the scoped RPC client. Local handler and adapter tests verify
the route shape and exact RPC boundary. Genuine hosted Auth provisioning
previously returned HTTP 401, so no positive Auth-to-Edge-to-RPC path is proven.

## Production database path

The root and Admin clients use publishable Supabase keys. RLS and database RPCs
own authorization; service-role credentials stay server-side. `public.bundles`
is currently a security-definer compatibility view over `catalog.bundles`. Its
local security-invoker migration and SQL regression contract exist and have
prior isolated PostgreSQL replay evidence; the correction is absent from the
hosted migration ledger and remains unapplied.

## CI

`.github/workflows/deno-ai-edge.yml` runs Deno Edge tests and now has targeted
Customer/Admin AI Flutter test and analysis jobs. The current worktree adds
those Flutter jobs, but their remote GitHub Actions result has not been
observed.

## HRMS task started 2026-12-21

- `hrDestinations` and `AdminShell` hold 12 internal HR-section destination
  IDs; they are not separate URL routes. An exact ordered-ID test now protects
  this baseline.
- `app/admin_app/lib/features/hr/` maps the HR screens through Cubits and
  repositories to RPCs. HR tables live in the non-exposed `hr` schema.
- Forward-only local migrations now cover payroll adjustment composition and
  claims, payroll preview net, and nested employee branch metadata. All eight
  inventoried HR SQL contracts passed with rollback-contained fixtures on an
  isolated PostgreSQL 17.12 clone. The nested metadata and preview mismatches
  were reproduced before their fixes. Two-session concurrency and hosted state
  remain unverified; production was not used.

## Targeted security review (2026-12-21)

- Three confirmed anonymous-executable customer RPC defects are the two
  customer-memory overloads and aggregate coupon availability. Their prepared
  local revoke migration and privilege contract pass on the isolated clone.
- The remaining eight anonymous-executable functions in the targeted source
  review appear to be intentional catalog/price/branch, invitation-token, and
  published-review reads. This is not a body-by-body review of every definer
  function or current hosted-state proof.

## Customer saved-card verification (2026-12-21)

`AddCardPage` delegates card tokenization to `SavedCardsCubit` and
`SupabaseSavedCardsRepository`. Card details go directly to Moyasar; the app
stores only a pending token ID in secure storage before opening the 3DS
verification URL. The `moyasar-save-card` Edge Function checks the token with
Moyasar, enforces token ownership, and stores active tokens idempotently. The
client now bounds each function request to 15 seconds and the verification
window to five minutes. A timeout keeps the pending token for reconciliation
when the saved-card list is next loaded. Returning from Add Card without a
success result reloads the card list from both Settings and Checkout, so that
the pending token is checked before the user sees the list again.

## Customer checkout coupon verification (2026-12-21)

`_CouponSection` in `checkout_page_body.dart` sends the entered code and visible
cart to `CheckoutCubit.applyCoupon`. The cubit synchronizes the cart, then calls
`CouponRepository.validateForCart` against the branch and server cart revision;
only a positive server discount is stored as `appliedCoupon`. The UI now binds
to `CheckoutState.isApplyingCoupon` to prevent duplicate taps and show progress.
Transport, branch, or cart-staleness failures use `couponCheckFailed`; known
server rejection reason codes remain localized. Line-level discount details are
supplemental and bounded separately so they cannot erase an approved discount.
The server quote path now has a local forward migration correcting two
out-of-scope references from the coupon SELECT alias to `v_discount`; an
isolated SQL regression exercises the versioned quote with a coupon.
