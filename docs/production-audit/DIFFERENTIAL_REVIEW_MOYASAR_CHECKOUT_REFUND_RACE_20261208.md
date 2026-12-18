# Differential Security Review: Moyasar Checkout Refund Claim

## Scope

Forward migration `20261208180000_moyasar_checkout_refund_claim.sql`, checkout preparation/saved-card guards, and the Moyasar verification and webhook handlers. Reviewed against the current checkout finalizer, refund RPC boundary, provider verification flow, and local test harness. No UI files or historical migrations are in scope.

## Finding and remediation

The prior verification error path read `captured` with no `order_id`, then made an external full-refund request without claiming the intent. A concurrent finalizer could commit the paid order after that read and before the refund, leaving a paid order backed by a refunded provider payment. The unconditional REST status patch also lacked a row-lock transition.

The new service-role-only claim RPC locks and changes only `captured` + no-order intents to `refunding`. The finalizer's existing state precondition rejects that state. A separate locked completion RPC allows only `refunding` + no-order to become `refunded`, and only after the provider reports the complete expected refund. Public, anon, and authenticated execute rights are revoked. Repeated claim calls cannot reacquire a claim; completion is idempotent only for an already-refunded intent.

The verify and signed-webhook paths query Moyasar before settlement. A claimed intent never re-enters finalization and never issues another refund request. Checkout preparation and saved-card charging retain the active idempotency key while refunding and return a conflict instead of creating another charge. The historical key index and status check are changed transactionally in a forward migration.

## Verification

- Focused Deno verification/webhook/checkout-preparation/saved-card tests: 12/12.
- Complete Edge Function test suite: 349/349.
- Rollback-only SQL RPC authorization/state contract passed in isolated PostgreSQL.
- Two-session PostgreSQL check proved a finalizer holding the intent row lock commits first and the waiting refund claim returns false; no refund state or fixture residue remained.
- Clean isolated PostgreSQL 17.12 replay passed 460 migration files, 35 schema assertions, 43 SQL behavior contracts, and 5 multi-session tests with zero failures. Transcript hash: `26DA63FF3909061F42AA4A541B27853FEB4719C6E8798182E64BE92ED74895DA`.

## Remaining operational risk

An ambiguous provider timeout or incomplete refund remains in `refunding`, safely preventing order finalization and duplicate checkout. No automatic second refund or claim release is performed because the provider side effect may have succeeded after a timeout. Operations must reconcile the payment with Moyasar before any future recovery action. Deployed provider/webhook behavior and the hosted database ACL/RPC surface remain unverified because the existing authenticated access and tested-restore gate is unchanged. No remote migration, deployment, or business-data mutation occurred.
