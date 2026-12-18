# Architecture Review (Partial)

Only the items below were reviewed. Dependency injection, feature modules, repositories, Edge Functions, Realtime, background services, navigation, and the Admin app were **not reviewed in this run** [U].

## Confirmed

- **Configuration is compile-time.** `lib/core/config/app_config.dart`:
  - Lines 29–33: `supabaseUrl` from `String.fromEnvironment('SUPABASE_URL')`, default `SupabasePublicConfig.url`.
  - Lines 35–39: `supabasePublishableKey` from `String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY')`, default `SupabasePublicConfig.publishableKey`.
  - Lines 43–45: `supabaseReadUrl` from `SUPABASE_READ_URL`, default `''`. Line 47 defines `hasReadReplica`.
  - Lines 55, 63: `passwordRecoveryRedirect` and `googleServerClientId`, also compile-time.
- **No read replica in the measured build.** `.env.flutter.json` contains no `SUPABASE_READ_URL`, so `hasReadReplica` is false and all reads use the primary. Measured impact: not measured [C].
- **Cart server writes have a build-time switch.** `lib/features/cart/presentation/manager/cart/cart_cubit.dart:47` sets `_serverWritesEnabled = !const bool.fromEnvironment(...)`. The runtime behaviour of that flag was not traced [C for the switch, U for its effect].
- **Build defines in use** (names only): `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `GOOGLE_SERVER_CLIENT_ID`, `MOYASAR_PUBLISHABLE_KEY`, `MOYASAR_MODE`, `USE_MOYASAR`, `MOYASAR_STC_PAY_ENABLED`, `MOYASAR_ENABLED_PAYMENT_METHODS`. Values were not recorded.
- **Payment configuration** is read from compile-time defines in `lib/features/payment/data/moyasar_checkout_config.dart:4`.

## Observations

- Build-time configuration means any change to a backend endpoint needs a rebuild. This is a maintenance cost, not a performance cost.
- Configuration plumbing for a read replica exists but is unused in this build. This adds code paths without a measured benefit.

## Not reviewed

- Dependency injection and the startup graph (see `STARTUP_WATERFALL.md`).
- Cubit constructors and their request triggers.
- Repository and data-source layering.
- Realtime subscriptions and background services.
