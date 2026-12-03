# Proposed canonical design system — Ghem & Sohob

Status: proposal for review only; no production values changed. Preserve existing brand palette and IBM Plex Sans Arabic. All dimensions below use Flutter logical pixels unless explicitly specified.

## Foundations

### Semantic color roles

Keep current brand values as primitives: primary #1D4ED8, primary-hover/end #2563EB, primary-pressed #1E40AF, dark primary #267660, secondary #033A58. Preserve neutral primitives pending contrast checks. Create semantic roles `text.primary`, `text.secondary`, `text.disabled`, `surface.canvas`, `surface.raised`, `surface.selected`, `border.default`, `border.focus`, `action.primary`, `action.primaryPressed`, `action.disabled`, `status.success`, `status.warning`, `status.error`, `status.info`, `overlay.scrim`, `skeleton.base`, `skeleton.highlight`. Light and dark values must be explicit in the token JSON; dynamic contrast-dependent roles must remain marked unresolved until tested. For every foreground/background state pair, require WCAG 2.2 AA 4.5:1 normal / 3:1 large text; non-text essential controls 3:1 as an internal target pending exact criterion mapping.

| Semantic token | Proposed light | Proposed dark | Change |
|---|---|---|---|
| brand.primary | #1D4ED8 | #267660 | Preserve current |
| brand.primary.hover | #2563EB | #267660 | Preserve source end / dark primary |
| brand.primary.pressed | #1E40AF | #267660 | Preserve source deep / dark primary |
| brand.secondary | #033A58 | #033A58 | Preserve pending contrast test |
| surface.canvas | #FFFFFF | #111827 | Preserve current |
| surface.raised | #FFFFFF | #1B2432 | Preserve current |
| text.primary | #000000 | #F2F4F7 | Preserve current; verify all pairs |
| text.secondary | #767676 | #AAB3C0 | Light change −3 RGB/channel; dark preserve; #767676 on white ≈4.54:1 AA |
| border.default | #E6E6E6 | #3A3A3A | Preserve current; verify non-text contrast |
| status.success | #15803D (text/icon); #22C55E (fill) | same primitives | Separate foreground/fill meaning |
| status.error | #B91C1C (text/icon); #DC2626 (fill) | same primitives | Separate foreground/fill meaning |
| status.warning / info | MISSING — select after brand and contrast review | MISSING | Add after approved semantic palette |

### Typography

Keep IBM Plex Sans Arabic, weights 400/500/600/700. Use a compact semantic scale with values inherited from current sizes; do not change size without screen review. Proposed roles: display 40/36/32 at 700; heading 28/24/20 at 700/600; title 20/16/14 at 600/500; body 16/14/12 at 400; label 14/12 at 500/600; caption 12 at 400/500; legal/metadata 10 only when nonessential and user-scalable. Line heights: display/headings 1.25–1.3; body 1.5; compact label 1.2; long-form 1.75. Letter spacing default 0; Latin payment number 2 only for grouped digits; Arabic letter spacing default 0.

### Scales

- Spacing (logical px): `0, 2, 4, 8, 12, 16, 24, 32, 40, 48, 64, 80 with semantic aliases `space.inset.2/4/8/12/16`, `space.inline.4/8/12`, `space.section.24/32/48`, `space.page.16/24/32`. Retain current 3,5,6,10,14,18,20 as named exceptions only when observed layout requires them; retire through component review.
- Radius: `0,4,8,12,16,24,32, pill(999); aliases control=12, card=16, image=8, badge=8, sheet=24. Current field radius 18 and control 14 become 16 and 12 only after component approval.
- Border widths: `0,1,2 logical px. 1.5 current active field border migrates to 2 for focus visibility, with contrast verification.
- Icon glyph sizes: `12,16,20,24,32,40,48; ensure every tappable icon is in a 48×48 min hit box; noninteractive decorative glyphs can remain smaller.
- Elevation levels: 0,1,3,6 logical dp; map surfaces by role. Shadows use semantic color + blur/spread/offset; exact current recipes require runtime-value review before migration.

### Component sizing matrix

