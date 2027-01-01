import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_favorite_button.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_price.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/animated_add_to_cart_button.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/expandable_transition.dart';

/// Shared reusable product card used across the entire application.
///
/// All product-list and cart pages must use this component instead of
/// variants. The card displays the product's primary image from
/// the database, falls back to a neutral unavailable state when no image is
/// available, and uses [CachedNetworkImage] for loading and caching the remote
/// image.
class ProductCard extends StatelessWidget {
  /// Shared height for customer catalogue product cards, in logical pixels.
  static const double cardHeight = AppDimensions.productCardHeight;

  /// Legacy sizing token retained for existing callers; grids use [cardHeight].
  @Deprecated('Product card grids now use a fixed cardHeight.')
  static const double cardAspectRatio = AppDimensions.productCardAspect;

  /// Width of a card inside a horizontal strip (home carousel), in logical
  /// pixels.
  static const double stripWidth = AppDimensions.productCardWidth;

  /// Compatibility alias for the shared product card height.
  @Deprecated('Use cardHeight.')
  static const double stripHeight = cardHeight;

  const ProductCard({
    super.key,
    required this.product,
    this.quantity,
    this.onIncrement,
    this.onDecrement,
    this.showFavorite = true,
    this.note = '',
    this.lineId,
    this.unitPrice,
    this.onTap,
    this.showPrice = true,
    this.designScreenKey = 'home',
    this.enableExpandableTransition = true,
    this.isPlaceholder = false,
    this.pricePending = false,
  });

  final ProductModel product;
  final int? quantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final bool showFavorite;
  final String note;
  final String? lineId;
  final double? unitPrice;
  final VoidCallback? onTap;

  /// إظهار السعر داخل البطاقة. القيمة الافتراضية تُبقي البطاقة كما هي
  /// في كل شاشات التطبيق؛ تُطفأ من مستند التصميم وحده.
  final bool showPrice;

  /// Page contract key used when resolving an optional screen preset.
  final String designScreenKey;

  /// Morph this card into the product details page on tap. A card with a
  /// caller [onTap], a cart-row card, or a caller that turns this off keeps
  /// the original named-route navigation (and its Hero flight) untouched.
  final bool enableExpandableTransition;

  /// Presentation-only mode used by the loading skeleton. The very same
  /// layout renders, but no cubit is watched or read, no shared-element slot
  /// or cart anchor is registered, and every action is structurally disabled.
  /// The surrounding [AppSkeletonizer] also blocks pointer/focus semantics.
  final bool isPlaceholder;

  /// Home presentation-cache card while its branch commercial record is being
  /// refreshed. The cached model carries `NaN`, never a displayed zero price.
  final bool pricePending;

  bool get _isCart => quantity != null;
  bool get _priceUnverified => pricePending || product.presentationOnly;

  /// The price of one piece before the discount, when one applies.
  ///
  /// A variant carries the option deltas on top of the product price, so the
  /// price before the discount of the variant is the price before the
  /// discount of the product plus the same deltas.
  double? get _oldUnitPrice {
    final oldPrice = product.oldPrice;
    if (oldPrice == null) return null;
    final effective = unitPrice ?? product.price;
    final old = oldPrice + (effective - product.price);
    return old > effective ? old : null;
  }

