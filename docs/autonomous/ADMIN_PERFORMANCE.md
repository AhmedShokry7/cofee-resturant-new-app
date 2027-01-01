# Admin application performance measurements

## Windows application journey, 2027-01-01

The follow-up uses a real saved Windows session and the normal Admin entry point under Flutter Profile. The optional tool/performance/windows_live.dart records numeric process timings, working set, frame timings and fixed state labels in admin-profile-<pid>.jsonl under the system temporary directory. It does not log tokens, form values, customer records or product names. Run only with an authorized session. No password timing is inferred from session restoration.

For an instrumented build, use the same authorized client configuration as for the normal app and target tool/performance/windows_live.dart. Set ADMIN_PROFILE_NAVIGATION=1 in the launched process for the read-only journey. With that flag, ADMIN_PROFILE_SEARCH=1 selects the five-query fixture instead, or ADMIN_PROFILE_SCROLL=1 selects three down/up cycles on the product list. Remove the flags after use. The normal application entry point does not run these probes.

Times start in Dart. Navigation starts immediately before the normal shell selection callback and ends on Flutter frame submission. It excludes later asynchronous loading and display presentation. Frame timings use build and raster separately, in microseconds. An over-budget frame has either duration above 16.67 ms. RSS is sampled process memory, not Dart heap or a leak diagnosis. Budget statistics include frames reported in batches during the journey, including late callbacks.

An isolated disconnected navigation probe generated StateErrors and was excluded. The live baseline and a candidate permission-filter cache were run in alternating order A-B-B-A. Each process visited products, customers, inventory, stock movements, categories, More and dashboard three times. The candidate increased median navigation from 31.484 to 34.044 ms across 42 selections per variant. The cache was removed. No change to access control was retained.

### Alternating live navigation comparison

Each launch restored the saved session. Four runs in A-B-B-A order, three rounds each, with 1.4 seconds between selections. All 84 callbacks reached their requested destination. The monitored data states reported no failures. The measured builds included a trial image sizing policy that left observed decode dimensions unchanged and was subsequently removed. The dashboard now reuses panel widgets while only header refresh or error state changes. Earlier runs without lazy product rows had mixed results, including a 41.648 ms navigation median, so the table describes the combined changes.

| Route | Before median (ms) | After median (ms) |
|---|---:|---:|
| products | 114.865 | 40.812 |
| customers | 35.044 | 23.678 |
| inventory | 27.239 | 29.25 |
| stockMovements | 32.337 | 21.013 |
| categories | 25.492 | 18.286 |
| more | 33.05 | 33.449 |
| dashboard | 58.132 | 36.164 |
| All selections | 34.173 | 27.192 |

Overall P95 fell from 138.909 to 46.819 ms. Over-budget frames were 79/2038 before and 35/1740 after. UI P95 went from 8.107 to 5.827 ms and raster P95 from 6.027 to 6.038 ms. Sampled process peaks were 472 and 491 MiB before, 421 and 421 after. Inventory and More medians were slightly higher. Six observations per destination do not establish a reliable per-page service level.

| Time since Dart entry (ms) | Before runs | After runs |
|---|---|---|
| First raster callback | 136, 72 | 73, 63 |
| Restored session | 2315, 549 | 1174, 755 |
| First signed-in frame submitted | 2376, 606 | 1203, 788 |
| Dashboard metrics ready | 2909, 936 | 1631, 1093 |

Startup samples include network variability and exclude process launch before Dart. These timings do not prove a backend speedup. The first signed-in frame followed the session event by 61 and 57 ms before, 29 and 33 ms after.

### Product search

Five searches for synthetic fixture strings, alternating with clearing the search, on the connected product page. Times run from the shell search callback to the final ready state within each two-second window. The earlier ready emission is the existing data at the start of the search.

| Action | Before, ms | After, ms | Median change |
|---|---|---|---|
| Type query | 836, 837, 780, 810, 793 | 573, 503, 584, 550, 546 | 810 to 550 |
| Clear | 445, 562, 464, 483, 470 | 211, 173, 203, 205, 198 | 470 to 203 |