| Component | Proposed visual geometry | Hit region / content | Evidence status
|---|---:|---:|---|
| Primary/secondary button | min height 52; compact 44; full width in forms | 48 min target; horizontal padding 16; radius 12 | current 52/40, approve compact height change only after review
| Icon button | 40–48 visual | 48×48 hit region | 44 current global target; review all
| Text/search field | min height 52 | padding 16 horizontal/12 vertical; radius 16; border 1, focus 2 | actual per widget varies; proposed standard
| OTP cell | 48×56; gap 8 | 48 target each | MISSING current universal spec
| Checkbox/radio/switch | Material platform component geometry | 48×48 interactive region | use native component; validate semantics
| Chip/badge | min height 32 / 24 visual | 48 hit region if interactive | existing theme; variants unresolved
| Product card | current 180×284 logical; aspect 0.60 preserved pending review | content padding 12; image aspect ratio use source; title/body 14/12 | current token declared, content geometry incomplete
| Category card | current tile 56; exact card frame unresolved | 48 min if interactive | current tile token 56
| Promo banner | current height 216; image crop/aspect unresolved | CTA 48 min | preserve until capture confirms
| App bar | 56 high baseline; safe areas via Scaffold | controls 48 target | theme uses M3; actual custom app bars unresolved
| Bottom navigation | current token 50; standardize bar container 64 plus system inset; 48 control hit region | label >=12 where essential | current 50 token; actual rendered total unresolved
| Dialog / bottom sheet | width min(viewport−32, 560); sheet max height viewport−safe area; top radius 24 | buttons >=48; 24 padding | MISSING universal dimensions
| Snackbar | min height 48; horizontal 16; radius 12 | action target 48 | theme floating; actual content expansion unresolved
| Loading/progress/skeleton | spinner 24; track 4; preserve skeleton shapes by content | motion reduced per preference | spinner stroke 2.5 current; other sizing varies
| Checkout/rewards/subscriptions | use field/button/card standards above; feature layouts content-driven | 48 controls; text scalable | no global dimension standards found

### Motion

Named durations: instant 0; micro 100ms; short 160ms; standard 220ms; emphasized 300ms; long 400ms. Curves: standard `easeInOutCubic, enter `easeOutCubic, exit `easeInCubic. Keep 5s/2.5s/3s timers as behavioral holds, not transition tokens. Reduce/disable nonessential animations when system requests reduced motion; pause infinite carousel/marquee/skeleton motion where possible. Haptic feedback is opt-in per action/platform, not universal.

### Responsive and accessibility

Retain current named compact/medium/expanded/large classes after auditing source thresholds. Proposed baseline minimum usable width 320 logical px; page padding 16 compact, 24 medium, 32 wide; max content width 1200 logical px and reading measure 720 logical px; grid min tile width 160 logical px, max 4 columns (separate product-grid rule from current generic 3-column rule). Insets always use SafeArea/Scaffold; keyboard should resize content and keep focused field/action visible. Preserve image aspect ratios and avoid horizontal overflow at 320 logical px and large text. Use logical directional padding/alignment; mirror only semantic back/forward/directional icons.

Accessibility standards: 48 logical px internal touch region (Apple 44pt and M3 48dp are platform guidance); WCAG 2.2 AA 24×24 CSS px target or documented exception for web surfaces; text 4.5:1 normal / 3:1 large; essential non-text state indicator 3:1 internal target; text scaling without clipping at platform maximum; semantics labels/roles/value/state, keyboard/focus traversal, visible focus ring (2 logical px proposed), validation errors announced and associated with fields, reduced motion honored.

## Change ledger

| Current | Proposed | Delta | Why / benchmark | Affected scope / migration impact |
|---|---|---:|---|---|
| min tap target 44 | 48 logical px | +4 | M3 48dp guidance; native logical-pixel behavior; Apple 44pt remains platform reference | all icon/control wrappers; medium/high audit and hit-region migration
| spacing 2..64 plus odd extras | role-based 2..80 scale, retain justified exceptions | add 40/80; aliases | Carbon/Atlassian scales; consistency | map hundreds of use sites; high, no bulk numeric edits
| radius 14 control/18 field/12 card | 12/16/16 semantic | −2/−2/+4 | reduce role fragmentation while preserving premium softness | buttons/fields/cards; high visual review, defer rollout
| active border 1.5 | 2 | +0.5 | clearer focus affordance; verify contrast | fields and focusable outlines; medium
| 10px labels | 12px for essential, 10 only incidental | +2 on essential | readable type and Apple UI tip (units differ) | labels/navigation/status; medium; WCAG is not a minimum font-size rule
| tab bar 50 | container 64 plus safe inset | +14 + system inset | comfortable target and state label room | bottom nav; high visual impact; screen review required
| light secondary text #797979 | #767676 | RGB −3 each; contrast 4.35:1 → 4.54:1 | WCAG AA normal-text threshold 4.5:1 | text.secondary on white/light surfaces; low palette / medium use-site review |
| no global reduced-motion evidence | honor OS preference | policy | Apple motion accessibility | animations/carousels/skeleton; medium engineering scope
| warning/info semantic roles absent in spec | add after palette/contrast approval | new tokens | complete semantic state coverage | alerts/status components; palette decision required


