# Production readiness scorecard — 2026-11-30

Scoring rubric: each category is scored 0–100 for completion of the requested acceptance criteria. Current, reproducible evidence earns credit; unverified critical behavior, skipped tests and mocks do not. Weighted total is a triage aid only; any mandatory gate failure means NO-GO.

| Category | Weight | Score | Weighted points | Evidence summary |
|---|---:|---:|---:|---|
| Customer Application | 15% | 35 | 5.25 | 1,463 local pass; 43 skipped; one duplicate-migration test failure; no fresh end-to-end device run |
| Admin Dashboard | 10% | 60 | 6.00 | 1,518 pass, 5 skipped; Web release built; manual routes/roles/CRUD incomplete; analysis warnings remain |
| Database & Backend | 15% | 15 | 2.25 | Historical snapshot only; no current schema verification or restorable backup |
| Security & Permissions | 15% | 20 | 3.00 | Narrow historical RLS checks; no full current policy/role/Edge audit |
| Business Logic | 10% | 30 | 3.00 | Unit coverage is broad; live checkout, delivery and accounting not reverified |
| Payments & Financial Integrity | 10% | 0 | 0.00 | No Moyasar test transaction or current financial E2E |
| Integration & End-to-End | 10% | 15 | 1.50 | Historical one-order UAT only; no current multi-system run |
| Performance & Stability | 5% | 0 | 0.00 | No measured benchmark/load/restore drill |
| UI/UX & Accessibility | 5% | 35 | 1.75 | Responsive widget coverage and successful web build; no complete screen/accessibility walkthrough |
| Deployment & Operations | 5% | 15 | 0.75 | Local Android/Web artifacts; commercial ID, backup/recovery, iOS and operational gates open |
| **Total** | **100%** |  | **23.50%** | **NO-GO** |

See [final report](FINAL_PRODUCTION_READINESS_REPORT.md) for calculations, independent scope decisions and owner actions.
