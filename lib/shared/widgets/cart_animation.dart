import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

typedef CartAnimationCapture = ({ui.Image image, Rect rect});

/// A stable handle placed around the product image shown at the add origin.
///
/// The overlay takes a small, bounded snapshot of the already-painted image;
/// it never creates another network image request or another image decoder.
class CartAnimationAnchor {
  final GlobalKey _key = GlobalKey();

  /// Puts the existing, already-loaded image behind a capture boundary.
  Widget wrap(Widget child) => RepaintBoundary(key: _key, child: child);

  Future<CartAnimationCapture?> capture(BuildContext context) async {
    final renderObject = _key.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary ||
        !renderObject.attached ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty ||
        renderObject.debugNeedsPaint ||
        !_containsPaintedImage(renderObject)) {
      return null;
    }

    final box = renderObject;
    final topLeft = box.localToGlobal(Offset.zero);
    final rect = topLeft & box.size;
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final longestSide = math.max(box.size.width, box.size.height);
    final pixelRatio = math.min(
      math.min(devicePixelRatio, 2.0),
      512 / longestSide,
    );
    if (pixelRatio <= 0) return null;

    try {
      return (image: await box.toImage(pixelRatio: pixelRatio), rect: rect);
    } catch (_) {
      // The image can detach between the render-object check and capture when
      // a route is dismissed. Skipping motion is safer than retaining a layer.
      return null;
    }
  }

  bool _containsPaintedImage(RenderObject root) {
    var found = false;
    void visit(RenderObject child) {
      if (child is RenderImage && child.image != null) found = true;
      if (found) return;
      child.visitChildren(visit);
    }

    visit(root);
    return found;
  }
}

/// Makes one app-owned animation controller available on every root route.
class CartAnimationScope extends InheritedWidget {
  const CartAnimationScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final CartAnimationController controller;

  static CartAnimationController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CartAnimationScope>()
      ?.controller;

