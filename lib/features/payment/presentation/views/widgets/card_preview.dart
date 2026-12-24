import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';

/// Safe data handed to the card renderer: no PAN is retained by its widget.
@immutable
class CardPreviewData {
  const CardPreviewData._({required this.brand, required this.maskedNumber});

  /// Classifies using a short prefix and builds the masked presentation in one
  /// pass. The complete PAN is not stored on the returned object.
  factory CardPreviewData.fromNumber(
    String number, {
    bool revealLastFour = true,
  }) {
    final prefix = StringBuffer();
    final trailingDigits = <int>[];
    var length = 0;
    var doubledEvenSum = 0;
    var doubledOddSum = 0;

    for (final rune in number.runes) {
      final digit = switch (rune) {
        >= 0x30 && <= 0x39 => rune - 0x30,
        >= 0x0660 && <= 0x0669 => rune - 0x0660,
        >= 0x06F0 && <= 0x06F9 => rune - 0x06F0,
        _ => -1,
      };
      if (digit < 0) continue;

      if (length < 8) prefix.writeCharCode(0x30 + digit);
      if (trailingDigits.length == 4) trailingDigits.removeAt(0);
      trailingDigits.add(digit);
      final doubled = digit * 2 > 9 ? digit * 2 - 9 : digit * 2;
      doubledEvenSum += length.isEven ? doubled : digit;
      doubledOddSum += length.isOdd ? doubled : digit;
      length++;
    }

    final brand = detectCardBrandFromDigits(prefix.toString());
    final luhnSum = length.isEven ? doubledEvenSum : doubledOddSum;
    final canShowLastFour =
        revealLastFour &&
        hasSupportedCardLengthForBrand(brand, length) &&
        luhnSum % 10 == 0;
    final lastFour = String.fromCharCodes(
      trailingDigits.map((digit) => 0x30 + digit),
    );
    final maskedNumber = canShowLastFour && trailingDigits.length == 4
        ? '•••• •••• •••• $lastFour'
        : '•••• •••• •••• ••••';
    return CardPreviewData._(brand: brand, maskedNumber: maskedNumber);
  }

  final CardBrand brand;
  final String maskedNumber;
}

/// Production card preview for the existing Moyasar form. Only masked card
/// data reaches this widget; the existing payment form owns every controller.
class CardPreview extends StatefulWidget {
  const CardPreview({
    super.key,
    required this.cardData,
    required this.name,
    required this.expiry,
    this.showBackView = false,
    this.enableFloatingCard = true,
    this.tiltEvents,
  });

  final CardPreviewData cardData;
  final String name;
  final String expiry;
  final bool showBackView;

  /// Disables all continuous and gesture-driven motion during payment work.
  final bool enableFloatingCard;
  final Stream<Offset>? tiltEvents;

  @override
  State<CardPreview> createState() => _CardPreviewState();
}