  @override
  Widget build(BuildContext context) {
    if (_isCart) {
      if (enableExpandableTransition && onTap == null && !isPlaceholder) {
        return ExpandableProductTransition(
          product: product,
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
          fallback: () => _openDetails(context),
          childBuilder: (context, open, slotTag, suppressGlobalKeys) =>
              _buildCartCard(context, onOpenDetails: open, slotTag: slotTag),
        );
      }
      return _buildCartCard(context);
    }
    final variant =
        context
            .maybeRead<DesignCubit>()
            ?.state
            .theme
            .componentVariantsForScreen(designScreenKey)
            .productCard ??
        ProductCardVariant.classic;
    final editorial = variant == ProductCardVariant.editorial;
    final compact = variant == ProductCardVariant.compact;
    final heroTag = Object();
    final animationAnchor = CartAnimationAnchor();
    // Cards inside an already-expanded page (related products) morph on
    // tap but fly no slot of their own; see ExpandableTransitionScope.
    final insideExpanded = ExpandableTransitionScope.isInsideExpanded(context);

    // The expandable morph replaces the named-route push for this tap only;
    // a caller-supplied onTap keeps owning navigation. The card's own
    // InkWell still fires the open, so the inner Add/Favorite buttons keep
    // winning their gestures and never expand the page.
    if (enableExpandableTransition &&
        onTap == null &&
        !isPlaceholder &&
        !_priceUnverified) {
      return ExpandableProductTransition(
        product: product,
        borderRadius: BorderRadius.circular(
          editorial ? AppRadius.r24 : AppRadius.r18,
        ),
        fallback: () => _openDetails(context, heroTag: heroTag),
        childBuilder: (context, open, slotTag, suppressGlobalKeys) =>
            _buildCatalogCard(
              context,
              editorial: editorial,
              compact: compact,
              heroTag: heroTag,
              animationAnchor: animationAnchor,
              slotTag: insideExpanded ? null : slotTag,
              suppressGlobalKeys: suppressGlobalKeys,
              onOpenDetails: open,
            ),
      );
    }
    return _buildCatalogCard(
      context,
      editorial: editorial,
      compact: compact,
      heroTag: heroTag,
      animationAnchor: animationAnchor,
      slotTag: null,
      suppressGlobalKeys: false,
      onOpenDetails: () => _openDetails(context, heroTag: heroTag),
    );
  }

