# Authentication, Identity & Verification

## Authority and data model

Supabase Auth remains the authority for authentication and confirmed identity. The Auth UUID is the canonical customer profile key. `identity.profiles.phone` remains the verified Auth phone mirror; `identity.profiles.contact_phone` is contact information only. It is never copied into Auth phone fields or marked verified.

New signup metadata is untrusted. The signup trigger accepts a string `contact_phone`, maps Arabic/Persian digits to ASCII, normalizes Saudi national forms and E.164-compatible international forms, and stores only a valid normalized value. Non-string or malformed metadata becomes null. A profile E.164 check constraint protects direct profile writes. Contact phone is nullable and non-unique; customers sharing an unverified contact number do not collide. Signup conflict behavior remains `ON CONFLICT DO NOTHING`; the existing profile row is not overwritten. The existing trigger binding, security-definer execution, empty search path, owner, grants, UUID primary key, and separation from `identity.staff_members` are preserved.

## Local policy version 1

The default policy is `email_first` and is stored server-side in `core.customer_verification_policy`. Reads and enforcement are exposed through narrow `public` RPCs because this project currently exposes PostgREST's `public` schema. The policy update RPC requires `settings.write`, a non-empty audit reason, and the expected policy version. Direct table access is revoked. Anonymous callers cannot read enforcement details through the public RPC or invoke enforcement.

- Email/password and email OTP keep email ownership verification enabled.
- Online card/mada eligibility requires an authenticated account identity and provider controls; a verified phone is not required in email-first mode.
- Reservations and event requests require authenticated identity and a valid contact phone. Contact values are normalized at the app and server boundaries.
- COD continues to require a confirmed Auth phone. The settings RPC rejects any attempt to disable that protection.
- SMS-enabled mode requires a verified Auth phone for online payment and reservations; the policy helper fails closed if a mode's service requires phone but its policy entry does not.
- Sensitive operations retain the recent-reauthentication policy flag. Flow-by-flow enforcement review is still outstanding.

Moyasar prepare-payment, saved-card charging, subscriptions, current quote/order RPCs, legacy order RPCs, scheduled pickup, provider finalization, and reservation/event RPCs now consult the policy at the server boundary. Provider settlement uses an internal helper bound to the customer UUID, and order placement receives online-payment eligibility only under the service-role immutable-snapshot finalization context. Direct or legacy order calls retain COD's verified-phone requirement.

## Provider inventory

| Method | Local status | Evidence / external dependency |
|---|---|---|
| Email/password | Implemented | Repository/UI tests; Auth confirmation behavior remains controlled by hosted Supabase settings |
| Email OTP | Implemented | Repository/UI tests; hosted SMTP/delivery acceptance not verified |
| Google | Implemented through ID-token exchange | Client IDs and hosted provider configuration not runtime-verified |
| Phone OTP / phone change | Supabase Auth calls exist; UI/build flag defaults disabled | SMS provider is unfunded/non-operational; owner authorization forbids activation |
| Apple | Unavailable in current Customer repository | iOS entitlement/provider/client IDs and secure callback/recovery flow need configuration and implementation |
| Facebook | Unavailable and hidden | No project/app configuration or operational integration |
| Identity link/unlink | Disabled | Installed SDK has link/unlink support, but app lacks consent, recent reauth, conflict, last-method protection, and tested recovery |
| Guest browsing | Existing app capability | Does not grant authenticated customer operations |
| Recovery/deletion | Existing repository and server paths | Hosted email delivery and end-to-end account recovery/deletion acceptance remain unverified |

## Contact number application boundary

Customer signup and reservation/event repositories normalize phone input to E.164 before sending it. Saudi national forms (`05…`, `5…`), international `+…` and `00…`, Arabic-Indic digits, and Persian digits are normalized. Invalid shapes and repeated-digit placeholders are rejected. The database trigger performs the same normalization; the profile check constraint blocks direct non-E.164 contact writes. This is contact syntax validation, not ownership proof. Only Supabase Auth phone confirmation establishes verified Auth phone state.

## Progressive profile completion

All implemented sign-in methods resolve back to the existing Supabase Auth UUID and its existing customer profile. Provider-supported name and normalized contact metadata fill only empty profile fields; stored customer-entered values win. Missing provider metadata remains missing instead of being replaced with email local-part text or null/empty writes. Apple private-relay addresses remain the Auth email address, and an Apple name can populate the profile on its initial authorization when the provider returns it; later authorization responses cannot erase a stored name.

The shared Customer completion sheet is optional and localized. A provider avatar URL is not treated as an uploaded profile asset; customers continue to use the existing explicit avatar upload flow. It shows the email and its Auth confirmation state accurately, asks for a missing name, and accepts an optional normalized contact number with an explicit unverified-contact explanation. Skipping is allowed and remembered per Auth UUID. No phone OTP is initiated. Contact phone remains optional until a fulfillment operation requires it; reservation/event RPCs already enforce it server-side. The existing CartCubit performs guest-cart adoption on the sign-in identity transition, so onboarding does not create a second cart migration path.

Apple sign-in is not implementable as a working local provider flow in this checkout: there is no Apple sign-in dependency, callback exchange, iOS sign-in entitlement/provider configuration, or project credentials. The progressive profile resolver is provider agnostic once a supported provider returns a Supabase Auth user; actual Apple authentication remains blocked on those prerequisites. Facebook remains unavailable. No account merge or link uses contact phone as ownership evidence.

## Payment compatibility

| Flow | Local result |
|---|---|
| Standard Moyasar checkout, pickup | Server quote, policy, durable attempt and provider gates retained |
| Prepaid delivery | Allowed through server quote and immutable payment snapshot; Deno mock verifies delivery binding |
| Saved-card order checkout | Server policy check added before charging; existing provider idempotency/refund quarantine retained |
| Saved-card subscription payment | Server policy check added before charging |
| Existing order/subscription card payment | Server policy check added before payment attempt |
| COD | Verified Auth phone remains mandatory on direct/current/legacy order placement |
| Real or operational Sandbox charge | Not executed; tests use mocked provider only |

## Recovery and deployment boundaries

Migration `20261215120000_customer_contact_phone_signup.sql` is additive. Its rollback script first refuses when contact data or function dependencies exist; when clean it restores the old signup trigger semantics and profile bridge, retaining the view owner and grants before removing the helper/constraint/column. Rollback has not been run destructively. Forward repair is preferred.

Migration `20261215130000_customer_verification_policy.sql` is local-only. Its rollback script performs dependency preflight then raises an explicit forward-recovery exception rather than removing policy state or undoing active hooks. Restore any damaged checkout function from its latest source, preserving quote/revision, payment snapshot, RLS, owner, search path, and ACLs; reapply the policy hook and replay in isolation.

Neither migration has been applied to hosted Supabase. Hosted Auth settings, SMS, Edge deployment, and payment actions remain outside this task's authorization.