class _CardPreviewState extends State<CardPreview>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _floatController;
  final ValueNotifier<Offset> _surfaceMotion = ValueNotifier(
    const Offset(0.78, 0.08),
  );
  StreamSubscription<Offset>? _tiltSubscription;
  bool _appIsForeground = true;
  bool _motionAllowed = false;
  bool _manualBack = false;
  Offset _filteredTilt = Offset.zero;
  double _dragDistance = 0;

  bool get _showBack => widget.showBackView || _manualBack;

  @override
  void initState() {
    super.initState();
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _appIsForeground =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotionState();
  }

  @override
  void didUpdateWidget(covariant CardPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showBackView != widget.showBackView) {
      // CVV focus owns the automatic transition and returns to front on blur.
      _manualBack = false;
    }
    if (oldWidget.enableFloatingCard != widget.enableFloatingCard) {
      _syncMotionState();
    }
    if (oldWidget.tiltEvents != widget.tiltEvents) {
      _syncSensorSubscription(_motionAllowed);
    }
  }

  void _syncMotionState() {
    if (!mounted) return;
    final routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final next =
        _appIsForeground &&
        routeIsCurrent &&
        !reducedMotion &&
        widget.enableFloatingCard;
    if (_motionAllowed != next) {
      _motionAllowed = next;
      if (!next) {
        _floatController.stop();
        _floatController.value = 0;
        _filteredTilt = Offset.zero;
        _surfaceMotion.value = Offset.zero;
      } else if (!_floatController.isAnimating) {
        _floatController.forward(from: 0);
      }
      _syncSensorSubscription(next);
    }
  }

  static const double _maxSensorAngle = 0.065;
  static const double _sensorSmoothing = 0.16;
  static const double _sensorDeadband = 0.0012;

  bool get _supportsDeviceTilt =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _syncSensorSubscription(bool enabled) {
    final shouldListen =
        enabled && (widget.tiltEvents != null || _supportsDeviceTilt);
    if (!shouldListen) {
      final subscription = _tiltSubscription;
      _tiltSubscription = null;
      if (subscription != null) unawaited(subscription.cancel());
      return;
    }
    if (_tiltSubscription != null) return;

    final events =
        widget.tiltEvents ??
        accelerometerEventStream(
          samplingPeriod: const Duration(milliseconds: 32),
        ).map(_tiltFromAcceleration);
    _tiltSubscription = events.listen(
      _handleTiltEvent,
      onError: _handleSensorError,
      cancelOnError: true,
    );
  }

  Offset _tiltFromAcceleration(AccelerometerEvent event) {
    final roll = math.atan2(
      event.x,
      math.sqrt(event.y * event.y + event.z * event.z),
    );
    final pitch = math.atan2(
      event.y,
      math.sqrt(event.x * event.x + event.z * event.z),
    );
    return Offset(
      roll.clamp(-_maxSensorAngle, _maxSensorAngle),
      pitch.clamp(-_maxSensorAngle, _maxSensorAngle),
    );
  }

  void _handleTiltEvent(Offset tilt) {
    if (!_motionAllowed || !tilt.dx.isFinite || !tilt.dy.isFinite) return;
    final bounded = Offset(
      tilt.dx.clamp(-_maxSensorAngle, _maxSensorAngle),
      tilt.dy.clamp(-_maxSensorAngle, _maxSensorAngle),
    );
    final smoothed = Offset(
      _filteredTilt.dx + (bounded.dx - _filteredTilt.dx) * _sensorSmoothing,
      _filteredTilt.dy + (bounded.dy - _filteredTilt.dy) * _sensorSmoothing,
    );
    if ((smoothed - _filteredTilt).distance < _sensorDeadband) return;
    _filteredTilt = smoothed;
    _surfaceMotion.value = Offset(
      (0.5 + smoothed.dx / (_maxSensorAngle * 2)).clamp(0.0, 1.0),
      (0.5 + smoothed.dy / (_maxSensorAngle * 2)).clamp(0.0, 1.0),
    );
  }

  void _handleSensorError(Object error, [StackTrace? stackTrace]) {
    // Device tilt is decorative; unavailable sensors fall back to pointer/tap.
    final subscription = _tiltSubscription;
    _tiltSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    _filteredTilt = Offset.zero;
    _surfaceMotion.value = Offset.zero;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsForeground = state == AppLifecycleState.resumed;
    if (mounted) {
      setState(() {
        _syncMotionState();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _motionAllowed = false;
    final subscription = _tiltSubscription;
    _tiltSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    _surfaceMotion.dispose();
    _floatController.dispose();
    super.dispose();
  }

  void _updatePointer(Offset localPosition, Size size) {
    if (!_motionAllowed || size.isEmpty) return;
    final x = (localPosition.dx / size.width).clamp(0.0, 1.0);
    final y = (localPosition.dy / size.height).clamp(0.0, 1.0);
    _filteredTilt = Offset((x * 2 - 1) * 0.035, (y * 2 - 1) * 0.024);
    _surfaceMotion.value = Offset(x, y);
  }

  void _handlePointerEvent(PointerEvent event) {
    if (!_motionAllowed) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    _updatePointer(
      renderObject.globalToLocal(event.position),
      renderObject.size,
    );
  }

  void _resetPointer() {
    if (!_motionAllowed) return;
    _filteredTilt = Offset.zero;
    _surfaceMotion.value = const Offset(0.78, 0.08);
  }

  void _flipManually() {
    if (!_motionAllowed || widget.showBackView) return;
    setState(() => _manualBack = !_manualBack);
  }

  @override
  Widget build(BuildContext context) {
    _syncMotionState();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final textScale =
        MediaQuery.textScalerOf(context).scale(AppFontSizes.size14) /
        AppFontSizes.size14;
    final routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final motionEnabled =
        !reduceMotion &&
        routeIsCurrent &&
        _appIsForeground &&
        widget.enableFloatingCard;
    final duration = motionEnabled
        ? MotionTokens.paymentCardFlip
        : Duration.zero;
    final child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _flipManually,
      onHorizontalDragStart: (_) => _dragDistance = 0,
      onHorizontalDragUpdate: (details) {
        _dragDistance += details.delta.dx;
      },
      onHorizontalDragEnd: (_) {
        if (_dragDistance.abs() > 36) _flipManually();
        _resetPointer();
      },
      child: Listener(
        onPointerHover: _handlePointerEvent,
        onPointerMove: _handlePointerEvent,
        onPointerUp: (_) => _resetPointer(),
        onPointerCancel: (_) => _resetPointer(),
        child: ConstrainedBox(
          // A narrow form must still fit the chip, number and holder details.
          constraints: BoxConstraints(
            minHeight: AppSizes.px224 * math.max(1.0, textScale),
          ),
          child: AspectRatio(
            // Larger form text needs more vertical space in the preview too.
            aspectRatio:
                AppDimensions.paymentCardAspect / math.max(1.0, textScale),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: AnimatedSwitcher(
                duration: duration,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (card, animation) {
                  final isBack = card.key == const ValueKey('card-back');
                  return AnimatedBuilder(
                    animation: animation,
                    child: card,
                    builder: (context, child) {
                      final angle = (1 - animation.value) * math.pi / 2;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateY(isBack ? -angle : angle),
                        child: child,
                      );
                    },
                  );
                },
                child: _PremiumCardSurface(
                  key: ValueKey(_showBack ? 'card-back' : 'card-front'),
                  cardData: widget.cardData,
                  name: widget.name,
                  expiry: widget.expiry,
                  isBack: _showBack,
                  cvvFocused: widget.showBackView,
                  reflection: _surfaceMotion,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return TickerMode(
      enabled: motionEnabled,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.975, end: 1),
        duration: motionEnabled
            ? MotionTokens.paymentCardEntrance
            : Duration.zero,
        curve: MotionTokens.entranceCurve,
        child: child,
        builder: (context, scale, card) => AnimatedBuilder(
          animation: _floatController,
          child: card,
          builder: (context, card) {
            final float = motionEnabled
                ? math.sin(_floatController.value * math.pi) * 1.5
                : 0.0;
            return AnimatedBuilder(
              animation: _surfaceMotion,
              child: card,
              builder: (context, card) {
                final yaw = motionEnabled ? _filteredTilt.dx : 0.0;
                final pitch = motionEnabled ? _filteredTilt.dy : 0.0;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateX(-pitch)
                    ..rotateY(yaw)
                    ..translateByDouble(0.0, -float, 0.0, 1.0),
                  child: AnimatedContainer(
                    duration: motionEnabled
                        ? MotionTokens.paymentFocus
                        : Duration.zero,
                    transform: Matrix4.diagonal3Values(scale, scale, 1),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.r18),
                      border: Border.all(
                        color: AppColor.paymentGoldEdge.withValues(alpha: 0.72),
                        width: AppDimensions.fieldBorderWidth,
                      ),
                      boxShadow: [
                        ...AppShadows.custom(
                          color: AppColor.homeHeaderStart.withValues(
                            alpha: 0.20,
                          ),
                          blurRadius: motionEnabled ? 17 + float * 2 : 15,
                          offset: Offset(0, 7 + float),
                        ),
                        ...AppShadows.custom(
                          color: AppColor.brandGold.withValues(alpha: 0.09),
                          blurRadius: 24,
                          offset: const Offset(0, AppSizes.px4),
                        ),
                      ],
                    ),
                    child: card,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PremiumCardSurface extends StatelessWidget {
  const _PremiumCardSurface({
    super.key,
    required this.cardData,
    required this.name,
    required this.expiry,
    required this.isBack,
    required this.cvvFocused,
    required this.reflection,
  });

  final CardPreviewData cardData;
  final String name;
  final String expiry;
  final bool isBack;
  final bool cvvFocused;
  final ValueListenable<Offset> reflection;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.r18),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColor.homeHeaderStart,
                  AppColor.primaryColorDeep,
                  AppColor.paymentCardCoffee,
                ],
                stops: const [0, 0.56, 1],
              ),
            ),
          ),
          CustomPaint(
            painter: _CardSurfacePainter(reflection: reflection),
            isComplex: false,
          ),
          AnimatedSwitcher(
            duration: MotionTokens.paymentNetworkLogo,
            switchInCurve: MotionTokens.entranceCurve,
            child: isBack
                ? _CardBack(cvvFocused: cvvFocused)
                : _CardFront(cardData: cardData, name: name, expiry: expiry),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.r18),
                  border: Border.all(
                    color: AppColor.whiteColor.withValues(alpha: 0.23),
                    width: 0.8,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({
    required this.cardData,
    required this.name,
    required this.expiry,
  });

  final CardPreviewData cardData;
  final String name;
  final String expiry;

  @override
  Widget build(BuildContext context) {
    final foreground = AppColor.whiteColor.withValues(alpha: 0.96);
    final secondary = AppColor.whiteColor.withValues(alpha: 0.69);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.paymentCardInset,
        AppSpacing.lg,
        AppSpacing.paymentPanelInset,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                width: AppSizes.px30,
                height: AppSizes.px30,
                decoration: const BoxDecoration(
                  color: AppColor.whiteColor,
                  shape: BoxShape.circle,
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(AppImages.logo, fit: BoxFit.cover),
              ),
              const SizedBox(width: AppSpacing.iconLabelGap),
              Flexible(
                child: Text(
                  S.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: AppFonts.semiBold14(context)
                      .copyWith(color: foreground, letterSpacing: 0.25),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.paymentCompactSectionGap),
          Row(
            children: [
              const _MetallicEmvChip(),
              const SizedBox(width: AppSpacing.md),
              const _ContactlessMark(),
            ],
          ),
          const Spacer(),
          AnimatedSwitcher(
            duration: MotionTokens.paymentNetworkLogo,
            switchInCurve: MotionTokens.entranceCurve,
            child: Align(
              key: ValueKey(cardData.maskedNumber),
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  cardData.maskedNumber,
                  maxLines: 1,
                  softWrap: false,
                  textDirection: TextDirection.ltr,
                  style: AppFonts.bold24(context).copyWith(
                    color: foreground,
                    letterSpacing: 1.35,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    shadows: [
                      Shadow(
                        color: AppColor.blackColor.withValues(alpha: 0.18),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _CardDetail(
                  label: S.cardHolderName,
                  value: name.trim().isEmpty ? '—' : name.trim().toUpperCase(),
                  labelColor: secondary,
                  valueColor: foreground,
                  textDirection: TextDirection.ltr,
                ),
              ),
              SizedBox(width: AppSpacing.md),
              _CardDetail(
                label: S.expires,
                value: expiry.isEmpty ? S.expiryFormatHint : expiry,
                labelColor: secondary,
                valueColor: foreground,
                textDirection: TextDirection.ltr,
              ),
              SizedBox(width: AppSpacing.md),
              _NetworkLogo(brand: cardData.brand),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardDetail extends StatelessWidget {
  const _CardDetail({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    this.textDirection,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppFonts.medium10(context)
            .copyWith(color: labelColor, letterSpacing: 0.45),
      ),
      SizedBox(height: AppSpacing.xxs),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: textDirection,
        style: AppFonts.semiBold14(context)
            .copyWith(color: valueColor, letterSpacing: 0.45),
      ),
    ],
  );
}

class _CardBack extends StatelessWidget {
  const _CardBack({required this.cvvFocused});

  final bool cvvFocused;

  @override
  Widget build(BuildContext context) {
    final line = AppColor.whiteColor.withValues(alpha: 0.12);
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.paymentPanelInset,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: AppSizes.px42,
            margin: const EdgeInsets.only(top: AppSpacing.xs),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColor.blackColor.withValues(alpha: 0.82),
                  AppColor.blackColor.withValues(alpha: 0.66),
                  AppColor.blackColor.withValues(alpha: 0.82),
                ],
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.paymentPanelInset,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: AppSizes.px40,
                    padding: EdgeInsetsDirectional.only(start: AppSpacing.md),
                    alignment: AlignmentDirectional.centerStart,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColor.brandGold.withValues(alpha: 0.6),
                          AppColor.whiteColor.withValues(alpha: 0.85),
                          AppColor.brandGold.withValues(alpha: 0.5),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.r4),
                    ),
                    child: Text(
                      S.cardHolderName.toUpperCase(),
                      style: AppFonts.medium10(context).copyWith(
                        color: AppColor.homeHeaderStart.withValues(alpha: 0.72),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: AppSpacing.sm),
                AnimatedContainer(
                  duration: MotionTokens.paymentFocus,
                  width: AppSizes.px56,
                  height: AppSizes.px40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cvvFocused
                        ? AppColor.brandGold.withValues(alpha: 0.22)
                        : AppColor.blackColor.withValues(alpha: 0.16),
                    border: Border.all(
                      color: cvvFocused
                          ? AppColor.brandGold
                          : AppColor.whiteColor.withValues(alpha: 0.34),
                      width: AppDimensions.fieldBorderWidth,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.r6),
                  ),
                  child: Text(
                    '•••',
                    textDirection: TextDirection.ltr,
                    style: AppFonts.semiBold14(context)
                        .copyWith(color: AppColor.whiteColor, letterSpacing: 2),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.paymentPanelInset,
            ),
            child: Row(
              children: [
                Expanded(child: Container(height: 1, color: line)),
                SizedBox(width: AppSpacing.sm),
                const _ContactlessMark(small: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NetworkLogo extends StatelessWidget {
  const _NetworkLogo({required this.brand});

  final CardBrand brand;

  @override
  Widget build(BuildContext context) {
    final asset = switch (brand) {
      CardBrand.visa => 'assets/images/visa.png',
      CardBrand.mastercard => 'assets/images/mastercard.png',
      CardBrand.mada => 'assets/images/mada.png',
      CardBrand.amex => 'assets/images/amex.png',
      CardBrand.unionPay => 'assets/images/unionpay.png',
      CardBrand.discover || CardBrand.unknown => null,
    };
    if (asset == null) return const SizedBox(width: AppSizes.px28);
    return AnimatedSwitcher(
      duration: MotionTokens.paymentNetworkLogo,
      switchInCurve: MotionTokens.entranceCurve,
      child: ClipRRect(
        key: ValueKey(brand),
        borderRadius: BorderRadius.circular(AppRadius.r4),
        child: Image.asset(
          asset,
          package: 'moyasar',
          width: AppSizes.px56,
          height: AppSizes.px36,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              const SizedBox(width: AppSizes.px56, height: AppSizes.px36),
        ),
      ),
    );
  }
}

class _MetallicEmvChip extends StatelessWidget {
  const _MetallicEmvChip();

  @override
  Widget build(BuildContext context) => Container(
    width: AppSizes.px52,
    height: AppSizes.px40,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColor.paymentCardChipTrace,
          AppColor.brandGold,
          AppColor.paymentCardChampagne,
          AppColor.paymentCardChip,
          AppColor.paymentCardChipTrace,
        ],
        stops: const [0, 0.22, 0.48, 0.76, 1],
      ),
      borderRadius: BorderRadius.circular(AppRadius.r6),
      border: Border.all(color: AppColor.paymentCardChampagne, width: 1.1),
      boxShadow: [
        ...AppShadows.custom(
          color: AppColor.blackColor.withValues(alpha: 0.22),
          blurRadius: 5,
          offset: const Offset(0, 2),
        ),
        ...AppShadows.custom(
          color: AppColor.whiteColor.withValues(alpha: 0.19),
          blurRadius: 1,
          offset: const Offset(0, -1),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: CustomPaint(painter: _EmvChipPainter()),
  );
}

class _ContactlessMark extends StatelessWidget {
  const _ContactlessMark({this.small = false});

  final bool small;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: small ? AppSizes.px22 : AppSizes.px28,
    height: small ? AppSizes.px22 : AppSizes.px28,
    child: CustomPaint(
      painter: _ContactlessPainter(
        color: AppColor.whiteColor.withValues(alpha: 0.94),
      ),
    ),
  );
}

class _CardSurfacePainter extends CustomPainter {
  const _CardSurfacePainter({required this.reflection})
    : super(repaint: reflection);

  final ValueListenable<Offset> reflection;

  @override
  void paint(Canvas canvas, Size size) {
    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = AppColor.whiteColor.withValues(alpha: 0.105);
    for (var index = 0; index < 5; index++) {
      final path = Path();
      final y = size.height * (0.70 + index * 0.064);
      path.moveTo(-4, y - 8);
      path.cubicTo(
        size.width * 0.23,
        y + 22,
        size.width * 0.40,
        y - 35,
        size.width * 0.66,
        y - 5,
      );
      path.cubicTo(
        size.width * 0.83,
        y + 17,
        size.width * 0.92,
        y + 5,
        size.width + 5,
        y - 14,
      );
      canvas.drawPath(path, wavePaint);
    }

    final reflectionCenter = Offset(
      reflection.value.dx * size.width,
      reflection.value.dy * size.height,
    );
    final reflectionPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              AppColor.whiteColor.withValues(alpha: 0.17),
              AppColor.brandGold.withValues(alpha: 0.035),
              AppColor.transparent,
            ],
            stops: const [0, 0.42, 1],
          ).createShader(
            Rect.fromCircle(
              center: reflectionCenter,
              radius: size.width * 0.52,
            ),
          );
    canvas.drawRect(Offset.zero & size, reflectionPaint);

    final edge = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColor.whiteColor.withValues(alpha: 0.13),
          AppColor.transparent,
          AppColor.brandGold.withValues(alpha: 0.075),
        ],
        stops: const [0, 0.46, 1],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(AppRadius.r18),
      ),
      edge,
    );
  }

  @override
  bool shouldRepaint(covariant _CardSurfacePainter oldDelegate) =>
      oldDelegate.reflection != reflection;
}

class _EmvChipPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final contact = Paint()
      ..color = AppColor.paymentCardChipTrace.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final center = Rect.fromLTWH(
      size.width * 0.31,
      size.height * 0.12,
      size.width * 0.38,
      size.height * 0.76,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3, 3, size.width - 6, size.height - 6),
        const Radius.circular(AppRadius.r4),
      ),
      contact,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(center, const Radius.circular(AppRadius.r6)),
      contact,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, 3),
      Offset(size.width * 0.5, size.height * 0.12),
      contact,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, size.height * 0.88),
      Offset(size.width * 0.5, size.height - 3),
      contact,
    );
    canvas.drawLine(
      Offset(3, size.height * 0.5),
      Offset(size.width * 0.31, size.height * 0.5),
      contact,
    );
    canvas.drawLine(
      Offset(size.width * 0.69, size.height * 0.5),
      Offset(size.width - 3, size.height * 0.5),
      contact,
    );
    final shine = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColor.whiteColor.withValues(alpha: 0.23),
          AppColor.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, 1, size.width - 2, size.height * 0.42),
        const Radius.circular(AppRadius.r4),
      ),
      shine,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ContactlessPainter extends CustomPainter {
  const _ContactlessPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.065
      ..strokeCap = StrokeCap.round;
    final origin = Offset(size.width * 0.06, size.height * 0.5);
    canvas.drawCircle(origin, size.width * 0.055, Paint()..color = color);
    for (var index = 0; index < 3; index++) {
      final radius = size.width * (0.28 + index * 0.22);
      final rect = Rect.fromCircle(center: origin, radius: radius);
      canvas.drawArc(rect, -math.pi / 3.1, math.pi / 1.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ContactlessPainter oldDelegate) =>
      oldDelegate.color != color;
}
