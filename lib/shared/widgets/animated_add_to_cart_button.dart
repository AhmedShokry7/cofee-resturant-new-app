import 'package:new_coffee/core/feedback/app_toastification.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// Phase of one add-to-cart run, reflected inside the button itself.
enum _AddToCartStatus { idle, adding, added, error }

/// Shortest time the "Adding" phase stays on screen. The cart operation is
/// local and synchronous, so this only paces the animation; the success state
/// is still entered only after [onAdd] completes without throwing.
const _addingHold = MotionTokens.addToCartPendingHold;
const _successHold = MotionTokens.addToCartSuccessHold;
const _errorHold = MotionTokens.addToCartErrorHold;
const _transitionDuration = MotionTokens.pageSlide;
const _contentDuration = MotionTokens.contentMorph;

/// Shared tap logic for the labeled and compact add-to-cart controls.
///
/// Guards against repeated submissions, reflects the real result of [onAdd],
/// and never leaves the control stuck: a failure restores the idle state after
/// a short error state and reports through [onAddError] (or a SnackBar).
mixin _AddToCartInteraction<T extends StatefulWidget> on State<T> {
  Future<void> Function() get onAdd;
  bool get addEnabled;
  VoidCallback? get onAddSuccess;
  void Function(Object error)? get onAddError;
  CartAnimationAnchor? get animationAnchor;
  CartAdditionSpec? get additionSpec;

  _AddToCartStatus _status = _AddToCartStatus.idle;

  final List<Timer> _timers = [];

  _AddToCartStatus get status => _status;

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    super.dispose();
  }

  /// Cancellable delay so a disposed button never leaves a timer pending.
  Future<void> _delay(Duration duration) {
    if (duration <= Duration.zero) return Future<void>.value();
    final completer = Completer<void>();
    _timers.add(
      Timer(duration, () {
        if (!completer.isCompleted) completer.complete();
      }),
    );
    return completer.future;
  }

  Future<void> handleAddToCartTap() async {
    if (_status != _AddToCartStatus.idle || !addEnabled) return;

    final addition = additionSpec;
    final attempt = addition?.capture();
    final animationController = CartAnimationScope.maybeOf(context);
    final source = animationAnchor;
    final preparedCapture =
        animationController != null &&
            source != null &&
            !DesignMotionScope.isReduced(context)
        ? source.capture(context)
        : null;
    setState(() => _status = _AddToCartStatus.adding);
    final stopwatch = Stopwatch()..start();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    try {
      await onAdd();

      if (!mounted) {
        animationController?.discardCapture(preparedCapture);
        return;
      }
      if (addition != null && !attempt!.wasAccepted(addition.getCart().state)) {
        animationController?.discardCapture(preparedCapture);
        setState(() => _status = _AddToCartStatus.idle);
        return;
      }
      if (animationController != null) {
        unawaited(
          animationController.flyToCart(
            context: context,
            source: source,
            preparedCapture: preparedCapture,
          ),
        );
      }

      final remaining = _addingHold - stopwatch.elapsed;
      if (!reduceMotion && remaining > Duration.zero) {
        await _delay(remaining);
      }
      if (!mounted || _status != _AddToCartStatus.adding) return;

      setState(() => _status = _AddToCartStatus.added);
      onAddSuccess?.call();

      await _delay(_successHold);
      if (mounted && _status == _AddToCartStatus.added) {
        setState(() => _status = _AddToCartStatus.idle);
      }
    } catch (error) {
      animationController?.discardCapture(preparedCapture);
      if (!mounted) return;
      setState(() => _status = _AddToCartStatus.error);

      final handler = onAddError;
      if (handler != null) {
        handler(error);
      } else {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.failedToAddToCart)));
      }

      await _delay(_errorHold);
      if (mounted && _status == _AddToCartStatus.error) {
        setState(() => _status = _AddToCartStatus.idle);
      }
    }
  }
}

