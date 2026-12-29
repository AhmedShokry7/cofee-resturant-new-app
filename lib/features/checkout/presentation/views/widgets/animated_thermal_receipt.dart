import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// A receipt that prints itself out of a thermal printer.
///
/// The [child] is the full receipt paper content. It is measured once, then
/// revealed from behind the printer slot with a stepped feed curve — the
/// short advance-and-pause rhythm of a real thermal head — over [duration].
/// The printer body stays put above the slot; the strip grows downward
/// from the slot line in reading order (logo first, tear edge last), like
/// lines being printed onto the hanging paper one feed at a time.
///
/// Animation ownership rules:
/// - The controller is created in `initState` and forwarded once, after the
///   paper has been measured. Rebuilds from a watching parent (the checkout
///   state settling, an invoice arriving) never restart it; the parent keeps
///   the same element by giving this widget a stable key per receipt.
/// - Reduced motion (system setting or the design motion scope) shows the
///   finished receipt immediately, including when it turns on mid-print.
/// - The full paper height is reserved from the first measured frame, so
///   content below the receipt does not jump while it prints. Long receipts
///   simply make the page scroll; the reveal still runs inside that height.
class AnimatedThermalReceipt extends StatefulWidget {
  const AnimatedThermalReceipt({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1800),
  });

  /// The receipt paper content, at its natural full height.
  final Widget child;

  /// How long the strip takes to feed out. The stepped curve inside this
  /// duration is what makes it read as printing rather than sliding.
  final Duration duration;

  @override
  State<AnimatedThermalReceipt> createState() => _AnimatedThermalReceiptState();
}

