# Architecture audit

Status: in progress. Customer root composition is in lib/app.dart and lib/core/di/app_providers.dart; navigation is in lib/core/navigation/app_route_generator.dart. Scoped independent review found no confirmed defect in composition/routes and no direct Supabase calls in customer presentation. Review remains incomplete across all feature layers, error propagation, caches, async lifecycle, and testability. Avoid duplicating architecture. See RESUME_STATE.md.

