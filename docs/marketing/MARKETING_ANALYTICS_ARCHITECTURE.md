# Analytics and attribution architecture

## Current foundation
`marketing.events` stores deduplicable first-party events with user, branch, campaign, channel, purpose, event time, properties, and source. `record_customer_event` rejects client purchase events. `record_verified_purchase` is service-role-only and inserts only for completed orders, with a unique order event index. `analytics_summary` reports first-party event counts and completed-order revenue tied to campaign IDs.

## Metric policy
No spend, ROAS, CAC, audience reach, opens, or provider-reported conversions are invented. The UI marks unavailable metrics as unavailable until their source exists. Completed New Coffee orders are distinct from provider-reported conversions.

## Remaining pipeline
Add customer-app event calls with consent and event UUID dedupe; capture validated UTM/deep-link attribution; define first/last-touch and attribution windows; add touchpoint/conversion tables; ingest provider metrics with sync timestamps; compute conversion funnels, cohorts, retention, channel and branch breakdowns; expose comparison periods. Add retention/privacy policies and database integration tests before production use.
