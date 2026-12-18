# Standalone fresh-card eligibility correction

This package contains only the `payments.payment_methods.code='card'` configuration correction. It is independent of refund allocation, the Payment Control Center, and Edge Function deployment. It was applied to hosted Supabase on 15 December 2026 through the approved migration mechanism; do not rerun `apply.sql`.

## Read-only preflight evidence · 15 December 2026

- Project: `webzzasosevzymftgszn` (`ACTIVE_HEALTHY`, PostgreSQL 17.11.0.003).
- `card`: active/online, `requires_saved_card=true`, both timestamps `2026-10-14 21:32:15.592505+00`, untouched seeded-row fingerprint `eacd453daef743c6d6d142bbb2812306`.
- `mada`: active/online, `requires_saved_card=false`, fingerprint `8562eca5471a20d86cef7a05b577fe9c`.
- Migration history contains `20261214143850 / moyasar_guarded_payment_cutover_20261214`; it contained no `20261215020000` or matching standalone correction name at preflight.
- Deployed `moyasar-prepare-payment` is active v22 and enforces `requires_saved_card === true` before checkout proceeds.

## Preconditions

1. The one-row operation was separately approved.
2. The immediate read-only preflight matched the exact card and mada fingerprints, consolidated-cutover marker, and absence of an earlier standalone correction.
3. `apply.sql` ran as one bounded transaction through Supabase's migration mechanism and recorded `20261215094325 / moyasar_card_not_saved_only_by_default`.

## Post-deployment checks

- The approved migration mechanism registered `20261215094325 / moyasar_card_not_saved_only_by_default`. The local migration filename was aligned to that recorded version to prevent a future CLI push from treating the correction as pending again; the original `20261215020000` source is retained under `.tmp/payment-card-correction/`.
- `card.requires_saved_card=false`; captured `updated_at` is `2026-12-15 09:43:25.491593+00`. `mada` and all six other method rows match their pre-change fingerprints and timestamps.
- Public `payment_methods` Data API read returned HTTP 200 with the expected `card` and `mada` flags. Product, category, active-branch and published-design API reads also returned HTTP 200.
- `moyasar-prepare-payment` remains active v22 and enforces the flag; `moyasar-save-card` v16 and `moyasar-charge-saved-card` v22 remain active. No Edge function was deployed. The customer Sandbox APK is installed on the emulator but was not launched; no payment was submitted. Authenticated cart/quote runtime was not exercised.
- A point-in-time database snapshot showed six PostgREST sessions, zero active/idle-in-transaction sessions, zero lock waiters and zero transactions older than one minute. The sampled five-minute logs contained no PGRST003 or HTTP 504 markers.

## Conditional rollback

Use [rollback.sql](rollback.sql) only if the standalone correction itself causes a regression and the row is still unchanged since application. It is bounded, restores the original saved-card-only default, and aborts unless exactly one row matches the captured timestamp. It does not remove or alter migration history. Reapplication requires a new reviewed forward migration, never deletion of the ledger row.
