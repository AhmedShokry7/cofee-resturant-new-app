# Independent Performance Audit: Executive Summary

**Status: PARTIAL.** Read-only audit. Stopped at the owner's request before the source trace, screen-by-screen runtime coverage, database diagnostics, and DevTools frame profiling were finished.

**Legend:** [M] measured in this audit · [C] confirmed by source or configuration evidence · [S] suspected, not yet traced · [U] unverified · [E] estimate derived from measurements, not measured directly.

## Answers

1. **Why is the app slow?** Visible content appears several seconds after the first frame. On the Android emulator, the first frame took a median of 1.69 s [M], while the tab bar and first product row were visible at 6.9–11.9 s [M, upper bounds]. Each catalogue read from the test host costs 0.64–1.37 s of TTFB [M]. The app appears to wait on several of these reads in sequence before it shows content [S].
2. **Biggest confirmed bottleneck?** The gap between first frame and first real content, about 5–10 s [M, upper bound]. The cause is client-side orchestration of network reads [S], which is not yet traced.
3. **Responsible architectural decisions?** [S] A startup sequence that gates visible content on network reads; no persistent cache-first rendering; no edge caching of catalogue responses (confirmed: `CF-Cache-Status: DYNAMIC`) [M]. None of these is confirmed in source yet.
4. **Exact files and functions to correct?** Only configuration is confirmed: `lib/core/config/app_config.dart` lines 29, 35, 43, 55, 63, and `lib/features/cart/presentation/manager/cart/cart_cubit.dart` line 47 [C]. The startup and Cubit functions have not been traced. See `ROOT_CAUSES.md`.
5. **Frontend or backend?** Measured latency is mostly outside the app's control: about 0.35 s per request before any database work [M]. The larger delay is client-side sequencing [S]. Payload size and database CPU are not the problem: the sampled catalogue response is 4,161 bytes [M], and database execution time was not measured.
6. **Which requests are unnecessary?** Not enumerated. No request trace was captured. Earlier reports of checkout initialization during Home startup are [U].
7. **Why does data take so long to appear?** Three factors: a per-request floor of about 0.35 s [M]; catalogue reads of 0.64–1.37 s [M]; and reads that appear to run in sequence and are not shown from cache [S].
8. **Can the current architecture reach professional performance?** [E] Probably, for the catalogue and Home path, through batching, cache-first rendering, and parallel or deferred non-critical work. The evidence does not justify a rewrite.
9. **What to correct first?** P0 items in `OPTIMIZATION_PLAN.md`: trace and shorten the startup critical path, render cached content first, and batch Home reads.
10. **Realistic improvement?** [E] Time to first content from about 7–12 s to about 2–3 s cold, and under 1 s warm. These are targets, not measurements.

## Coverage

- Measured at runtime: cold start on one emulator, Home partial (tab bar and product row), and six endpoint types from the test host.
- Not measured: Categories, Products, Cart, Checkout, Orders, Admin web app, Edge Functions, Storage, Realtime, database statistics, DevTools frame data, memory, and image decoding.

## Caveats

- The emulator is an x86_64 Android 17 (API 37) virtual device. Its results are not production-device results.
- The measured profile APK was built from a working tree with 26 uncommitted modifications under `lib` and `pubspec.yaml`. Its results describe that tree.
- The earlier 57,496 cart-conflict statistic is an **unresolved discrepancy**. It was not verified in this audit (see `DATABASE_ANALYSIS.md`).
