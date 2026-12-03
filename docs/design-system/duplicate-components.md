# Component conflict candidates

The Dart AST scanner groups declarations and construction sites by user-facing role. Group counts are discovery evidence, not counts of equivalent implementations: constructors, use sites, skeleton placeholders, and domain-specific cards can share a name pattern while serving different behavior.

| Family | AST evidence | Current canonical choice / next review |
| --- | --- | --- |
| Buttons | 30 widget definitions and many call sites in the button implementation family | Use `CustomBtn` for standard action buttons, `CustomTextButton` for compact text actions, `AppBackButton` for navigation-back, and established icon actions for icon-only tasks. Feature-local actions need comparison of interaction, loading/disabled behavior and hit target before consolidation. |
| Text fields | 12 declarations/constructors in the field family | Use `CustomTextFormField` for common forms. `SearchTextField`, OTP, phone and payment controls are specialized candidates; compare input type, focus, validation, autofill, keyboard and semantics before treating them as duplicates. |
| Cards and tiles | 54 widget definitions, including page-specific and domain-specific cards | No universal card widget is evidenced. Keep current feature components and apply `ThemeData`/`AppColor`/`AppRadius`/`AppShadows` roles. Compare only cards with the same content hierarchy and action semantics. |
| Page headers | 5 widget definitions/use matches | `PageTitle` is the reusable title primitive. App bars, section titles and feature-specific headings serve different navigation/hierarchy roles; inspect actual routes before consolidating. |
| Loading | 44 widget definitions among 103 loading-related evidence records | Keep progress indicators, page skeletons and domain loading/error/empty states distinct where they explain different work. Determine whether repeated wrappers can use one presentation component after state renders are inspected. |
| Navigation | 7 definitions/use matches | `PrimaryBottomBar` is the customer bottom navigation and `AppBackButton` is the shared back affordance. Tabs, route-level navigation and contextual actions remain separate until flow and selected-state parity are verified. |
| Motion | 51 AST motion sites using 29 distinct observed duration/curve/token keys | `MotionTokens` remains the source for shared roles. The inventory does not prove two animations represent equivalent interactions; page transition, focus, loading and carousel captures are still required. |

## Token-value duplicate evidence

The AST now resolves literal `Color(0x...)`, `Color.fromARGB(...)`, and simple same-class aliases. It reports 15 repeated-value groups. Four are color groups; examples include `_grey` and `textSecondaryDefault` at `#797979`, `_black`/`blackDefault`/`textPrimaryDefault` at `#000000`, `whiteColor`/`backgroundDefault`/`cardSurfaceDefault` at `#FFFFFF`, and `darkSurface`/`darkCard` at `#1B2432`. These are current same-value roles, not conflicting values; preserve the named semantic roles until use-site evidence supports consolidation. Remaining token groups are likewise same-value candidates, not defects.

Repeated names found in source:

| Name | Source locations | Assessment |
| --- | --- | --- |
| `_UnavailableDbImage` | `lib/shared/widgets/db_image.dart:140`; `lib/shared/widgets/db_image_network_cached_impl.dart:53` | Conditional implementation boundary candidate; retain separate platform implementations unless behavior proves an extraction. |
| `_AddAddressButton` | `lib/features/addresses/presentation/views/addresses_page.dart:171`; `lib/features/checkout/presentation/views/widgets/shipping_addresses_page_body.dart:60` | Likely shared-action candidate. Compare labels, callbacks, address form flow, disabled/loading state, direction and tap target in the customer screens. |

## Evidence files

- [Detailed grouped AST component evidence](component-conflicts.json)
- [Complete widget inventory and file/line references](components.json) · [CSV](components.csv)
- [AST candidates and source lines](ast-findings.csv)
- [Motion keys and source sites](motion-patterns.json)

No application component implementation was changed in this audit phase.