class _AnimatedThermalReceiptState extends State<AnimatedThermalReceipt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _feed;
  final GlobalKey _paperKey = GlobalKey();
  double _paperHeight = 0;
  bool _started = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _feed = CurvedAnimation(
      parent: _controller,
      curve: const _ThermalFeedCurve(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndStart());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced =
        MediaQuery.disableAnimationsOf(context) ||
        DesignMotionScope.isReduced(context);
    if (reduced == _reduceMotion) return;
    _reduceMotion = reduced;
    if (reduced && _controller.isAnimating) {
      // Turning reduced motion on mid-print lands on the finished receipt
      // instead of freezing a half-printed strip on screen.
      _controller.stop();
      _controller.value = 1;
    } else if (!reduced &&
        _started &&
        _controller.value == 1 &&
        _paperHeight > 0) {
      // Motion came back before anything printed: run the reveal now.
      _controller.value = 0;
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedThermalReceipt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child != widget.child) {
      // The content changed height (e.g. an invoice row arrived). Remeasure
      // so the reserved slot height follows it; a finished reveal simply
      // shows the taller paper, a running one keeps its progress.
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndStart());
    }
  }

  void _measureAndStart() {
    if (!mounted) return;
    final box = _paperKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final measured = box.size.height;
    if ((measured - _paperHeight).abs() > 0.5) {
      setState(() => _paperHeight = measured);
    }
    if (_started) return;
    _started = true;
    if (_reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paper = KeyedSubtree(
      key: _paperKey,
      child: _ThermalPaperSurface(child: widget.child),
    );
    return AnimatedBuilder(
      animation: _feed,
      // The paper is built once and handed through; only the slot clip and
      // the printer LED change per frame, never the earned content.
      child: paper,
      builder: (context, child) {
        final visible = _paperHeight * _feed.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: _ThermalPrinterBody(printing: _controller.isAnimating),
            ),
            Padding(
              // Same inset as the printer slot above, so the strip's width
              // matches the mouth it feeds out of.
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: SizedBox(
                height: _paperHeight,
                child: ClipRect(
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // The strip grows downward from the slot in reading
                      // order: logo first, serrated tear edge last. The
                      // stepped feed curve supplies the mechanical pauses.
                      // The reserved height stays the full strip (above), so
                      // only this clip window grows — nothing below jumps.
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: ClipPath(
                          clipper: _VisibleHeightClipper(visible),
                          child: child!,
                        ),
                      ),
                      // Contact shadow where the strip leaves the slot.
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: AppSizes.px14,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColor.blackDefault.withValues(alpha: 0.20),
                                  AppColor.blackDefault.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Clips the strip to the height already fed out of the slot. The paper
/// keeps its full measured layout underneath, so measuring it never sees
/// the clip window feeding back into its own height.
class _VisibleHeightClipper extends CustomClipper<Path> {
  const _VisibleHeightClipper(this.visibleHeight);

  final double visibleHeight;

  @override
  Path getClip(Size size) {
    final height = visibleHeight.clamp(0.0, size.height).toDouble();
    return Path()..addRect(Rect.fromLTWH(0, 0, size.width, height));
  }

  @override
  bool shouldReclip(_VisibleHeightClipper oldClipper) =>
      oldClipper.visibleHeight != visibleHeight;
}

/// The stepped advance of a thermal head: short feeds with brief pauses,
/// easing out inside each step instead of one smooth slide.
class _ThermalFeedCurve extends Curve {
  const _ThermalFeedCurve() : steps = 7;

  final int steps;

  @override
  double transformInternal(double t) {
    final position = t * steps;
    final step = position.floor();
    if (step >= steps) return 1;
    final within = ((position - step) / 0.45).clamp(0.0, 1.0);
    return (step + Curves.easeOut.transform(within)) / steps;
  }
}

/// Serrated tear-off edge along the bottom of the strip.
class _SerratedBottomClipper extends CustomClipper<Path> {
  const _SerratedBottomClipper() : tooth = 8.0, depth = 5.0;

  final double tooth;
  final double depth;

  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - depth);
    final count = (size.width / tooth).ceil();
    final step = size.width / count;
    for (var i = count; i > 0; i--) {
      final x = i * step;
      path
        ..lineTo(x - step / 2, size.height)
        ..lineTo(x - step, size.height - depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_SerratedBottomClipper oldClipper) =>
      oldClipper.tooth != tooth || oldClipper.depth != depth;
}

/// Subtle procedural paper grain: fixed relative specks, drawn identically
/// at every size so the strip never shimmers while it feeds.
class _PaperGrainPainter extends CustomPainter {
  const _PaperGrainPainter();

  static final List<({double x, double y, double s})> _specks = () {
    final random = math.Random(20261229);
    return List.generate(260, (_) {
      return (
        x: random.nextDouble(),
        y: random.nextDouble(),
        s: 0.7 + random.nextDouble() * 1.1,
      );
    });
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColor.blackDefault.withValues(alpha: 0.035);
    for (final speck in _specks) {
      canvas.drawRect(
        Rect.fromLTWH(
          speck.x * size.width,
          speck.y * size.height,
          speck.s,
          speck.s,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperGrainPainter oldDelegate) => false;
}

/// The white strip itself: serrated tear edge, grain, curled-edge shading,
/// and a shadow that follows the serrated shape.
class _ThermalPaperSurface extends StatelessWidget {
  const _ThermalPaperSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PhysicalShape(
      clipper: const _SerratedBottomClipper(),
      color: AppColor.thermalPaper,
      elevation: AppElevation.floating,
      shadowColor: AppColor.blackDefault.withValues(alpha: 0.28),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _PaperGrainPainter()),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      AppColor.blackDefault.withValues(alpha: 0.055),
                      AppColor.blackDefault.withValues(alpha: 0),
                      AppColor.blackDefault.withValues(alpha: 0),
                      AppColor.blackDefault.withValues(alpha: 0.055),
                    ],
                    stops: const [0, 0.09, 0.91, 1],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// The brand-colour printer the white receipt strip feeds out of.
class _ThermalPrinterBody extends StatelessWidget {
  const _ThermalPrinterBody({required this.printing});

  /// Whether the strip is still feeding; lights the status lamp.
  final bool printing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSizes.px96,
      decoration: BoxDecoration(
        color: AppColor.primaryColor,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.r20),
          bottom: Radius.circular(AppRadius.r6),
        ),
        boxShadow: AppShadows.custom(
          color: AppColor.blackDefault.withValues(alpha: 0.30),
          blurRadius: AppSizes.px18,
          offset: const Offset(0, AppSpacing.sm),
        ),
      ),
      child: Stack(
        children: [
          // Light catching the top edge of the housing.
          Positioned(
            top: 0,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            height: 1,
            child: ColoredBox(
              color: AppColor.whiteColor.withValues(alpha: 0.28),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.px14),
              child: ClipOval(
                child: SizedBox.square(
                  dimension: AppSizes.px40,
                  child: Image.asset(
                    AppImages.logo,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
          ),
          // Status lamp: bright while feeding, dimmed once printed.
          PositionedDirectional(
            top: AppSpacing.md,
            end: AppSpacing.lg,
            child: Container(
              width: AppSizes.px8,
              height: AppSizes.px8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.whiteColor.withValues(
                  alpha: printing ? 1 : 0.48,
                ),
                boxShadow: printing
                    ? AppShadows.custom(
                        color: AppColor.whiteColor.withValues(alpha: 0.5),
                        blurRadius: AppSizes.px6,
                        offset: Offset.zero,
                      )
                    : null,
              ),
            ),
          ),
          // The slot the paper emerges from: a dark inset mouth with the
          // bar of light on its top rim.
          Positioned(
            bottom: 0,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(horizontal: AppSizes.px2),
                  color: AppColor.whiteColor.withValues(alpha: 0.14),
                ),
                Container(
                  height: AppSizes.px14,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColor.blackDefault, AppColor.inkDefault],
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(AppRadius.r6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
