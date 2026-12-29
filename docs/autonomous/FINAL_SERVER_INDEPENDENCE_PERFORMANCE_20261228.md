# Native Google auth and performance continuation · 2026-12-28

## Current continuation (supersedes older access and performance gates below)

- The existing native Brave sessions open the Zurich Supabase project and its
  Google Auth provider. The old `settings/access-control` deep link returns
  404, while the project and provider themselves are accessible. Google is
  enabled, its masked secret remains present, and Skip nonce checks is on.
  A fresh provider navigation showed only the Zurich Web Client ID saved; the
  earlier four-client readback was stale. After the owner confirmed the exact
  access expansion, the legacy-project Web client was saved as a second ID.
  A fresh provider navigation read back both saved IDs, Web first. The planned
  iOS and Android platform IDs have not been added to this provider list.
- The signed-in owner Google account was added to the Zurich OAuth **Testing**
  audience and read back as `1 user (1 test, 0 other)`. External consent remains
  Testing. Real public homepage/privacy-policy URLs are still absent and Play
  App Signing SHA-1 is not available; neither blocks Android emulator testing
  with this test account and a locally signed debug APK.
- Android `AccountManager` now reports one Google account. The original Zurich
  Web server client failed in Credential Manager with `28444`. A diagnostic
  using the legacy-project Web client passed native account selection and
  reached Zurich Auth, whose log recorded HTTP 400 `Unacceptable audience in
  id token`. After that exact audience was saved in Zurich, the real Android
  build completed native account selection, opened signed-in Home/profile,
  restored the session after force-stop and relaunch, and returned to Sign In
  through the app's logout control. The app's Supabase origin is Zurich.
  Physical iOS success awaits a device and build host.
- The no-wipe emulator reboot at its original 1344x2992, 480 dpi display had
  shown a System UI ANR. A temporary 720x1600, 280 dpi override made account
  setup and testing responsive. After the native test, the original size and
  density were restored and read back. Credentials were entered only in
  Android's own UI; no credential was read or entered by this workspace.
- A new authenticated Zurich workstation benchmark used three warmups and 30
  calls per endpoint. The default `catalog-search` route measured p50/p95
  **1070.0/2445.6 ms**. Supabase Edge logs put it in `ap-south-1` while its
  sequential Auth/quota/search calls used the Zurich database in
  `eu-central-2`. Direct read-only search SQL had p50/p95 **160.2/175.9 ms**
  over 10 samples; a representative function scan took 110 ms. These indicate
  network hops were the dominant search delay, not an index deficiency.
- The supported `forceFunctionRegion=eu-central-2` query parameter routed all
  30 authenticated calls to Zurich. On the same workstation workload,
  search p50/p95 measured **303.8/632.9 ms**, with the response body hash
  matching the default route. The Customer repository now sends that query
  parameter without an `x-region` header, preserving the function's current
  browser CORS behavior. This is a matched workstation HTTP comparison; it
  does not establish emulator or physical-device p95.
- On the same workstation, Admin dashboard RPC p50/p95 was **200.5/231.9 ms**,
  orders **183.5/235.3 ms**, and pickup schedules **167.6/216.9 ms** (30
  authenticated samples each). The Admin Orders cubit now starts its first
  independent order and branch reads together. The focused concurrency and
  order-loading tests passed 14/14. Admin RPC timings and the previous emulator
  RPC timings are different surfaces; there is no claimed screen-level
  before/after for this cubit change.
- Focused Customer search tests passed 11/11; targeted Customer and Admin
  analysis found no issues. No production schema migration or Edge deployment
  occurred because the production recovery prerequisites remain unverified.
  Temporary Customer/Admin test-password define files were removed; the
  legitimate private configuration and recovery backups were preserved.