/// Full-width "Add to Cart" button with an in-place success animation.
///
/// Reuses [CustomBtn]'s primary gradient, radius and typography so the idle
/// button is visually identical to the previous one; only the feedback after
/// a tap changes.
class AnimatedAddToCartButton extends StatefulWidget {
  const AnimatedAddToCartButton({
    super.key,
    required this.onAdd,
    required this.label,
    this.enabled = true,
    this.onSuccess,
    this.onError,
    this.animationAnchor,
    this.additionSpec,
  });

  final Future<void> Function() onAdd;
  final String label;
  final bool enabled;
  final VoidCallback? onSuccess;
  final void Function(Object error)? onError;
  final CartAnimationAnchor? animationAnchor;
  final CartAdditionSpec? additionSpec;

  @override
  State<AnimatedAddToCartButton> createState() =>
      _AnimatedAddToCartButtonState();
}

class _AnimatedAddToCartButtonState extends State<AnimatedAddToCartButton>
    with _AddToCartInteraction<AnimatedAddToCartButton> {
  @override
  Future<void> Function() get onAdd => widget.onAdd;

  @override
  bool get addEnabled => widget.enabled;

  @override
  VoidCallback? get onAddSuccess => widget.onSuccess;

  @override
  void Function(Object error)? get onAddError => widget.onError;

  @override
  CartAnimationAnchor? get animationAnchor => widget.animationAnchor;

  @override
  CartAdditionSpec? get additionSpec => widget.additionSpec;

  @override
  Widget build(BuildContext context) => _AddToCartButtonVisual(
    status: status,
    enabled: widget.enabled,
    label: widget.label,
    onTap: handleAddToCartTap,
  );
}

/// Circular add-to-cart icon used by product cards and the assistant.
///
/// Same contract as [AnimatedAddToCartButton], without the label.
class AnimatedAddToCartIconButton extends StatefulWidget {
  const AnimatedAddToCartIconButton({
    super.key,
    required this.onAdd,
    this.size = AppDimensions.addToCartButtonCard,
    this.tapTargetSize = 48,
    this.enabled = true,
    this.onSuccess,
    this.onError,
    this.animationAnchor,
    this.additionSpec,
  });

  final Future<void> Function() onAdd;
  final double size;
  final double tapTargetSize;
  final bool enabled;
  final VoidCallback? onSuccess;
  final void Function(Object error)? onError;
  final CartAnimationAnchor? animationAnchor;
  final CartAdditionSpec? additionSpec;

  @override
  State<AnimatedAddToCartIconButton> createState() =>
      _AnimatedAddToCartIconButtonState();
}

class _AnimatedAddToCartIconButtonState
    extends State<AnimatedAddToCartIconButton>
    with _AddToCartInteraction<AnimatedAddToCartIconButton> {
  @override
  Future<void> Function() get onAdd => widget.onAdd;

  @override
  bool get addEnabled => widget.enabled;

  @override
  VoidCallback? get onAddSuccess => widget.onSuccess;

  @override
  void Function(Object error)? get onAddError => widget.onError;

  @override
  CartAnimationAnchor? get animationAnchor => widget.animationAnchor;

  @override
  CartAdditionSpec? get additionSpec => widget.additionSpec;

  @override
  Widget build(BuildContext context) => _AddToCartButtonVisual(
    status: status,
    enabled: widget.enabled,
    label: '',
    compact: true,
    size: widget.size,
    tapTargetSize: widget.tapTargetSize,
    onTap: handleAddToCartTap,
  );
}

class _AddToCartButtonVisual extends StatelessWidget {
  const _AddToCartButtonVisual({
    required this.status,
    required this.enabled,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.size,
    this.tapTargetSize = 48,
  });

  final _AddToCartStatus status;
  final bool enabled;
  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? size;
  final double tapTargetSize;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : _transitionDuration;
    final iconSize = compact ? (size ?? AppSizes.px36) * 0.5 : AppSizes.px20;
    final idleIcon = compact ? AppIcons.add : AppIcons.cart;

