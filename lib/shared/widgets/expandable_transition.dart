import 'dart:async';

import 'package:expandable_animation/expandable_animation.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/product_reviews_repository.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';

/// Builds the collapsed source. [open] starts the expansion exactly once per
/// intentional activation; [slotTag] pairs the source's shared element (the
/// product image) with the one in the expanded page.
///
/// [suppressGlobalKeys] is true from the activation frame until the page has
/// collapsed back: the package mounts a copy of the source while the source
/// itself stays mounted, so any GlobalKey inside the source (the fly-to-cart
/// anchor's capture boundary) would exist twice. Builders omit such wrappers
/// while it is set; the anchor is unreachable while expanded and returns the
/// moment the card is back.
typedef ExpandableChildBuilder = Widget Function(
  BuildContext context,
  VoidCallback open,
  Object slotTag,
  bool suppressGlobalKeys,
);

/// Builds the expanded page for [slotTag]'s flight.
typedef ExpandableExpandedBuilder = Widget Function(
  BuildContext context,
  Object slotTag,
);

/// Marks everything inside an expanded page.
///
/// Product cards inside the page (the "goes well with" pairs, related
/// products) must not register their own shared-element slots into the
/// outer transition's registry: their elements remount whenever the card
/// rebuilds under the animating surface, which the package reports as a
/// duplicate slot tag. Such cards still morph when tapped (a nested
/// expansion); they simply fly no slot of their own.
class ExpandableTransitionScope extends InheritedWidget {
  const ExpandableTransitionScope({super.key, required super.child});

  static bool isInsideExpanded(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExpandableTransitionScope>() !=
      null;

  @override
  bool updateShouldNotify(ExpandableTransitionScope oldWidget) => false;
}

/// Pure decisions for the expandable transitions, kept apart from widgets so
/// the guards can be tested without pumping a route.
class ProductTransitionCoordinator {
  const ProductTransitionCoordinator._();

  /// An activation may expand from rest, or reverse a collapse already under
  /// way. Activations while expanding/expanded are ignored, which is what
  /// stops a rapid double-tap from pushing the page twice.
  static bool canExpand({
    required bool enabled,
    required ExpandableAnimationPhase phase,
  }) =>
      enabled &&
      (phase == ExpandableAnimationPhase.collapsed ||
          phase == ExpandableAnimationPhase.collapsing);

  /// Reduced motion (OS accessibility setting or the published reduced
  /// preset) collapses the morph to an instant transition.
  static bool isReducedMotion(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      DesignMotionScope.presetOf(context) == DesignMotionPreset.reduced;

  static Duration openDuration(bool reduced, DesignMotionPreset preset) =>
      reduced
      ? Duration.zero
      : MotionTokens.forPreset(MotionTokens.productExpand, preset);

  static Duration closeDuration(bool reduced, DesignMotionPreset preset) =>
      reduced
      ? Duration.zero
      : MotionTokens.forPreset(MotionTokens.productCollapse, preset);

  /// Drag-to-dismiss tuning: a deliberate pull down from rest dismisses, a
  /// scroll inside the page does not (the package only starts the drag when
  /// a scrollable is already at its top).
  static const ExpandableAnimationGestureConfig gestureConfig =
      ExpandableAnimationGestureConfig(
        dismissThreshold: 0.18,
        velocityThreshold: 650,
        minScale: 0.92,
        dragResistance: 0.85,
        enableHapticFeedback: false,
        dismissFromScrollableContent: true,
        clampScrollPhysics: true,
        matchReleaseVelocity: true,
        dismissDirections: <ExpandableAnimationDismissDirection>{
          ExpandableAnimationDismissDirection.down,
        },
      );
}

/// A shared element inside an expandable transition. The cart-animation
/// anchor must stay *outside* this slot: the package draws a flying copy of
/// the slot's child, and the anchor's GlobalKey would be duplicated by it.
class AppExpandableSlot extends StatelessWidget {
  const AppExpandableSlot({
    super.key,
    required this.tag,
    required this.child,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
  });

  final Object tag;
  final Widget child;
  final BoxFit fit;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) => ExpandableAnimationSlot(
    tag: tag,
    fit: fit,
    borderRadius: borderRadius,
    child: child,
  );
}

/// Centralized card-to-fullscreen morph around `expandable_animation`.
///
/// The package's own tap handling stays off (`expandOnTap: false`): the
/// wrapped card keeps its existing InkWell/GestureDetector, so its inner
/// Add-to-Cart, Favorite and quantity controls keep winning their gestures
/// exactly as before, and only the card's own activation expands. When no
/// root Navigator is reachable the [fallback] runs the caller's original
/// navigation instead — the transition is presentation only and must never
/// be the thing standing between the customer and the page.
class AppExpandableTransition extends StatefulWidget {
  const AppExpandableTransition({
    super.key,
    required this.childBuilder,
    required this.expandedBuilder,
    this.enabled = true,
    this.onOpen,
    this.fallback,
    this.enableDragToDismiss = true,
    this.borderRadius,
    this.expandedBorderRadius,
    this.collapsedColor,
    this.expandedColor,
  });

