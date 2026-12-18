# Synthetic seed local rehearsal — 2026-12-09

Target for the eventual seed: existing Supabase project `webzzasosevzymftgszn`.
This rehearsal used only a local PostgreSQL 17.12 clone of the captured hosted
application schema (`seed_rehearsal_20261209` on port 55465). It did not write
to Supabase. Local-only fake Auth IDs were removed from the working directory
after SQL generation.

All five core phases, 1,040 local Auth placeholders, the people phase, all 20
order batches, image mapping, four engagement phases, carts/reviews/AI, ten
loyalty batches, and 12 payment batches committed successfully. A first local
people run showed missing role assignments because the clone lacked reference
roles; the seed now asserts 40 assignments, and the rehearsal was rerun with
the five supported staff role codes. The hosted database already has those
codes, but they must be checked again after reset.

| Relation/result | Local observed |
| --- | ---: |
| Synthetic orders and order items | 5,000 each |
| Synthetic product images mapped | 120 |
| Product reviews | 500 |
| In-app notifications | 5,000 |
| Loyalty transactions | 3,000 |
| Subscription plans | 15 |
| Customer subscriptions | 100 |
| Personal packages | 150 |
| Inert payment transactions | 3,000 |
| Staff role assignments | 40 |
| Bad order totals, missing items/tickets, bad loyalty balances | 0 |
| Payment status mismatches with linked order status | 0 |

The local notification channel configuration had no outbound URL rows, so it
did not prove transaction-scoped suppression for the hosted database. The
Storage upload route, Auth Admin API account creation, application screens,
and full 250-table feature coverage remain unverified. Generated payment rows
have no provider reference and do not represent real settlement. The current
hosted schema must be compared again after the pending migrations.

The first payment fixture draft assigned cash captures to some open and
cancelled orders. It was corrected before hosted use and rerun locally: only
completed orders have captured synthetic cash, cancelled orders have voided
synthetic sandbox entries, and other states have pending entries. The rerun
found zero status mismatches and 50 pending refund examples.
