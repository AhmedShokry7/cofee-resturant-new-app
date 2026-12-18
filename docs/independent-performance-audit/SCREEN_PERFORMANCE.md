# Screen Performance and Coverage Matrix

Route discovery was not completed in this run, so this matrix covers only the screens named in the brief.

| Screen | Static review | Runtime | Measured result | Primary bottleneck |
|---|---|---|---|---|
| Startup / splash | No | Partial | First frame median 1.69 s [M] | Unknown [U] |
| Home | No | Partial | Tab bar ≤6.9–8.0 s; product row ≤8.0–11.9 s [M, upper bound] | Sequenced reads [S] |
| Categories | No | No | Not measured | Unknown |
| Products | No | No | Not measured | Unknown |
| Cart | Switch only (`cart_cubit.dart:47`) [C] | No | Not measured | Unknown |
| Checkout | No | No | Not measured | Unknown |
| Orders, Profile, Admin app | No | No | Not measured | Unknown |

## Measured requests relevant to screens

- Categories read: TTFB 0.64–1.37 s [M, n=8]. This is the request Home most likely shares with Categories.
- Payload: 4,161 bytes for categories [M].

## Not measured

Images, widget rebuilds, raster and UI thread timings, dropped frames, memory, error states, pagination, and duplicate-request counts. These require DevTools on the profile build.
