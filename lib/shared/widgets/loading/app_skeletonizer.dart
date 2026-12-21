import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';

/// One place for every skeleton colour, duration and shape decision.
///
/// Values are read from the existing design tokens and from the current
/// [Theme] brightness; nothing here introduces a second palette. The
/// directional gradient bounds make the sweep follow RTL as well as LTR.
class LoadingEffectTokens {
  const LoadingEffectTokens._();

  static Duration get shimmerCycle => MotionTokens.shimmerCycle;

  static TextBoneBorderRadius get textBorderRadius =>
      const TextBoneBorderRadius.fromHeightFactor(0.5);

  static AlignmentGeometry get begin => const AlignmentDirectional(-1.0, -0.3);

  static AlignmentGeometry get end => const AlignmentDirectional(1.0, 0.3);

  static Color baseOf(BuildContext context) =>
      AppColor.skeletonBaseFor(Theme.of(context).brightness);

  static Color highlightOf(BuildContext context) =>
      AppColor.skeletonHighlightFor(Theme.of(context).brightness);

  /// A static, token-derived surface used instead of an animated effect when
  /// the customer asked for reduced motion.
  static Color staticSurfaceOf(BuildContext context) => baseOf(context);
}

/// Shared, inherited Skeletonizer configuration for the customer app.
///
/// The package's 3.x API provides configuration through [SkeletonizerConfig]
/// (it is no longer a `ThemeExtension`). Install it once at the app root via
/// [AppSkeletonConfig.install]; individual loading surfaces only decide
/// whether they are loading through [AppSkeletonizer].
class AppSkeletonConfig {
  const AppSkeletonConfig._();

  /// Resolves the shimmer from the requested brightness rather than the
  /// platform brightness, so an in-app theme toggle is respected on web and
  /// desktop too.
  static SkeletonizerConfigData dataFor(Brightness brightness) {
    return SkeletonizerConfigData(
      effectResolver: (resolved) => ShimmerEffect(
        baseColor: AppColor.skeletonBaseFor(resolved),
        highlightColor: AppColor.skeletonHighlightFor(resolved),
        duration: LoadingEffectTokens.shimmerCycle,
        begin: LoadingEffectTokens.begin,
        end: LoadingEffectTokens.end,
      ),
      brightness: brightness,
      textBorderRadius: LoadingEffectTokens.textBorderRadius,
      justifyMultiLineText: true,
      ignoreContainers: false,
      // Keep the real surface colours of cards and containers; only the
      // content (text, icons, images, buttons) becomes a bone.
      containersColor: null,
      // A layout shift on first paint is worse than an instant swap: the
      // expandable/cart transitions own their own motion budget.
      enableSwitchAnimation: false,
      switchAnimationConfig: const SwitchAnimationConfig(),
    );
  }

  /// Wraps [child] with the app-wide configuration. Must sit below
  /// [MaterialApp] so [Theme.of] can report the effective brightness.
  static Widget install({
    required BuildContext context,
    required Widget child,
  }) {
    return SkeletonizerConfig(
      data: dataFor(Theme.of(context).brightness),
      child: child,
    );
  }
}

/// The single entry point for content-loading skeletons in the customer app.
///
/// The child is always the **real production widget**, rendered with
/// presentation-only placeholder data. Skeletonizer turns that live layout
/// into bones, so a future change to the real component (dimensions, spacing,
/// radius, typography, grid, RTL, theme) is reflected automatically.
///
/// Interaction safety is structural:
///  * Skeletonizer's own `ignorePointers` blocks tap/hover/scroll gestures.
///  * [ExcludeFocus] keeps placeholder controls out of keyboard traversal.
///  * [ExcludeSemantics] stops fake placeholder text being announced.
/// Genuine surrounding controls (back, cancel, retry) stay outside this
/// wrapper and remain fully usable.
class AppSkeletonizer extends StatelessWidget {
  const AppSkeletonizer({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;

  /// When false the child paints normally. Lets one presentation widget serve
  /// both loading and loaded states without being rebuilt from scratch.
  final bool enabled;

  static bool isActive(BuildContext context) =>
      Skeletonizer.maybeOf(context)?.enabled ?? false;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;

    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        DesignMotionScope.isReduced(context);

    return Skeletonizer(
      enabled: true,
      // No ticker, no gradient sweep: a reduced-motion user still gets the
      // same layout, painted as a calm static surface.
      effect: reduced
          ? SolidColorEffect(color: LoadingEffectTokens.staticSurfaceOf(context))
          : null,
      textBoneBorderRadius: LoadingEffectTokens.textBorderRadius,
      ignorePointers: true,
      child: ExcludeSemantics(
        excluding: true,
        child: ExcludeFocus(child: child),
      ),
    );
  }
}

/// Sliver counterpart of [AppSkeletonizer] for content that lives directly in
/// a [CustomScrollView]. Switch animations are intentionally unsupported for
/// slivers by the package, so none are requested here.
class AppSliverSkeletonizer extends StatelessWidget {
  const AppSliverSkeletonizer({
    super.key,
    required this.child,
    this.enabled = true,
  });

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        DesignMotionScope.isReduced(context);
    return Skeletonizer.sliver(
      enabled: true,
      effect: reduced
          ? SolidColorEffect(color: LoadingEffectTokens.staticSurfaceOf(context))
          : null,
      textBoneBorderRadius: LoadingEffectTokens.textBorderRadius,
      ignorePointers: true,
      child: ExcludeSemantics(
        excluding: true,
        child: ExcludeFocus(child: child),
      ),
    );
  }
}