  @override
  bool updateShouldNotify(CartAnimationScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// Owns the bounded fly-to-cart overlays and the dynamically registered cart
/// destination. Its lifetime is the app shell, not an individual product page.
class CartAnimationController {
  CartAnimationController({required this._vsync});

  static const int _maxFlights = 3;

  final TickerProvider _vsync;
  final List<_CartFlight> _flights = [];
  OverlayEntry? _entry;
  GlobalKey? _targetKey;
  VoidCallback? _onArrive;
  bool _disposed = false;

  /// Called by [CartAnimationTarget] when the rendered cart icon is available.
  void registerTarget(GlobalKey key, VoidCallback onArrive) {
    if (_disposed) return;
    _targetKey = key;
    _onArrive = onArrive;
  }

  /// Clears only the target that is being detached; another shell may already
  /// have registered its own destination.
  void unregisterTarget(GlobalKey key) {
    if (_targetKey != key) return;
    _targetKey = null;
    _onArrive = null;
  }

  /// Plays one product image after the caller has verified its cart mutation.
  ///
  /// Haptics still answer a successful cart add if an image/target is missing.
  Future<void> flyToCart({
    required BuildContext context,
    required CartAnimationAnchor? source,
    Future<CartAnimationCapture?>? preparedCapture,
  }) async {
    unawaited(_lightImpact());
    if (_disposed || source == null || DesignMotionScope.isReduced(context)) {
      await _discardCapture(preparedCapture);
      return;
    }

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final targetContext = _targetKey?.currentContext;
    final targetObject = targetContext?.findRenderObject();
    final overlayObject = overlay?.context.findRenderObject();
    if (overlay == null ||
        targetObject is! RenderBox ||
        !targetObject.attached ||
        overlayObject is! RenderBox ||
        !overlayObject.attached) {
      await _discardCapture(preparedCapture);
      return;
    }

    final capture = await (preparedCapture ?? source.capture(context));
    if (_disposed || capture == null) {
      capture?.image.dispose();
      return;
    }

    final latestTarget = _targetKey?.currentContext?.findRenderObject();
    if (latestTarget is! RenderBox ||
        !latestTarget.attached ||
        !overlayObject.attached) {
      capture.image.dispose();
      return;
    }

    final globalTarget = latestTarget.localToGlobal(
      latestTarget.size.center(Offset.zero),
    );
    final destination = overlayObject.globalToLocal(globalTarget);
    final origin = overlayObject.globalToLocal(capture.rect.center);
    final sourceSize = math.min(
      math.min(capture.rect.width, capture.rect.height),
      76.0,
    );

    if (_flights.length >= _maxFlights) {
      _removeFlight(_flights.first, arrived: false);
    }

    final flight = _CartFlight(
      image: capture.image,
      origin: origin,
      destination: destination,
      size: sourceSize.clamp(32.0, 76.0),
      controller: AnimationController(
        vsync: _vsync,
        duration: MotionTokens.cartFlightTotal,
      ),
    );
    _flights.add(flight);
    _entry ??= OverlayEntry(builder: _buildOverlay);
    if (!_entry!.mounted) overlay.insert(_entry!);
    _entry!.markNeedsBuild();

    flight.controller.forward().then<void>(
      (_) => _removeFlight(flight, arrived: true),
      onError: (Object _, StackTrace _) =>
          _removeFlight(flight, arrived: false),
    );
  }

  void discardCapture(Future<CartAnimationCapture?>? preparedCapture) {
    unawaited(_discardCapture(preparedCapture));
  }

  Future<void> _discardCapture(
    Future<CartAnimationCapture?>? preparedCapture,
  ) async {
    if (preparedCapture == null) return;
    final capture = await preparedCapture;
    capture?.image.dispose();
  }

  Widget _buildOverlay(BuildContext context) =>
      _FlyToCartOverlay(flights: List<_CartFlight>.unmodifiable(_flights));

  void _removeFlight(_CartFlight flight, {required bool arrived}) {
    if (!_flights.remove(flight)) return;
    flight.dispose();
    if (arrived && !_disposed) _onArrive?.call();
    if (_flights.isEmpty) {
      _entry?.remove();
      _entry?.dispose();
      _entry = null;
    } else {
      _entry?.markNeedsBuild();
    }
  }

  Future<void> _lightImpact() async {
    try {
      await HapticFeedback.lightImpact();
    } on Exception {
      // Haptics are an optional platform enhancement, never a cart failure.
    }
  }

  @visibleForTesting
  int get activeFlightCount => _flights.length;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final flight in List<_CartFlight>.of(_flights)) {
      _removeFlight(flight, arrived: false);
    }
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    _targetKey = null;
    _onArrive = null;
  }
}

/// The overlay surface, with one isolated animated image per accepted add.
class _FlyToCartOverlay extends StatelessWidget {
  const _FlyToCartOverlay({required this.flights});

  final List<_CartFlight> flights;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [for (final flight in flights) _FlyingProductImage(flight)],
      ),
    ),
  );
}

class _FlyingProductImage extends StatelessWidget {
  const _FlyingProductImage(this.flight);

  final _CartFlight flight;

