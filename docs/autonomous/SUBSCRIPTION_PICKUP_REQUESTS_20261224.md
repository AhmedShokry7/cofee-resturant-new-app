# Subscription pickup requests · 2026-12-24

## Delivered behavior

The customer asked to remove the description above the payment form and to
order products from an already-paid subscription without paying again.
Removed the top sandbox description from `CardPaymentPage`; existing decline
explanations and canonical payment verification remain. The previously pending
686 SAR attempt `6c699daa` was read back **captured**, server-verified, with its
subscription **active**. The older declined attempt remains failed.

Customer path: Settings → My subscription → active plan → **Order from your
subscription**. Choose an eligible branch, included products and quantities,
optionally add preparation notes, and send. The selected application branch is
the initial preference when eligible. Pickup is today when ready; the date is
provided and revalidated by the database in the branch timezone. There is no
phone-calendar authority, date picker or extra payment navigation in this flow.
Configured time slots for ordinary Checkout were not changed.

Admin path: Orders → **Subscription pickups**. A live, branch-scoped queue and
open-request tab count support pending → preparing → ready → collected, with
staff cancellation. The count remains independent of the selected status filter
and displays 100+ at the bounded page size. Existing sales Orders keep their
own data, permissions, failure state and actions.

Credits are reserved atomically at submission. Collection transfers exactly
that reservation to used credits and writes usage once. Customer cancellation
is allowed before preparation; an authorized employee can cancel any open
request and release its reservation. Collection requires the customer's random
pickup code, shown only on their ready ticket. Operators cannot retrieve it
through their queue, table reads or notifications.

The queue fulfils existing entitlements separately from new sales: it creates
no sales order, invoice, charge, revenue or stock movement. It retains the
existing QR redemption path and the same fungible credit/plan-product rules.
It does not activate the historical, blocked subscription-preorder sales-order
proposal or invent payment/tax treatment for it.

The client saves the immutable submission body/key by customer and subscription
before sending. Lost acknowledgements survive app restart; recovery resolves
the original request before resending the same key. Concurrent repository
instances share in-flight submissions. Definitive database rejection releases
the local intent; ambiguous transport outcomes keep it. Branch-response
generation guards prevent excluded or old-branch products returning.

## Production scope and recovery

Authorized target: `webzzasosevzymftgszn`. CLI-created migration
`20261224200938_subscription_pickup_requests.sql` applied once, ledger
**586 → 587**. This creates three RLS tables, one sequence, seven authenticated
RPCs, two private helpers, a notification trigger and one Realtime publication
entry. No existing function was replaced in Production. Parent/line tables are
read-only to customers/operators through RLS; all writes use guarded RPCs.

Preflight verified the target, exact ledger, absence of all new function and
relation names, and stable definitions/ACLs of five existing pricing,
authorization and subscription-consumption dependencies. Postflight matched all
nine new function hashes, owners, authority and search paths to isolated output;
verified RLS/grants/private-code access and Realtime; and rechecked all existing
dependency hashes/ACLs and business baselines unchanged.

Final Production baseline: subscriptions2, entitled26, used0, reserved0,
usage0, sales orders10, payment transactions9, pickup requests0. No synthetic
fixtures, actual preparation request or credit consumption was sent to
Production. Read-only owner-context RPCs returned both eligible branches with
three available included products each, available26/reserved0, and server date.

Evidence (ignored local files, no credentials printed):

- `.tmp/subreq24-backup.json`, `subreq24-deploy-preflight.json`,
  `subreq24-production-object-state.json`, `subreq24-deploy-postflight.json`,
  `subreq24-final-production-state.json`.
- `.tmp/subreq24-scoped-deploy.sql` records only this reviewed migration and its
  ledger entry/rollback inside one transaction, with lock/statement timeouts.
- Migration SHA256:
  `d8bdaacaf219bd8fe620bfb332aaffddf61a9d6794591a5660723ff5c1c06eac`.
- Recovery SHA256:
  `0f2626216c8c2a4c4a5c83cf172790e85db5a1aad6aead342cc26e72958cd313`.

The scoped recovery file drops only these new objects and **refuses if any
request exists**, including closed requests. Empty recovery/reapply was proved
before deployment; populated recovery refusal preserved requests/balances.
Once used, preserve history and roll forward. If necessary, disable only new
submissions by revoking authenticated EXECUTE on
`public.place_subscription_pickup_request(uuid,uuid,jsonb,text,date,text)`;
keep owner/staff reads, cancellation and collection available. Do not bypass
the populated guard, delete requests, restore whole financial tables, run blind
`db push`, or repair unrelated migration history.

Security advisors ran against the explicit Production ref: zero ERRORs,
672 WARN findings total. The seven in-scope findings are the intentional
authenticated SECURITY DEFINER RPC boundary. These RPCs need access to private
credit/authorization tables, have empty search paths, no anon/PUBLIC execute,
and explicit ownership, permission, branch and row-lock checks. Private helpers
and secret rows are not callable/readable by authenticated clients. No claim
that the whole existing database has no advisory warnings.

## Observed verification

