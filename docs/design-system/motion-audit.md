# Motion inventory

Canonical source remains `lib/core/theme/motion_tokens.dart`. Existing roles are:

| Token | Existing definition |
| --- | --- |
| `entrance` | 300 ms |
| `entranceCurve` | `Curves.easeOutCubic` |
| `stateChange` | 200 ms |
| `dotMorph` | 220 ms |
| `pageSlide` | 280 ms |
| `carouselHold` | 5 s |
| `marqueeResumeHold` | 2.5 s |
| `messageHold` | 3 s |

The AST scanner found 51 duration/curve/token sites across 516 source files and 29 distinct expression keys. Use the [motion patterns inventory](motion-patterns.json) and [AST report](ast-audit.json) for file/line evidence. Token uses and raw durations are reported separately; the scanner does not decide which interactions are equivalent.

`CustomBtn` uses `MotionTokens.stateChange`; `CustomTextFormField` uses `stateChange` with `Curves.easeOut`. Those component samples were rendered, but press/hover/keyboard transitions were not recorded frame by frame. Customer page transitions, focus/error feedback, loading/skeleton, sheets, cart feedback, carousel timing, cancellation, reduced motion and low-end performance remain unverified because no customer route was reached. Do not alter motion before behavior comparison and appearance approval.