  @override
  Widget build(BuildContext context) {
    final lift = CurvedAnimation(
      parent: flight.controller,
      curve: const Interval(0, 0.2, curve: MotionTokens.cartLiftCurve),
    );
    final travel = CurvedAnimation(
      parent: flight.controller,
      curve: const Interval(0.19, 1, curve: MotionTokens.cartFlightCurve),
    );
    return AnimatedBuilder(
      animation: flight.controller,
      child: RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.r14),
          child: RawImage(
            image: flight.image,
            width: flight.size,
            height: flight.size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
      builder: (context, child) {
        final raw = flight.controller.value;
        final center = raw < 0.2
            ? Offset.lerp(
                flight.origin,
                flight.origin - const Offset(0, 13),
                lift.value,
              )!
            : _bezier(
                flight.origin - const Offset(0, 13),
                flight.control,
                flight.destination,
                travel.value,
              );
        final scale = raw < 0.2
            ? 1 - (lift.value * 0.08)
            : 0.92 - (travel.value * 0.76);
        final direction = flight.destination.dx >= flight.origin.dx ? 1 : -1;
        final rotation = direction * 0.075 * math.sin(travel.value * math.pi);
        final fade = raw < 0.9 ? 1.0 : (1 - ((raw - 0.9) / 0.1));
        return Positioned(
          left: center.dx - flight.size / 2,
          top: center.dy - flight.size / 2,
          width: flight.size,
          height: flight.size,
          child: Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Transform.rotate(
              angle: rotation,
              child: Transform.scale(
                scale: scale.clamp(0.12, 1.0),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  static Offset _bezier(Offset start, Offset control, Offset end, double t) {
    final inverse = 1 - t;
    return start * (inverse * inverse) +
        control * (2 * inverse * t) +
        end * (t * t);
  }
}

class _CartFlight {
  _CartFlight({
    required this.image,
    required this.origin,
    required this.destination,
    required this.size,
    required this.controller,
  });

  final ui.Image image;
  final Offset origin;
  final Offset destination;
  final double size;
  final AnimationController controller;

  Offset get control {
    final delta = destination - origin;
    final arc = math.min(110.0, delta.distance * 0.18);
    return Offset.lerp(origin, destination, 0.5)! - Offset(0, arc);
  }

  void dispose() {
    controller.stop();
    controller.dispose();
    image.dispose();
  }
}

/// Registers the actual rendered cart icon position and supplies its arrival
/// spring. Quantity remains owned by [CartCubit], not this animation system.
class CartAnimationTarget extends StatefulWidget {
  const CartAnimationTarget({
    super.key,
    required this.controller,
    required this.child,
  });

  final CartAnimationController controller;
  final Widget child;

  @override
  State<CartAnimationTarget> createState() => _CartAnimationTargetState();
}

class _CartAnimationTargetState extends State<CartAnimationTarget>
    with SingleTickerProviderStateMixin {
  final GlobalKey _targetKey = GlobalKey();
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: MotionTokens.cartBounce,
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.09,
      ).chain(CurveTween(curve: MotionTokens.cartLiftCurve)),
      weight: 45,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.09,
        end: 0.98,
      ).chain(CurveTween(curve: MotionTokens.cartFlightCurve)),
      weight: 30,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.98,
        end: 1.0,
      ).chain(CurveTween(curve: MotionTokens.easeOutCurve)),
      weight: 25,
    ),
  ]).animate(_bounce);

  @override
  void initState() {
    super.initState();
    widget.controller.registerTarget(_targetKey, _arrive);
  }

  @override
  void didUpdateWidget(covariant CartAnimationTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.unregisterTarget(_targetKey);
      widget.controller.registerTarget(_targetKey, _arrive);
    }
  }

  void _arrive() {
    if (mounted) _bounce.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.unregisterTarget(_targetKey);
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: _scale,
    child: KeyedSubtree(key: _targetKey, child: widget.child),
  );
}

/// Smoothly morphs only the authoritative count supplied by the cart state.
class AnimatedCartBadge extends StatelessWidget {
  const AnimatedCartBadge({
    super.key,
    required this.count,
    required this.child,
  });

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: S.navCart,
    value: '$count',
    liveRegion: true,
    child: ExcludeSemantics(
      child: count == 0
          ? child
          : Badge(
              label: AnimatedSwitcher(
                duration: MotionTokens.cartBadge,
                switchInCurve: MotionTokens.easeOutCurve,
                switchOutCurve: MotionTokens.easeInCurve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.78,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Text('$count', key: ValueKey<int>(count)),
              ),
              child: child,
            ),
    ),
  );
}

/// A declaration of the line a UI action is about to add.
///
/// The button captures the current quantity immediately before calling the
/// existing CartCubit mutation, then checks its authoritative state afterward.
class CartAdditionSpec {
  CartAdditionSpec._({
    required this.getCart,
    required this.requestedQuantity,
    required this.matches,
  });

  /// Resolves the cart at tap time, not while a product card is built.
  final CartCubit Function() getCart;
  final int requestedQuantity;
  final bool Function(CartItem item) matches;

  CartAdditionAttempt capture() {
    final before = getCart().state;
    return CartAdditionAttempt._(
      previousQuantity: CartAdditionAttempt._quantity(before.items, matches),
      requestedQuantity: requestedQuantity,
      matches: matches,
    );
  }