- Customer **124 tests passed** in the final combined run:
  `.tmp/subreq24-final-customer-tests.log`. Covers repository durable recovery,
  owner isolation, duplicate taps/instances, malformed acknowledgement,
  quantities, same-row navigation without payment, branch filtering/races,
  partial history failure, cancellation, ready-code visibility, Arabic/dark/
  enlarged text, existing subscription/QR/realtime and payment regressions.
- Admin **41 tests passed** in the final run, including queue/repository/cubit,
  code-confirmation dialog disposal, read-only controls, independent status
  counts, Orders tap/swipe, existing Orders layout/state and both mandatory
  design-token ratchets: `.tmp/subreq24-final-admin-tests.log`.
- Scoped Customer/Admin analysis clean in their final logs. Customer Debug
  build35.9s; final Admin production Web build93.5s. Builds used the existing
  public-configuration preparation scripts, without provider/privileged keys.
- Installed Customer APK SHA256
  `cb2f5ad55ddcaf6405c39f3af5fae8167e7c9aec2d4513537ec7eac894047564`.
  Previous installed APK backed up at `.tmp/subreq24-before-installed.apk`,
  SHA256 `170dbfe49f71a1305ca1c79bad6dbd0a1f440b1ee139c49eed5bf3cca2274dd7`.
- Final Admin `build/web/main.dart.js` SHA256
  `ae63e4d3f7f56d6435394df852b64caa2f50816333861ad72af92a28331023f0`.
  The Web build is ready in `app/admin_app/build/web`; no public hosting target
  was deployed by this task.

PostgreSQL acceptance used a verified isolated portable PG17 cluster at
127.0.0.1:56824 under `.tmp/subreq24-replay/data`. Synthetic fixtures cover
owner/foreign branch RLS, plan products, raw-write/private-code denial,
read-only staff, anonymous grants, canonical immutable replay, malformed lines,
tomorrow/long-note/overspend rejection, allowed status transitions, incorrect
collection code, exact usage and cancellation, six deduplicated notifications,
and absence of financial/stock writes. Fixtures roll back.

Independent psql connections proved same-key reservation once, competing
different keys without overspend, QR versus app sharing the locked balance,
concurrent completion once, and cancel versus complete producing one correct
terminal state. Committed concurrency fixtures were removed only from the
verified isolated cluster. Final logs:
`.tmp/subreq24-exact-dependencies-test.log`, `subreq24-exact-concurrency.log`,
`subreq24-populated-recovery.log`, `subreq24-final-recovery.log`.

Full historical replay stopped at unrelated legacy-definition guard migration
`20261223130000_restore_role_permission_grant_guard_live_definition.sql`:
the clean baseline already has its modern body, whereas that guarded repair
expects Production's old body. Historical source was not changed. The new
migration was tested on the preceding isolated baseline with the exact live
authorization dependency and two notification-function definitions overlaid.
All five critical dependencies and all six relevant trigger/function hashes
then matched Production. Acceptance and concurrency were rerun successfully
with those exact definitions. Do not report a complete clean migration replay
as passing.

## Native and visual limits

ADB-tested the installed APK on `emulator-5554`, 1344×2992/DPR3, preserving the
session. Home retained Popular prices23/20/15 and an empty Cart. Active paid
plan displayed26 available/0 used/0 reserved. Opened the new form, selected
Iced White Mocha1 + Butter Croissant2 (remaining after request23), observed
enabled Send, changed Bathan → Abo and retained exactly those quantities with
the third product0. Returned without sending; balance stayed26/0. Force-stop/
relaunch and reopening restored Bathan preference, all quantities0, balance26,
and no prior request or accidental cart entry. Left the request form ready for
the customer, English/Light, with no draft quantity or note.

Native evidence: `.tmp/subreq24-native-active-plan-details.png`,
`subreq24-native-three-selected.png`, `subreq24-native-after-change-branch.png`,
`subreq24-native-reopened-pickup-ready.png/xml`. Some captures hit Launcher,
splash or non-idle loading and were not acceptance evidence; fresh settled
reads were used before subsequent actions.

Reviewed rendered customer EN/light form and ready AR/dark320px at1.5 text
scale, expanded1100px EN ticket, and Admin320px EN/light + AR/dark queue using
synthetic data and bundled fonts. The narrow Admin dropdown overflow found in
tests was fixed with expanded layout and recaptured. Initial Ahem-font captures
were replaced with loaded-font renders. Artifacts: `.tmp/subreq24-customer-*`
and `.tmp/subreq24-admin-*-narrow.png`.

The verified isolated PG cluster was stopped after the final checks;
`.tmp/subreq24-isolated-stop.log` records the shutdown. Other local clusters
and the Production service were not stopped.

No live customer-to-staff handover, real credit debit, push delivery or hosted
Admin deployment was attempted. Financial/state transitions were exercised
with synthetic isolated data. Final native process logged zero Flutter/
uncaught errors, four Debug skipped-frame notices, and one existing
`design.published_read` timeout; the saved design and functional pages stayed
available. Do not claim zero network failures or measured release performance.
