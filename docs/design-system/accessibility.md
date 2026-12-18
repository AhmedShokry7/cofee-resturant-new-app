# Accessibility evidence and open checks

The Mobile Native Design System app-audit heuristic produced 483 accessibility review items and 461 adaptive-layout review items across the staged source. These are heuristics, not confirmed defects; many point to ordinary constructs or repeated code. Its fixed-extent heuristic produced 3 items. The scanner model’s 232 “screens” count includes components and is excluded from screen metrics.

Widgetbook component captures showed the shared button and field at a narrow browser width, including disabled/loading, focus, and validation-error variants. The browser accessibility surface exposed the Flutter canvas rather than the inner widget semantic tree, so no screen-reader behavior or semantic labels were verified.

Still unverified: contrast in light/dark app themes, semantics and reading order, icon-only accessible names, target sizes against `AppDimensions.tapTargetMin`, focus traversal, announced field errors/status updates, keyboard overlap, large text/system scaling, switch/keyboard access, reduced motion, and Arabic pronunciation/order. No customer screen was rendered; the heuristic reports do not substitute for device/screen-reader checks.