    final BoxDecoration decoration;
    if (!enabled) {
      // التدرج نفسه مخففًا لا لون مسطح: الزر المعطل يبقى بنفس هوية
      // زر المنتج المفعّل، أفتح منه فقط.
      decoration = BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColor.primaryColor.withValues(alpha: 0.5),
            AppColor.primaryColorEnd.withValues(alpha: 0.5),
          ],
        ),
        borderRadius: _radius,
      );
    } else if (status == _AddToCartStatus.added) {
      decoration = BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColor.successColorDeep, AppColor.successColor],
        ),
        borderRadius: _radius,
      );
    } else if (status == _AddToCartStatus.error) {
      decoration = BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColor.errorColorDeep, AppColor.errorColor],
        ),
        borderRadius: _radius,
      );
    } else {
      decoration = BoxDecoration(
        gradient: CustomBtn.primaryGradient,
        borderRadius: _radius,
      );
    }

    return compact
        ? Semantics(
            button: true,
            enabled: enabled,
            label: S.addToCart,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? onTap : null,
              child: SizedBox(
                width: tapTargetSize,
                height: tapTargetSize,
                child: Center(
                  child: _visual(
                    context: context,
                    duration: duration,
                    decoration: decoration,
                    iconSize: iconSize,
                    idleIcon: idleIcon,
                    reduceMotion: reduceMotion,
                  ),
                ),
              ),
            ),
          )
        : GestureDetector(
            onTap: enabled ? onTap : null,
            child: _visual(
              context: context,
              duration: duration,
              decoration: decoration,
              iconSize: iconSize,
              idleIcon: idleIcon,
              reduceMotion: reduceMotion,
            ),
          );
  }

  Widget _visual({
    required BuildContext context,
    required Duration duration,
    required BoxDecoration decoration,
    required double iconSize,
    required IconData idleIcon,
    required bool reduceMotion,
  }) {
    return AnimatedContainer(
      duration: duration,
      curve: MotionTokens.easeOutCurve,
      width: compact ? (size ?? AppSizes.px36) : double.infinity,
      height: compact ? (size ?? AppSizes.px36) : AppDimensions.buttonHeight,
      decoration: decoration,
      child: Center(
        child: AnimatedSwitcher(
          duration: reduceMotion ? Duration.zero : _contentDuration,
          switchInCurve: MotionTokens.overshootCurve,
          switchOutCurve: MotionTokens.easeInCurve,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween(begin: 0.72, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: _buildContent(context, iconSize, idleIcon),
        ),
      ),
    );
  }

  BorderRadius get _radius => compact
      ? const BorderRadius.all(Radius.circular(AppRadius.pill))
      : BorderRadius.circular(AppRadius.r14);

  Widget _buildContent(
    BuildContext context,
    double iconSize,
    IconData idleIcon,
  ) {
    final color = AppColor.whiteColor;
    final textStyle = AppFonts.semiBold16(context).copyWith(color: color);

    // Every phase renders the same row; only the key, the glyph and the words
    // differ, so the differences are what the switch has to say.
    final ({String key, IconData icon, String text}) phase = switch (status) {
      _AddToCartStatus.adding => (
        key: 'adding',
        icon: idleIcon,
        text: S.adding,
      ),
      _AddToCartStatus.added => (
        key: 'added',
        icon: AppIcons.checkmarkCircle,
        text: S.added,
      ),
      _AddToCartStatus.error => (
        key: 'error',
        icon: AppIcons.alertCircle,
        text: label,
      ),
      _AddToCartStatus.idle => (key: 'idle', icon: idleIcon, text: label),
    };

    return Row(
      key: ValueKey(phase.key),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (status == _AddToCartStatus.adding)
          _AddingIcon(icon: phase.icon, size: iconSize, color: color)
        else
          Icon(phase.icon, size: iconSize, color: color),
        if (!compact) ...[
          SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              phase.text,
              style: textStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// One-shot "item dropping into the cart" movement, reused for the adding
/// phase of both button sizes. Respects reduced-motion by skipping the tween.
class _AddingIcon extends StatelessWidget {
  const _AddingIcon({
    required this.icon,
    required this.size,
    required this.color,
  });

  final IconData icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion ? Duration.zero : _addingHold,
      curve: MotionTokens.overshootCurve,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(0, -6 * (1 - t)),
        child: Transform.scale(scale: 0.7 + 0.3 * t, child: child),
      ),
      child: Icon(icon, size: size, color: color),
    );
  }
}
