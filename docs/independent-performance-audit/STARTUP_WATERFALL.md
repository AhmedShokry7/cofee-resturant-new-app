# Startup Waterfall

## Measured (profile APK, Android 17 emulator, cold start)

| Milestone | Measurement | Basis |
|---|---|---|
| Activity launch, first frame (`TotalTime`) | median 1,690 ms (min 1,570; max 4,514; n=5) | `am start -W -S`, process absent before each run [M] |
| Tab bar visible | ≤6,894–8,037 ms (n=3) | UI-dump polling, ~5 s resolution [M, upper bound] |
| First product "Add to cart" visible | ≤8,037–11,868 ms (n=3) | UI-dump polling [M, upper bound] |

Excluded: the first batch, which reported `TotalTime 0` (activity still running) and 6,726 / 2,610 ms right after installation. The fresh-install timings are not comparable.

## Gap to attribute

From first frame (1.7 s median) to product visibility (up to ~12 s): about 5–10 s [M, upper bound]. Attribution, in order of likelihood:

1. Sequential network reads: about 0.35 s floor plus 0.6–1.3 s per catalogue read [M]. Four sequential reads would cost about 2.5–5 s [E].
2. Device and emulator initialization, plugin startup, and JSON decoding: not measured [U].
3. Rendering after data arrives: not measured [U].

## Code path (not traced)

The following steps must be traced from source before any change: `lib/main.dart` initialization, splash, session restoration and refresh, global providers, Cubit constructors, branch selection, published-design load, remote configuration, products and categories, cart and checkout initialization, notifications, location services, background requests. None of these was read in this run [U].

## Unnecessary startup dependencies

Not confirmed in this run. Candidates to verify: Checkout initialization on Home, and Realtime or notification setup before first content [S].
