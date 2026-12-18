# Welcome editor Golden review — 2026-11-29

## Phase 4 font and layout review

The screenshot test now loads the app's IBM Plex Sans Arabic font, Material Icons and HugeIcons, and uses the production light theme. The toolbar's action style inherits the theme's font. Arabic text and icons in the welcome preview, title inspector, layer names, device label, brand header and action labels are readable in the new capture. The old reference still contains square glyphs. The new frame differs by **19.50% / 312,064 pixels** from that reference, a larger figure because typography and icons are now rendered rather than replaced by blocks. The reference was not updated.

Visual inspection of `test/failures/welcome_editor_full_testImage.png` against `test/failures/welcome_editor_full_masterImage.png` shows the main preview, device shell and inspector remain inside 1600×1000 without overflow. The layers panel stays on the right and properties on the left. The current editor selects `welcomeTitle`, the first editable content node, while the old reference highlights the next node. The remaining differences are the intended selection and now-readable fonts/icons. Final design approval and a new reference remain pending; the Golden test is deliberately failing.

The user chose to keep the Golden failure and review the design. The original reference is `app/admin_app/test/goldens/welcome_editor_full.png` (dated 2026-11-22); the actual frame and diff are under ignored `app/admin_app/test/failures/`. Running `GOLDENS=1 flutter test test/tmp_welcome_golden_test.dart` still fails with **9.59% / 153,425 differing pixels**. The reference file was not changed.

## What changed and what remains

- Initial actual frame put the layers sidebar on the left and properties on the right while the test locale was Arabic RTL. The page forced an LTR `Row`. Switching the workspace direction to the ambient locale and balancing the two desktop panel widths moved layers to the right and properties to the left. The pixel difference fell from 28.68% to 9.59%; five focused editor layout tests and static analysis pass.
- Remaining differences cluster in the right layers panel and the top preview toolbar, not in the large preview content. The old reference highlights the third welcome node; the current frame highlights the second. The current `VisualEditorCubit.loadPage('welcome')` calls `_firstContentComponent`, which skips `welcomeHero` and selects the first editable content node (`welcomeTitle`, second of five default welcome nodes). That behavior is intentional in the current code comment and also drives the properties panel's fields. Forcing selection back to the third node solely to match the screenshot would change editor behavior.
- The current frame keeps the complete inspector, layer list, preview device and controls within 1600×1000 without visible overflow. The Arabic test font renders as square placeholders in both reference and actual; that limits typography comparison. Narrow editor layout behavior is covered by the five passing focused tests, not by this desktop Golden.

## Decision

Keep the Golden as a **known failed visual gate** until the product owner decides whether selecting the welcome title first is the intended editor behavior and approves a new reference after review. Automatic approval review rejected updating the reference at a 9.59% difference because it could hide an unresolved regression; no alternative overwrite was attempted. The release decision remains NO-GO independently because migration versions also collide.