- The Customer AAB and Web releases were rebuilt after the Android native
  client fix and staged as `-v3` under
  `.tmp/supabase-migration/final-release/`; unchanged Admin Web remains `-v2`.
  Customer AAB: 82,696,105 bytes, SHA-256
  `DBD6ECE74B75CF1FD3D59460DD2C815BD16F5D3809F316487641745A1CC18901`;
  `jarsigner -verify` passed and its signer SHA-1 matches the recorded
  production key. Customer Web `main.dart.js` SHA-256 is
  `FF6B179269B76CAB732877FBFCA59CA8B8C6399D7707091E64EF9AF8A4A173C6`;
  Admin Web is
  `D1CE26F2EFF12EA00CB86CB8608EC8BBCF259C93DC9A74064EC36CBDC5AB918C`.
  The AAB and both Web JS bundles contain Zurich and no Seoul project ref;
  the AAB contains Android's approved Web audience. The Customer bundles
  contain the search region parameter. An earlier scan of 10,424 Git-visible,
  log and `-v2` staged-artifact files (including AAB entries and one
  active PostgreSQL log read separately) found no match for either temporary
  test password. The `.tmp` directory is Git ignored and both temporary
  password-bearing define files are absent. The Google configuration tests
  passed 18/18 after the live Android fix. Moyasar Live remains
  disabled; Apple Pay's merchant
  identifier and physical iOS verification remain open. No app was published
  and no real financial charge was attempted.
- The first post-fix AAB attempt failed because the generated Flutter plugin
  registrant listed the test-only `integration_test` plugin while the release
  Java classpath omitted it. The immediate retry, with no concurrent workspace
  edits, completed successfully; the staged `-v3` AAB is from that passing
  run. The new AAB passed non-strict `jarsigner -verify`, signer SHA-1, and
  Zurich/Seoul/Android-audience content checks. The Customer Web JS hash is
  unchanged from `-v2`; the new Android-only branch was removed by Web build
  optimization. The config-generator regression check passed 40/40 and
  targeted Google analysis found no issues.

## Previous finalization update · 2026-12-29

### Zurich-only runtime enforcement

- Customer and Admin now validate the configured Supabase origin before any
  client or HTTP transport is created. Only
  `https://rvmrcmxktkfjaknohopv.supabase.co` is accepted; Customer read-replica
  overrides are also restricted to that origin.
- Targeted Customer and Admin guard tests passed with a Seoul URL build
  override. Both proved initialization fails before an HTTP client is created.
- An authenticated Customer integration test signed into the existing Zurich
  test account, read public categories, signed out, and directed any Seoul
  project host to a dead local proxy. It passed 1/1; Zurich was observed and
  no Seoul host was attempted. Evidence is in
  the test
  `test/integration/zurich_server_independence_test.dart`.
- The authenticated Admin integration probe now signs into Zurich with the
  existing Zurich-only staff test identity, verifies the staff session and
  dashboard read, routes the Seoul hostname to a dead local proxy, observes no
  Seoul request, then signs out. It passed 1/1 in
  `app/admin_app/integration_test/zurich_server_independence_test.dart`.
- The authenticated Customer Seoul-blocked probe also passed 1/1. Together
  with both pre-client origin guards, migration and server-independence work
  is closed. No migration audit or full regression suite was repeated.

### Customer and Admin profile sweeps

- Profile-mode Android emulator sweeps completed 53 Customer routes and 46
  Admin destinations, with zero parse failures. Raw route summaries are
  `.tmp/performance/20261229/customer.csv` and
  `.tmp/performance/20261229/admin.csv`; full frame data is in their adjacent
  JSON files. These are offline preview/synthetic staff measurements, not
  populated-backend performance acceptance runs. Five navigation observations
  per route are exploratory. Raster frame arrays include warm-up and animation
  frames and do not represent dropped-frame percentages.
- Customer's largest recorded raster p95 values were welcome 129.776 ms,
  bundles 94.290 ms, order details 92.308 ms, product details 89.464 ms, and
  email OTP 99.952 ms. Add-card navigation p50/p95 was 49.789/70.617 ms;
  email-OTP navigation p95 was 251.877 ms. Maximum observed RSS was about
  353 MB.
- Admin's largest recorded raster p95 values were appearance 88.574 ms, HR
  leave 65.016 ms, bundles 57.128 ms, event requests 56.070 ms, and More
  54.065 ms. Maximum observed RSS was about 366 MB. The synthetic disconnected
  repositories captured StateErrors on traversed screens; these are probe
  error-state observations, not evidence of production Admin failures.