  factory CartAdditionSpec.product({
    required CartCubit Function() getCart,
    required ProductModel product,
    int quantity = 1,
    String note = '',
    List<String> optionValueIds = const [],
  }) {
    final optionIds = CartAdditionAttempt._sortedOptionIds(optionValueIds);
    bool matches(CartItem item) =>
        item.product.id == product.id &&
        item.note == note &&
        CartAdditionAttempt._sameOptionIds(item.optionValueIds, optionIds);
    return CartAdditionSpec._(
      getCart: getCart,
      requestedQuantity: quantity.clamp(1, 99),
      matches: matches,
    );
  }

  factory CartAdditionSpec.bundle({
    required CartCubit Function() getCart,
    required String bundleId,
    int quantity = 1,
    String note = '',
    List<String> optionValueIds = const [],
  }) {
    final optionIds = CartAdditionAttempt._sortedOptionIds(optionValueIds);
    bool matches(CartItem item) =>
        item.isBundle &&
        item.bundleId == bundleId &&
        item.note == note &&
        CartAdditionAttempt._sameOptionIds(item.optionValueIds, optionIds);
    return CartAdditionSpec._(
      getCart: getCart,
      requestedQuantity: quantity.clamp(1, 99),
      matches: matches,
    );
  }

  factory CartAdditionSpec.personalBundle({
    required CartCubit Function() getCart,
    required String customerBundleId,
    int quantity = 1,
  }) {
    bool matches(CartItem item) =>
        item.isBundle && item.customerBundleId == customerBundleId;
    return CartAdditionSpec._(
      getCart: getCart,
      requestedQuantity: quantity.clamp(1, 99),
      matches: matches,
    );
  }
}

/// A snapshot of one intended line before a UI add; lets buttons distinguish
/// an accepted quantity change from CartCubit rejecting an item-limit addition.
class CartAdditionAttempt {
  CartAdditionAttempt._({
    required this.previousQuantity,
    required this.requestedQuantity,
    required this.matches,
  });

  final int previousQuantity;
  final int requestedQuantity;
  final bool Function(CartItem item) matches;

  factory CartAdditionAttempt.product({
    required CartState before,
    required ProductModel product,
    int quantity = 1,
    String note = '',
    List<String> optionValueIds = const [],
  }) {
    final optionIds = _sortedOptionIds(optionValueIds);
    bool matches(CartItem item) =>
        item.product.id == product.id &&
        item.note == note &&
        _sameOptionIds(item.optionValueIds, optionIds);
    return CartAdditionAttempt._(
      previousQuantity: _quantity(before.items, matches),
      requestedQuantity: quantity.clamp(1, 99),
      matches: matches,
    );
  }

  factory CartAdditionAttempt.bundle({
    required CartState before,
    required String bundleId,
    int quantity = 1,
    String note = '',
    List<String> optionValueIds = const [],
  }) {
    final optionIds = _sortedOptionIds(optionValueIds);
    bool matches(CartItem item) =>
        item.isBundle &&
        item.bundleId == bundleId &&
        item.note == note &&
        _sameOptionIds(item.optionValueIds, optionIds);
    return CartAdditionAttempt._(
      previousQuantity: _quantity(before.items, matches),
      requestedQuantity: quantity.clamp(1, 99),
      matches: matches,
    );
  }

  factory CartAdditionAttempt.personalBundle({
    required CartState before,
    required String customerBundleId,
    int quantity = 1,
  }) {
    bool matches(CartItem item) =>
        item.isBundle && item.customerBundleId == customerBundleId;
    return CartAdditionAttempt._(
      previousQuantity: _quantity(before.items, matches),
      requestedQuantity: quantity.clamp(1, 99),
      matches: matches,
    );
  }

  bool wasAccepted(CartState current) {
    final expected = math.min(previousQuantity + requestedQuantity, 99);
    if (expected <= previousQuantity) return false;
    return _quantity(current.items, matches) >= expected;
  }

  static int _quantity(List<CartItem> items, bool Function(CartItem) matches) {
    for (final item in items) {
      if (matches(item)) return item.quantity;
    }
    return 0;
  }

  static List<String> _sortedOptionIds(List<String> ids) => [
    for (final id in ids)
      if (id.trim().isNotEmpty) id,
  ]..sort();

  static bool _sameOptionIds(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }
}