  final ExpandableChildBuilder childBuilder;
  final ExpandableExpandedBuilder expandedBuilder;

  /// When false, activations go straight to [fallback].
  final bool enabled;

  /// Side effect of an intentional open (e.g. recording product interest),
  /// run once, only on the expandable path.
  final VoidCallback? onOpen;

  /// The original navigation, used when expansion is disabled or no
  /// Navigator can host the route.
  final VoidCallback? fallback;

  final bool enableDragToDismiss;
  final BorderRadiusGeometry? borderRadius;
  final BorderRadiusGeometry? expandedBorderRadius;
  final Color? collapsedColor;
  final Color? expandedColor;

  @override
  State<AppExpandableTransition> createState() =>
      _AppExpandableTransitionState();
}

class _AppExpandableTransitionState extends State<AppExpandableTransition> {
  final ExpandableAnimationController _controller =
      ExpandableAnimationController();

  /// Identity of this one source card. Deliberately not the product id: the
  /// same product can be on screen in several sections at once, and the
  /// package requires the tag to be unique in its navigator.
  late final Object _sourceTag = Object();
  late final Object _slotTag = Object();

  /// Instances the expanded page needs, resolved lazily from this card's own
  /// context at activation time. The package carries inherited *themes*
  /// into its route but not providers below the Navigator; in the real app
  /// every provider sits above MaterialApp so they are inherited anyway,
  /// and re-providing the same instances (`.value`, never owned, never
  /// disposed here) keeps previews and tests that host providers inside a
  /// route working too. Nothing is read during build.
  _CapturedProviders? _captured;

