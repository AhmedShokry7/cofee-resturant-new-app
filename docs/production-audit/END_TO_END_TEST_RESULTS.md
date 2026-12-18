# End-to-end test results — 2026-11-30

No Phase 5 live end-to-end scenario was executed because the shared TEST database was not changed and no restorable backup/isolated replay environment was established. Local unit/widget/contract tests are not counted as live integrations.

| Scenario | Phase 5 outcome | Evidence/limitation |
|---|---|---|
| Pickup order | Not run | Historical Phase 3 single unpaid, canceled pickup order is recorded in `TEST_ORDER_UAT_PLAN.md`; not repeated |
| Delivery order | Not run | Migrations 297/298 and server-side coverage/fee snapshots not checked live |
| Moyasar TEST payment | Not run | TEST mode credential identity not established; no payment request sent |
| Product create/image/options/archive | Not run live | Historical test runs in Phase 3; no repeat in this phase |
| Subscription lifecycle | Not run | No test subscription created or paid |
| POS sale/invoice/report | Not run | No sale or fiscal invoice submitted |
| Staff invitation/permissions | Not run | No invitation created; cross-branch permissions not rechecked |
| Coupon/loyalty | Not run | No redemption or points mutation |
| Account lifecycle/deletion | Not run live | Local tests only; no test account created/deleted |

Historical live order evidence is not cumulative authorization for new payments or database mutations. No Phase 5 records or storage objects were created, so this phase has no cleanup actions.
