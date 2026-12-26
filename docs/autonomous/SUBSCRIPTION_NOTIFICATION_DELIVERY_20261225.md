# Subscription pickup notification delivery · 2026-12-25

Read-only production check for `SUB-1` on `webzzasosevzymftgszn`:
- Pickup is `completed`; an in-app `system` notification for `completed` exists and `is_read=false`. The system notification preference is enabled, so it is available in the customer Notifications page.
- Push preference is `false`. Three device registrations exist, but every recorded push attempt for this request is `skipped` (including the completed notice). This is why the customer received no phone alert; it is an account opt-in state, not a missing pickup notification row.
- No production rows/settings were changed and no notification was resent. Customer can enable phone alerts in app Settings → Notifications; the next eligible event can then use Push. Verify OS permission if enabling remains ineffective.
- No code change or test/build was needed for this diagnosis. The existing production recovery safeguard remains: do not mutate/deploy until backup and recovery are verified.

## Customer navigation after collection
When the live pickup history changes the customer's active ticket from an open status to completed, the pickup page now returns 	rue to the subscription details route. The details route reloads the subscription from Supabase and shows the existing collected/credits-used confirmation. preparing and eady remain on the ticket page. Dart formatting completed. Targeted lutter analyze was started but produced no result after about a minute and was interrupted; no tests were run.

## Subscription requests missing from Kitchen · 2026-12-25

Root cause: customer subscription pickup requests are stored in `public.subscription_pickup_requests`; the Kitchen board reads only `kitchen.tickets`, which are created only for ordinary `orders.orders`. Admin Orders had a separate live Subscription pickups tab, so the request was recorded but never appeared on the Kitchen screen.

Local fix prepared: Kitchen now has a live Subscription pickups tab reusing the existing request queue and its collection-code/QR flow. Branch-scoped kitchen managers can advance pending → preparing → ready → completed; cancellation remains Orders-only. Migration `20261225040000_kitchen_subscription_pickup_queue.sql` updates the existing RPC authorization while preserving QR validation and atomic credit deduction. The UI and migration are not deployed to Production: recovery/backup safeguards remain unverified. A Kitchen-role client needs this migration before its new actions can succeed. Formatting and `git diff --check` completed; targeted Admin Flutter analysis passed. Tests were not run.