  void _captureProviders() {
    _captured = _CapturedProviders(
      branch: context.maybeRead<BranchCubit>(),
      favorites: context.maybeRead<FavoritesCubit>(),
      cart: context.maybeRead<CartCubit>(),
      design: context.maybeRead<DesignCubit>(),
      catalog: context.maybeRead<CatalogRepository>(),
      productRepository: context.maybeRead<ProductRepository>(),
      reviews: context.maybeRead<ProductReviewsRepository>(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _suppressGlobalKeys = false;
  bool _opening = false;

  void _open() {
    unawaited(_openAsync());
  }

  Future<void> _openAsync() async {
    if (!mounted || _opening) return;
    if (!ProductTransitionCoordinator.canExpand(
      enabled: widget.enabled,
      phase: _controller.phase,
    )) {
      // A second tap mid-flight is swallowed; a tap while expansion is
      // disabled falls back when the caller gave one. Collapsing taps were
      // allowed through canExpand above and reverse the flight below.
      if (!widget.enabled) widget.fallback?.call();
      return;
    }
    if (Navigator.maybeOf(context, rootNavigator: true) == null) {
      widget.fallback?.call();
      return;
    }
    _opening = true;
    try {
      if (!_suppressGlobalKeys) {
        // Rebuild the source without GlobalKeys first, so the copy the
        // package captures for its collapsed layer holds none either.
        setState(() => _suppressGlobalKeys = true);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
      }
      _captureProviders();
      widget.onOpen?.call();
      await _controller.expand();
      if (mounted &&
          _suppressGlobalKeys &&
          _controller.phase == ExpandableAnimationPhase.collapsed) {
        // Expansion never started (or was interrupted) and no collapse
        // callback will come: give the source its capture boundary back.
        setState(() => _suppressGlobalKeys = false);
      }
    } finally {
      _opening = false;
    }
  }

  void _handlePhaseChanged(ExpandableAnimationPhase phase) {
    if (phase == ExpandableAnimationPhase.collapsed &&
        _suppressGlobalKeys &&
        mounted) {
      setState(() => _suppressGlobalKeys = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = ProductTransitionCoordinator.isReducedMotion(context);
    final preset = DesignMotionScope.presetOf(context);
    return ExpandableAnimation(
      controller: _controller,
      tag: _sourceTag,
      expandOnTap: false,
      enabled: true,
      mode: const ExpandableAnimationMode.fullscreen(),
      duration: ProductTransitionCoordinator.openDuration(reduced, preset),
      reverseDuration: ProductTransitionCoordinator.closeDuration(
        reduced,
        preset,
      ),
      curve: MotionTokens.productExpandCurve,
      reverseCurve: MotionTokens.productCollapseCurve,
      borderRadius: widget.borderRadius?.resolve(Directionality.of(context)),
      expandedBorderRadius: (widget.expandedBorderRadius ?? BorderRadius.zero)
          .resolve(Directionality.of(context)),
      collapsedColor: widget.collapsedColor,
      expandedColor: widget.expandedColor,
      backgroundBlur: 0,
      enableDragToDismiss: widget.enableDragToDismiss,
      gestureConfig: ProductTransitionCoordinator.gestureConfig,
      respectReducedMotion: true,
      hideSourceWhileExpanded: true,
      useRootNavigator: true,
      expandedBuilder: (context) {
        final Widget page = ExpandableTransitionScope(
          child: widget.expandedBuilder(context, _slotTag),
        );
        final captured = _captured;
        if (captured == null) return page;
        return captured.wrap(page);
      },
      onPhaseChanged: _handlePhaseChanged,
      // expandable_animation renders a second copy of this child in its own
      // overlay route. That route is outside the source Scaffold's Material,
      // while cart-card controls still contain InkWells. Give both the live
      // source and the captured overlay copy a transparent material surface;
      // inner cards retain their existing shape, clipping, and ink decoration.
      child: Material(
        type: MaterialType.transparency,
        child: widget.childBuilder(
          context,
          _open,
          _slotTag,
          _suppressGlobalKeys,
        ),
      ),
    );
  }
}

/// The provider instances an expanded details page reads. All optional: a
/// missing one simply means the page's own fallbacks apply, exactly as they
/// would on the named route in the same host.
class _CapturedProviders {
  const _CapturedProviders({
    this.branch,
    this.favorites,
    this.cart,
    this.design,
    this.catalog,
    this.productRepository,
    this.reviews,
  });

  final BranchCubit? branch;
  final FavoritesCubit? favorites;
  final CartCubit? cart;
  final DesignCubit? design;
  final CatalogRepository? catalog;
  final ProductRepository? productRepository;
  final ProductReviewsRepository? reviews;

  Widget wrap(Widget child) {
    Widget result = child;
    final repositories = <RepositoryProvider<dynamic>>[
      if (catalog != null)
        RepositoryProvider<CatalogRepository>.value(value: catalog!),
      if (productRepository != null)
        RepositoryProvider<ProductRepository>.value(value: productRepository!),
      if (reviews != null)
        RepositoryProvider<ProductReviewsRepository>.value(value: reviews!),
    ];
    if (repositories.isNotEmpty) {
      result = MultiRepositoryProvider(providers: repositories, child: result);
    }
    final blocs = <BlocProvider<dynamic>>[
      if (branch != null) BlocProvider<BranchCubit>.value(value: branch!),
      if (favorites != null)
        BlocProvider<FavoritesCubit>.value(value: favorites!),
      if (cart != null) BlocProvider<CartCubit>.value(value: cart!),
      if (design != null) BlocProvider<DesignCubit>.value(value: design!),
    ];
    if (blocs.isNotEmpty) {
      result = MultiBlocProvider(providers: blocs, child: result);
    }
    return result;
  }
}

/// Product card → the existing product details page, with the product image
/// flying between the card and the details hero through [AppExpandableSlot].
class ExpandableProductTransition extends StatelessWidget {
  const ExpandableProductTransition({
    super.key,
    required this.product,
    required this.childBuilder,
    this.enabled = true,
    this.onOpen,
    this.fallback,
    this.borderRadius,
  });

  final ProductModel product;
  final ExpandableChildBuilder childBuilder;
  final bool enabled;
  final VoidCallback? onOpen;
  final VoidCallback? fallback;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) => AppExpandableTransition(
    enabled: enabled,
    onOpen: onOpen,
    fallback: fallback,
    borderRadius: borderRadius,
    collapsedColor: AppColor.cardSurface,
    expandedColor: AppColor.cardSurface,
    childBuilder: childBuilder,
    expandedBuilder: (context, slotTag) =>
        ProductDetailsPage(product: product, expandableSlotTag: slotTag),
  );
}

/// Bundle row → the existing bundle details page. No shared-element slot:
/// a bundle tile's picture (when it has one) is not the details page's
/// first component picture, so only the container morphs.
class ExpandableBundleTransition extends StatelessWidget {
  const ExpandableBundleTransition({
    super.key,
    required this.bundle,
    required this.childBuilder,
    this.enabled = true,
    this.onOpen,
    this.fallback,
    this.borderRadius,
  });

  final BundleModel bundle;
  final ExpandableChildBuilder childBuilder;
  final bool enabled;
  final VoidCallback? onOpen;
  final VoidCallback? fallback;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) => AppExpandableTransition(
    enabled: enabled,
    onOpen: onOpen,
    fallback: fallback,
    borderRadius: borderRadius,
    collapsedColor: AppColor.cardSurface,
    expandedColor: AppColor.cardSurface,
    childBuilder: childBuilder,
    expandedBuilder: (context, slotTag) => BundleDetailsPage(bundle: bundle),
  );
}