  Widget _buildCatalogCard(
    BuildContext context, {
    required bool editorial,
    required bool compact,
    required Object heroTag,
    required CartAnimationAnchor animationAnchor,
    required Object? slotTag,
    required bool suppressGlobalKeys,
    required VoidCallback onOpenDetails,
  }) {
    // Grid cards receive a finite cell width, while carousel children are
    // unbounded horizontally. Both use the same fixed logical height.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isStrip = !constraints.maxWidth.isFinite;
        final width = isStrip ? stripWidth : constraints.maxWidth;
        return SizedBox(
          width: width,
          height: cardHeight,
          child: Material(
            color:
                (DesignScreenTheme.surfaceOf(context) ?? AppColor.cardSurface),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                editorial ? AppRadius.r24 : AppRadius.r18,
              ),
              side: BorderSide(color: AppColor.borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: isPlaceholder ? null : onOpenDetails,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildProductImage(
                          context,
                          heroTag,
                          animationAnchor,
                          editorial: editorial,
                          slotTag: slotTag,
                          suppressGlobalKeys: suppressGlobalKeys,
                        ),
                        if (showFavorite && !isPlaceholder)
                          Positioned(
                            top: AppSpacing.xs,
                            left: AppSpacing.xs,
                            child: ProductFavoriteButton(
                              product: product,
                              size: AppDimensions.addToCartButtonCard,
                              placeholder: isPlaceholder,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? AppSpacing.sm : AppSpacing.md,
                      vertical: AppSizes.px2,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ارتفاع محجوز لسطري الاسم في المتغير التحريري:
                        // اسم من سطر واحد لا يسرق من ارتفاع الصورة،
                        // فتبقى كل الصور في الصف الواحد متساوية.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: editorial
                                ? AppSizes.px48
                                : AppSpacing.none,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.topStart,
                            child: Text(
                              product.name,
                              maxLines: editorial ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.semiBold16(context),
                            ),
                          ),
                        ),
                        SizedBox(height: AppSizes.px2),
                        // ارتفاع محجوز لسطر الوصف والتقييم معًا: ظهور
                        // شريحة التقييم لبعض المنتجات لا يطوّل هذا السطر
                        // فيسرق من ارتفاع صورته دون غيره.
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: AppSizes.px22,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  product.category.trim().isEmpty
                                      ? product.description
                                      : product.category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppFonts.regular12(context)
                                      .copyWith(color: AppColor.textSecondary),
                                ),
                              ),
                              if (product.reviewCount > 0) ...[
                                SizedBox(width: AppSpacing.xs),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (DesignScreenTheme.primaryOf(context) ??
                                                AppColor.primaryColor)
                                            .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.r8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        AppIcons.star,
                                        size: AppSizes.px12,
                                        color:
                                            (DesignScreenTheme.primaryOf(
                                              context,
                                            ) ??
                                            AppColor.primaryColor),
                                      ),
                                      SizedBox(width: AppSizes.px2),
                                      Text(
                                        product.averageRating.toStringAsFixed(
                                          1,
                                        ),
                                        style: AppFonts.medium12(context)
                                            .copyWith(
                                              color:
                                                  (DesignScreenTheme.textOf(
                                                    context,
                                                  ) ??
                                                  AppColor.textPrimary),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        // السعر القديم داخل صف السعر نفسه (لا سطر
                        // مستقل): ارتفاع الصورة يكبر بما كان يشغله
                        // السطر الفارغ، ويبقى موحّدًا بين المخفّض
                        // وغير المخفّض لأن ارتفاع الصف يحدده الزر.
                        SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            if (showPrice && _priceUnverified)
                              Expanded(
                                child: Text(
                                  S.pricePending,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppFonts.regular12(context)
                                      .copyWith(color: AppColor.textSecondary),
                                ),
                              )
                            else if (showPrice)
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: ProductPrice(product: product),
                                ),
                              )
                            else
                              const SizedBox.shrink(),
                            SizedBox(width: AppSpacing.xs),
                            if (isPlaceholder || _priceUnverified)
                              // Same footprint as the real button, but no
                              // GlobalKey, no cart read and no fly-to-cart
                              // animation can be started from a skeleton.
                              SizedBox.square(
                                dimension: AppDimensions.addToCartButtonCard,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: AppColor.lightGreyColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                            else
                              AnimatedAddToCartIconButton(
                                size: AppDimensions.addToCartButtonCard,
                                tapTargetSize: AppDimensions.tapTargetPreferred,
                                animationAnchor: animationAnchor,
                                additionSpec: CartAdditionSpec.product(
                                  getCart: () => context.read<CartCubit>(),
                                  product: product,
                                ),
                                onAdd: () async =>
                                    context.read<CartCubit>().add(product),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openDetails(BuildContext context, {Object? heroTag}) {
    final handler = onTap;
    if (handler != null) {
      handler();
      return;
    }
    Navigator.of(context).pushNamed(
      ProductDetailsPage.routeName,
      arguments: heroTag == null
          ? product
          : ProductDetailsArgs(product: product, heroTag: heroTag),
    );
  }

  Widget _buildProductImage(
    BuildContext context,
    Object heroTag,
    CartAnimationAnchor animationAnchor, {
    required bool editorial,
    Object? slotTag,
    bool suppressGlobalKeys = false,
  }) {
    if (isPlaceholder || _priceUnverified) {
      // No Hero, no shared-element slot and no fly-to-cart GlobalKey may be
      // registered for a placeholder. The real image container still lays
      // out at its production size so Skeletonizer can shape it.
      return ProductImageView(product: product, fit: BoxFit.fill);
    }
    if (slotTag != null) {
      // Expandable path: the image flies as a shared-element slot instead
      // of a Hero, so the container morph and the image flight are one
      // motion. The fly-to-cart anchor stays outside the slot (its
      // GlobalKey would be duplicated by the slot's flying copy), and is
      // dropped entirely while the transition runs (see
      // [ExpandableChildBuilder]): the package mounts a copy of this card
      // while the card stays mounted, so a GlobalKey here would exist
      // twice. The card's Add button is covered while expanded; the anchor
      // returns on collapse.
      final slot = AppExpandableSlot(
        tag: slotTag,
        child: ProductImageView(product: product, fit: BoxFit.fill),
      );
      final anchored = suppressGlobalKeys ? slot : animationAnchor.wrap(slot);
      // The editorial Hero stays in the resting tree (hosts that read it and
      // the fallback route expect it), but is disabled while the morph runs:
      // the expanded page has no matching Hero, so an enabled one would only
      // add inert overlay bookkeeping to every frame of the flight.
      if (!editorial || DesignMotionScope.isReduced(context)) return anchored;
      return HeroMode(
        enabled: !suppressGlobalKeys,
        child: Hero(tag: heroTag, child: anchored),
      );
    }
    final image = animationAnchor.wrap(
      ProductImageView(product: product, fit: BoxFit.fill),
    );
    if (!editorial || DesignMotionScope.isReduced(context)) return image;
    return HeroMode(
      enabled: true,
      child: Hero(tag: heroTag, child: image),
    );
  }

  Widget _buildCartCard(
    BuildContext context, {
    VoidCallback? onOpenDetails,
    Object? slotTag,
  }) {
    // Cart rows are custom containers rather than Material Cards, so they
    // must read the same published radius and density scales themselves.
    // Classic's defaults remain exactly 1x and preserve its existing shape.
    final theme = context.maybeRead<DesignCubit>()?.state.theme;
    final radiusFactor = theme?.radiusScale.factor ?? 1;
    final spacingFactor = theme?.spacingScale.factor ?? 1;
    final cardRadius = AppDimensions.cardRadius * radiusFactor;
    return GestureDetector(
      onTap: onOpenDetails ?? () => _openDetails(context),
      child: Container(
        margin: EdgeInsets.only(bottom: AppSpacing.md * spacingFactor),
        padding: EdgeInsets.all(AppSpacing.md * spacingFactor),
        decoration: BoxDecoration(
          color: (DesignScreenTheme.surfaceOf(context) ?? AppColor.cardSurface),
          borderRadius: BorderRadius.circular(cardRadius),
          border: Border.all(color: AppColor.borderColor),
        ),
        child: Row(
          children: [
            SizedBox(
              width: AppSizes.px76,
              height: AppSizes.px76,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(cardRadius),
                child: slotTag == null
                    ? ProductImageView(product: product, fit: BoxFit.fill)
                    : AppExpandableSlot(
                        tag: slotTag,
                        child: ProductImageView(
                          product: product,
                          fit: BoxFit.fill,
                        ),
                      ),
              ),
            ),
            SizedBox(width: AppSpacing.md * spacingFactor),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.semiBold16(context),
                  ),
                  if (note.isNotEmpty) ...[
                    SizedBox(height: AppSpacing.xxs * spacingFactor),
                    Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.regular12(context)
                          .copyWith(color: AppColor.textSecondary),
                    ),
                  ],
                  SizedBox(height: AppSpacing.xs * spacingFactor),
                  Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: PriceLabel(
                            amount: (unitPrice ?? product.price) * quantity!,
                            style: AppFonts.semiBold14(context).copyWith(
                              color:
                                  (DesignScreenTheme.primaryOf(context) ??
                                  AppColor.primaryColor),
                            ),
                            iconColor:
                                (DesignScreenTheme.primaryOf(context) ??
                                AppColor.primaryColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: AppSpacing.sm * spacingFactor),
            // The price of one piece sits right above the add button, so the
            // customer can see what a single piece costs while they raise the
            // quantity. The line total stays where it is, under the name.
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PriceLabel(
                      amount: unitPrice ?? product.price,
                      style: AppFonts.regular12(context)
                          .copyWith(color: AppColor.textSecondary),
                      iconColor: AppColor.greyColor,
                    ),
                    // The price before the discount, so the line explains
                    // itself.
                    if (_oldUnitPrice != null) ...[
                      SizedBox(width: AppSpacing.xs),
                      Text(
                        Formatters.amount(_oldUnitPrice!),
                        style: AppFonts.regular12(context).copyWith(
                          color: AppColor.greyColor,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: AppSizes.px6),
                _QuantityStepper(
                  quantity: quantity!,
                  onIncrement: onIncrement,
                  onDecrement: onDecrement,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.quantity,
    this.onIncrement,
    this.onDecrement,
  });

  final int quantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          icon: AppIcons.remove,
          tooltip: S.quantityDecrease,
          onTap: onDecrement,
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Semantics(
            label: S.quantity,
            value: '$quantity',
            liveRegion: true,
            child: ExcludeSemantics(
              child: AnimatedSwitcher(
                duration: DesignMotionScope.isReduced(context)
                    ? Duration.zero
                    : MotionTokens.forPreset(
                        MotionTokens.stateChange,
                        DesignMotionScope.presetOf(context),
                      ),
                switchInCurve: MotionTokens.easeOutCurve,
                switchOutCurve: MotionTokens.easeInCurve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.92,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Text(
                  '$quantity',
                  key: ValueKey<int>(quantity),
                  style: AppFonts.semiBold16(context),
                ),
              ),
            ),
          ),
        ),
        _StepButton(
          icon: AppIcons.add,
          tooltip: S.quantityIncrease,
          onTap: onIncrement,
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = DesignMotionScope.isReduced(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSizes.px24),
        splashFactory: reducedMotion ? NoSplash.splashFactory : null,
        child: SizedBox(
          width: AppSizes.px48,
          height: AppSizes.px48,
          child: Center(
            child: Container(
              height: AppSizes.px30,
              width: AppSizes.px30,
              decoration: BoxDecoration(
                color: AppColor.lightGreyColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: AppSpacing.lg,
                color:
                    (DesignScreenTheme.primaryOf(context) ??
                    AppColor.primaryColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