- Existing Zurich authenticated repository timings remain the measured
  network baseline: Customer featured products p95 348.7 ms, search p95
  3061.4 ms, Admin dashboard p95 1034.7 ms, and Admin orders p95 1609.6 ms.
  No query plan or comparable authenticated Seoul workload was collected.

### Measured optimizations already present

- Customer's bounded LRU cache validates only the requested cache entry on a
  hit. The recorded 512-entry AOT microbenchmark p50 moved from 2.0601 µs to
  0.0925 µs per read. This is a lookup microbenchmark, not a screen-frame
  measurement. See `docs/autonomous/PERFORMANCE_EXECUTION_20261226.md`.
- Admin Orders starts independent orders/avatar and pickup-schedule reads in
  parallel. In the recorded Android Profile synthetic-transport run, p50 moved
  from 90.395 ms to 42.709 ms, p95 from 98.246 ms to 45.024 ms, and p99 from
  101.486 ms to 45.614 ms. No backend requests were made in that benchmark.
- Focused Android Profile emulator capture of Customer Add Card (same route,
  five navigations before and after) measured raster p95 **118.291 → 58.810
  ms**, p90 **92.263 → 40.744 ms**, and p50 **30.416 → 18.917 ms**. Navigation
  p50/p95 moved **132.234/275.930 → 48.119/105.927 ms**; UI p95 moved
  **48.249 → 18.269 ms**. The static card is isolated from its constant shadow
  and animated transform work. Captures had 105 and 168 frame samples,
  respectively, and no probe errors.
- Focused Product Details captures measured raster p50/p90 **21.780/73.720 →
  17.689/51.876 ms**, UI p95 **48.590 → 25.122 ms**, and navigation p95
  **118.641 → 79.316 ms**. Raster p95 stayed flat within emulator noise
  (**97.535 → 99.438 ms**); it is not claimed as an improvement. A first
  post-change run had a 177.741 ms p95 outlier, so the route was measured once
  more before recording the repeat. The hero image now repaints independently
  from its parallax transform. The welcome hero also has a repaint boundary,
  based on the route sweep's elevated raster samples; no isolated before/after
  claim is made for that route.
- These are profile-mode Android emulator measurements of the offline
  preview/synthetic flow, not representative-device or populated-backend
  acceptance results. Frame arrays include animation and warm-up samples.
- The focused render changes are limited to the measured Add Card and Product
  Details paths plus the welcome hero boundary indicated by the route sweep.
  No unrelated screen was redesigned; frame-tail noise and the synthetic
  workload remain explicit limitations.

### Earlier Zurich access observation and owner action (superseded)