The page's extra 300 ms timer was removed. The catalog cubit still waits 350 ms for typing and handles clear immediately. The before and after probes came from separate builds. Network and device load vary.

### Catalog scrolling with matched data

The first pilot fetched different page counts, so its results were discarded. The controlled run preloaded 75 products on each launch, checked that count after every cycle, and made three 3,200 logical pixel down/up passes, two seconds per direction. A single Windows Profile executable selected either the earlier eager Wrap or the lazy sliver rows in A-B-B-A order. Sampled process peaks are in MiB. Only complete three-second frame batches during the scroll window are included. Frame counts differ because the faster renderer submitted more frames during the same period.

| Metric | Eager rows | Lazy rows |
|---|---:|---:|
| Sampled peak RSS per run | 714, 721 | 410, 410 |
| Final RSS per run | 684, 694 | 400, 410 |
| Image cache after scrolling | 94.67 MiB | 21.26 MiB |
| P95 UI / raster | 29.106 / 10.520 ms | 3.336 / 5.664 ms |
| Over 16.67 ms on either thread | 217 / 296 | 19 / 1326 |

The first viewport showed 309 physical pixel cards. Image decodes stayed 560 pixels wide for the sampled records, even with an experimental sizing policy. The policy was removed after testing. The actual gain came from mounting fewer cards. Edited rows request keep-alive. A widget test verifies scrolling back to an unsaved edit and reaching the final product and footer.

## Earlier isolated benchmarks

Windows x64, Flutter 3.51.0-1.0.pre-28, synthetic records, 2027-01-01. The sections below refer to isolated measurements with no authenticated traffic.

## Orders

The Windows Profile runner calculated four summary cards for 10,000 orders across three branches, five warmups then twenty measured iterations per selection. The same runner command and input distribution were used before and after. P95 is the nineteenth sorted observation. Times in microseconds.

| Selection | Median before | Median after | P95 before | P95 after |
|---|---:|---:|---:|---:|
| All branches | 1220 | 330 | 2136 | 488 |
| One branch | 547.5 | 145.5 | 648 | 331 |

The four outputs matched across runs (80000, 5000, 5000, 10000 and 26670, 1667, 1666, 3333). The unit test also checks null dates and half-open date intervals.

Run from app/admin_app. The benchmark entry point exits after printing samples. Rebuild the normal entry point before opening the Profile app again.

```powershell
flutter build windows --profile --no-pub -t tool/order_summary_benchmark.dart
$output = New-TemporaryFile
Start-Process -FilePath (Resolve-Path build/windows/x64/runner/Profile/admin_app.exe) -WindowStyle Hidden -RedirectStandardOutput $output.FullName -Wait
Get-Content $output.FullName
flutter build windows --profile --no-pub -t lib/main.dart
```

## Local Flutter test measurements

| Scenario | Before | After |
|---|---|---|
| Arabic 10,000 price and quantity pairs | 12.279 ms | 11.157 ms |
| English 10,000 price and quantity pairs | 6.116 ms | 5.119 ms |
| Product search typed then cleared within 350 ms | 1 stale read | 0 stale reads |
| Stock and movements, refresh before search timer expires | 2 reads per list after initial load | 1 per list |
| Pickup queue and open count, two simulated 80 ms reads | 160 ms | 80 ms |
| Customer page A, B, A while both reads outstanding | ignored A result | A ready on first response, still two reads |
| Hidden reservations for one simulated minute | 3 overview reads | 0 reads and one refresh on return |
| Hidden kitchen for one simulated minute | 2 clock advances | 0 advances and immediate catch-up on return |

Price medians use five warmups and twenty samples. Other tests were running during both price measurements, so timing is indicative. Reproduce with flutter test --no-pub test/benchmarks/amount_benchmark.dart. Request counts, simulated time and state transitions are deterministic fixtures.

## Coverage still needed

Measure cold launch to first usable authenticated screen, tab transitions, scroll frame timings, retained memory and remote latency on representative store terminals, phones and web browsers. Record dataset size, branch permissions, device and network conditions. These isolated benchmarks do not establish an application-wide latency guarantee.