- The exact [Zurich access-control page](https://supabase.com/dashboard/project/rvmrcmxktkfjaknohopv/settings/access-control)
  opened in the authorized native browser and redirected to Organizations with
  “You do not have access to this project.” No membership or setting changed.
- Grant the signed-in account project-scoped **Administrator** access to
  Zurich project `rvmrcmxktkfjaknohopv` only, with organization scope set to
  **No access** and all other projects unselected. Supabase documents that
  project-scoped roles require Team or Enterprise. If the Zurich organization
  cannot grant that role, provide a Zurich-project-scoped fine-grained token
  through `SUPABASE_ACCESS_TOKEN` with `auth_config_read`, `auth_config_write`,
  and `project_admin_write`; never send the token in chat.
- After access is available, set and read back the Zurich Google provider
  client list with the Zurich Web client first, then Zurich iOS and the
  existing Android debug/release clients. Enable the already user-approved
  Skip Nonce Check setting. Then test the native token/session flow.
- The Google OAuth consent screen is Testing with zero test users. For an
  actual Google account test, add the owner's chosen test Google account to
  the allow-list. For public availability, the owner must also supply the real
  homepage and privacy-policy URLs, complete Branding, and publish consent.
  Obtain and add the Google Play App Signing SHA-1 after the app exists in the
  owner's Play Console. Neither legal URLs nor the Play fingerprint were
  present in the workspace.
- Consolidated owner action: grant the already-authorized Codex account
  Zurich-only project-scoped **Administrator** access at the linked page above
  (organization **No access**, no other project selected). If the plan cannot
  grant project roles, create a Zurich-scoped fine-grained token with only
  `auth_config_read`, `auth_config_write`, and `project_admin_write`, and keep
  it in the local environment rather than chat. Also add the intended Google
  test account to the Zurich OAuth Testing audience and provide the real
  homepage/privacy-policy URLs. The owner can add the Play App Signing SHA-1
  from Play Console after an app listing exists; iOS success still needs a
  physical iOS device. Once access is granted, the remaining provider/client
  setup, read-back, and tests are executable by this workspace.
- Supabase's current documentation describes project-scoped roles and the
  Google native Flutter ID-token flow, including accepted client-ID ordering
  and the nonce setting:
  [Access Control](https://supabase.com/docs/guides/platform/access-control),
  [Google sign-in](https://supabase.com/docs/guides/auth/social-sign-in/auth-google).

## Earlier Native Google Sign-In checkpoint (superseded where noted above)

- The mobile implementation remains native: Flutter uses `google_sign_in` and
  passes Google's ID/access tokens to Supabase `signInWithIdToken`. Web keeps
  Supabase's PKCE OAuth flow. No mobile browser OAuth fallback was added.
- Android application ID is `com.example.new_coffee`; iOS bundle ID is
  `com.newcoffee.customer`. Neither the package name nor signing keys changed.
- Zurich Google Cloud project `new-coffee-zurich` has the Web client and the
  iOS client. Public GET-only probing confirmed the Web client and the Zurich
  Supabase callback.
- The current Android debug and local release SHA-1 fingerprints match the
  existing Android OAuth client IDs recorded in `tool/google_sign_in_setup.json`.
  Google rejected duplicate creation in Zurich for those exact package/SHA-1
  pairs. Firebase documents reuse of an existing client ID for Google Sign-In;
  Supabase accepts multiple Google client IDs with the Web client first. This
  avoids changing the old Google Cloud project and does not depend on the old
  Seoul Supabase project.
- The Zurich Supabase provider's accepted client IDs have not been read back.
  The intended list is the Zurich Web ID first, Zurich iOS ID, then the
  existing Android debug and local-release IDs. The user authorized enabling
  `Skip Nonce Check`, but neither that setting nor the client list can be
  changed through the current dashboard account. The least dashboard role
  that can write project Auth configuration is Administrator scoped only to
  `rvmrcmxktkfjaknohopv`. A fine-grained Management API token needs
  `auth_config_read`, `auth_config_write`, and `project_admin_write` for
  read-back plus update; a Developer project role cannot change project
  settings.
- The Zurich Google OAuth consent screen is External + Testing with zero test
  users. Google disables **Publish app** until a real public home-page URL and
  privacy-policy URL are supplied on Branding. Those URLs are not present in
  the repository; no legal or product URLs were invented. The current app is
  therefore restricted to listed test users until the consent screen is
  completed and published.
- Play App Signing SHA-1 is unknown. The available Play Console account is at
  developer-account creation and has no app listing or App Integrity page.
  Local release signing is not a substitute for the Play App Signing key.
- The Android debug APK built successfully and was installed on
  `emulator-5554`. Tapping Google opened Google's native MinuteMaid sign-in UI.
  The emulator had zero Google accounts, so Google offered to add an account.
  Cancelling returned to the app and created no Supabase session. This verifies
  native SDK invocation and cancellation recovery, but not account selection,
  token exchange, session restore, or successful logout on a real Google
  account.
- iOS native login was not run because no iOS device/build host was available.
  Web login was not completed with a customer account. No account or customer
  identity was created in this continuation.

## Verification observed

- `flutter build apk --debug --dart-define-from-file=.env.flutter.json` —
  passed; APK at `build/app/outputs/flutter-apk/app-debug.apk`.
- Focused auth/platform/session tests — 92/92 passed. Covered native Google
  SDK wiring, token submission, identity linking, session storage/restoration,
  sign-out, and error handling.
- `flutter analyze` on the changed auth/configuration files — no issues.
- `dart run tool/check_google_sign_in_config.dart --probe` — both public Web
  client/callback checks passed. Four of 13 checks remain blocked or
  unverified: Play App Signing SHA-1, Zurich provider client-ID read-back,
  external consent publication, and the authorized nonce setting's read-back.
  This nonzero exit reports configuration gates, not a Dart test failure.
- Android local debug and release SHA-1 values were previously compared to the
  Gradle signing task and matched. No Play SHA-1 was available.
- Admin identity/order/delivery targeted tests ran: 20 passed; the existing
  delivery mobile golden still differs by 11.49% (37,823 pixels). No golden was
  regenerated. Customer auth tests passed; this continuation did not rerun the
  full Customer or Admin test suites.
- `git diff --check` reported no whitespace errors.
- The latest Admin full suite completed once: **1,977 passed, 5 skipped, 0
  failed**. The one Customer full suite completed before the golden correction:
  **2,108 passed, 44 skipped, 1 failed**. The remaining Product Details
  Classic/Modern golden test now passes **1/1** after the reviewed baseline
  update; no full Customer suite was repeated.
- Final targeted analysis passed for the changed Admin Dart files and the
  Customer runtime-probe file. The release AAB built successfully at
  82,694,923 bytes; `jarsigner` verified it and its signer SHA-1 matched the
  recorded production release key. Customer and Admin Web release builds also
  passed; their staged JS bundles contain no Seoul Supabase project reference.
  Current hashes and artifact paths are in
  `.tmp/supabase-migration/final-release/manifest.json`.

## Earlier performance evidence and remaining scope

- Existing matched public catalog benchmark: same 4,831-byte, 20-product
  response, n=100. Zurich p50/p95/p99 was 381.793/661.607/812.657 ms versus
  frozen Seoul 1,092.295/1,700.051/1,881.741 ms (65.0%/61.1%/56.8% lower).
- Existing authenticated Zurich repository benchmark, Android emulator,
  3 warmups and n=30: Customer featured products p95 348.692 ms; Customer
  search p95 3,061.448 ms; Admin dashboard p95 1,034.731 ms; Admin orders p95
  1,609.600 ms. Search and Admin tails remain open; no equivalent authenticated
  Seoul workload or Zurich query plan was available for comparison.
- Earlier measured local optimizations remain recorded in
  `PERFORMANCE_EXECUTION_20261226.md`: O(1) cache-hit validation and parallel
  independent Admin order/pickup reads. The latter measured p50 90.395 to
  42.709 ms in an Android profile build with synthetic 40 ms transports; it is
  not backend or full-screen evidence.
- Full coverage of the requested Customer/Admin screen matrix, representative
  release-device frame/memory measurements, cold/warm startup, image decode,
  and concurrent authenticated workloads remains incomplete. Do not report a
  broad application performance pass from the API benchmark alone.
- No Supabase CLI, Firebase CLI, or `gcloud` executable is installed. The
  current Supabase dashboard account cannot access Zurich provider settings.
  No database migration or production function deployment was attempted.

## Earlier next steps (superseded where noted above)

1. On the Zurich Supabase Google provider, set the accepted client IDs to Web
   first, then iOS and the existing Android debug/release IDs; enable the
   user-authorized Skip Nonce Check; read both values back. Then sign in with a
   real Google account and verify session restore, logout, cancellation, and
   recovery.
2. Supply the genuine public home-page and privacy-policy URLs for the OAuth
   Branding page, then publish the External consent screen. If the account
   remains in Testing, add only explicitly authorized test users.
3. Obtain the Play App Signing SHA-1 from the app owner's Google Play Console,
   register/reuse that Android client and add its ID to Zurich's accepted list.
4. Run native iOS login on a physical device and complete Web Google login.
5. Continue the authenticated Customer/Admin profile/release performance
   matrix, investigate slow search/Admin p95 with Zurich query plans, and
   resolve the existing golden mismatches without replacing baselines blindly.

