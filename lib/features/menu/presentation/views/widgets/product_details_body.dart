import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/product_options.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/presentation/manager/product_details/product_details_cubit.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/cup_icon.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_description.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_reviews_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_products_carousel.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/quantity_stepper.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';
import 'package:new_coffee/shared/widgets/shimmer/page_skeletons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/expandable_transition.dart';
import 'package:new_coffee/shared/widgets/design_page_sections.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';

/// Premium collapsing product page.
///
/// The hero picture is pinned behind the content; the details sheet is a
/// rounded card that scrolls up and progressively covers the picture. The
/// header controls live in the transparent [AppBar] that overlays the hero.
class ProductDetailsBody extends StatelessWidget {
  const ProductDetailsBody({
    super.key,
    required this.controller,
    required this.animationAnchor,
    this.heroTag,
    this.expandableSlotTag,
  });

  /// Owned by the page so the app bar can react to the same scroll position
  /// (it fades the product name in as the hero is covered).
  final ScrollController controller;
  final Object? heroTag;

  /// See [ProductDetailsPage.expandableSlotTag].
  final Object? expandableSlotTag;
  final CartAnimationAnchor animationAnchor;

  /// How far the details sheet climbs over the hero when the page is at rest.
  static const double _overlap = 28.0;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductDetailsCubit, ProductDetailsState>(
      builder: (context, state) {
        // One screen, one render. The cubit holds the page in the loading state
        // until the product, its options, the server's price and the companion
        // products are all in hand, so nothing pops in and shifts what the
        // customer is already reading.
        if (state.isLoading) {
          final initial = state.product;
          // The card handed us the image already. Keep it visible while the
          // details and current price load; figures and options stay skeleton
          // until their authoritative read completes.
          if (initial != null) {
            final heroHeight = AppDimensions.productHeroHeight;
            return Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _CollapsingHero(
                    product: initial,
                    height: heroHeight,
                    controller: controller,
                    heroTag: heroTag,
                    expandableSlotTag: expandableSlotTag,
                    animationAnchor: animationAnchor,
                  ),
                ),
                const Positioned.fill(
                  child: ProductDetailsSkeleton(
                    includeHero: false,
                    quietWhileExpanding: true,
                  ),
                ),
              ],
            );
          }
          return const ProductDetailsSkeleton();
        }
        final product = state.product;
        if (product == null) {
          return Center(
            child: Text(
              state.errorCopy ?? S.productUnavailable,
              style: AppFonts.regular14(context),
            ),
          );
        }

        final surface = Theme.of(context).brightness == Brightness.dark
            ? AppColor.darkSurface
            : AppColor.cardSurface;
        final heroHeight = AppDimensions.productHeroHeight;

        return Stack(
          children: [
            // The picture stays put behind the sheet; only the sheet moves, so
            // the hero is covered from the bottom up instead of scrolling away.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _CollapsingHero(
                product: product,
                height: heroHeight,
                controller: controller,
                heroTag: heroTag,
                expandableSlotTag: expandableSlotTag,
                animationAnchor: animationAnchor,
              ),
            ),
            Positioned.fill(
              child: CustomScrollView(
                controller: controller,
                physics: const BouncingScrollPhysics(),
                slivers: [
                  // Transparent strip the height of the visible hero, so the
                  // sheet starts life overlapping the picture by [_overlap].
                  SliverToBoxAdapter(
                    child: SizedBox(height: heroHeight - _overlap),
                  ),
                  SliverToBoxAdapter(
                    child: DesignPageSectionsInline(
                      pageId: 'product_details',
                      child: ProductDetailsSheet(
                        product: product,
                        state: state,
                        groups: state.groups,
                        surface: surface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Full-bleed hero that drifts up slightly as the sheet scrolls over it, so
/// the picture feels like a backdrop rather than a static block.
class _CollapsingHero extends StatelessWidget {
  const _CollapsingHero({
    required this.product,
    required this.height,
    required this.controller,
    required this.animationAnchor,
    this.heroTag,
    this.expandableSlotTag,
  });

  final ProductModel product;
  final double height;
  final ScrollController controller;
  final Object? heroTag;
  final Object? expandableSlotTag;
  final CartAnimationAnchor animationAnchor;

  /// Fraction of the scroll distance the picture drifts by. Kept low so the
  /// movement reads as subtle depth, not a sliding panel.
  static const double _parallaxFactor = 0.35;

  /// Upper bound on the drift so the picture can never expose a gap below it.
  static const double _maxParallaxRatio = 0.2;

  @override
  Widget build(BuildContext context) {
    final maxParallax = height * _maxParallaxRatio;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            final offset = controller.hasClients ? controller.offset : 0.0;
            final shift = (offset * _parallaxFactor).clamp(0.0, maxParallax);
            return Transform.translate(offset: Offset(0, -shift), child: child);
          },
          // Taller than the box so the drift never reveals empty space.
          // Keep the large hero image in its own layer so parallax scrolling
          // composites it instead of repainting the full bitmap each frame.
          child: RepaintBoundary(
            child: SizedBox(
              width: double.infinity,
              height: height + maxParallax,
              child: _image(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _image(BuildContext context) {
    final slotTag = expandableSlotTag;
    if (slotTag != null) {
      // The fly-to-cart anchor stays outside the slot: the package draws a
      // flying copy of the slot child, and the anchor's GlobalKey must not
      // be duplicated by that copy. After the flight the slot is visible
      // again inside the anchor, so capture keeps working.
      return animationAnchor.wrap(
        AppExpandableSlot(
          tag: slotTag,
          child: ProductImageView(product: product, fit: BoxFit.fill),
        ),
      );
    }
    final child = animationAnchor.wrap(
      ProductImageView(product: product, fit: BoxFit.fill),
    );
    final modern =
        context.maybeRead<DesignCubit>()?.state.theme.presetForScreen(
          'product_details',
        ) ==
        DesignPreset.modern;
    if (!modern || heroTag == null) return child;
    return HeroMode(
      enabled: !DesignMotionScope.isReduced(context),
      child: Hero(tag: heroTag!, child: child),
    );
  }
}

/// The rounded info card that overlaps the hero and holds everything the user
/// configures: category, title, price, quantity, description, options and the
/// companion products carousel.
/// The real details sheet, usable both for loaded content and (with
/// [placeholder] set) as the single source of truth for its loading skeleton.
class ProductDetailsSheet extends StatelessWidget {
  const ProductDetailsSheet({
    super.key,
    required this.product,
    required this.state,
    required this.groups,
    required this.surface,
    this.placeholder = false,
  });

  final ProductModel product;
  final ProductDetailsState state;
  final List<OptionGroup> groups;
  final Color surface;

  /// Presentation-only loading mode: no cubit is read, no reviews or companion
  /// products are requested, and every control is inert.
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    // A placeholder never reads live state: the cubit may not even exist in an
    // isolated preview, and a fake price must never be derived from it.
    final cubit = placeholder ? null : context.read<ProductDetailsCubit>();
    final unitPrice = placeholder ? state.estimatedUnitPrice : cubit!.unitPrice;
    final hasDiscount = placeholder ? false : cubit!.hasDiscount;
    final regularPrice = placeholder ? null : cubit!.regularPrice;
    final modern =
        context.maybeRead<DesignCubit>()?.state.theme.presetForScreen(
          'product_details',
        ) ==
        DesignPreset.modern;

    return Container(
      key: const ValueKey('product-details-sheet'),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(modern ? AppRadius.r32 : AppRadius.r24),
        ),
        boxShadow: AppShadows.lifted,
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        modern ? AppSpacing.xl : AppSpacing.lg,
        modern ? AppSpacing.xl : AppSpacing.lg,
        modern ? AppSpacing.xl : AppSpacing.lg,
        AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (modern)
            _ModernProductHeading(
              category: product.category,
              name: product.name,
              price: unitPrice,
              regularPrice: hasDiscount ? regularPrice : null,
              averageRating: product.averageRating,
              reviewCount: product.reviewCount,
            )
          else ...[
            Row(
              children: [
                Flexible(
                  child: Text(
                    product.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.regular14(context)
                        .copyWith(color: AppColor.greyColor),
                  ),
                ),
                SizedBox(width: AppSizes.px12),
                ProductReviewRatingBadge(
                  averageRating: product.averageRating,
                  reviewCount: product.reviewCount,
                ),
              ],
            ),
            SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    product.name,
                    style: AppFonts.semiBold20(context),
                  ),
                ),
                SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PriceLabel(
                      amount: unitPrice,
                      style: AppFonts.semiBold18(context)
                          .copyWith(color: AppColor.primaryColor),
                      iconSize: AppSizes.px18,
                      iconColor: AppColor.primaryColor,
                    ),
                    if (hasDiscount) ...[
                      SizedBox(height: AppSpacing.xxs),
                      Text(
                        Formatters.amount(regularPrice!),
                        style: AppFonts.regular12(context).copyWith(
                          color: AppColor.greyColor,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
          if (!state.isAvailable) ...[
            SizedBox(height: AppSpacing.sm),
            _UnavailableBanner(reason: state.unavailableReason),
          ],
          SizedBox(height: AppSpacing.lg),
          if (modern)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColor.lightGreyColor,
                borderRadius: BorderRadius.circular(AppRadius.r18),
                border: Border.all(color: AppColor.borderColor),
              ),
              child: _quantityRow(context, state, placeholder),
            )
          else
            _quantityRow(context, state, placeholder),
          SizedBox(height: AppSpacing.lg),
          DesignText(
            S.productDetails,
            page: 'product_details',
            label: 'productDetails',
            style: AppFonts.semiBold16(context),
          ),
          SizedBox(height: AppSpacing.sm),
          if (modern)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColor.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.r16),
              ),
              child: ProductDescription(description: product.description),
            )
          else
            ProductDescription(description: product.description),

          SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      AppIcons.hot,
                      size: AppSizes.px18,
                      color: AppColor.greyColor,
                    ),
                    SizedBox(width: AppSpacing.xs),
                    // Arabic labels need room to wrap without overflowing
                    // the neighboring allergen information.
                    Expanded(
                      child: Text(
                        product.calories == null
                            ? S.caloriesUnavailable
                            : S.caloriesValue(product.calories!),
                        style: AppFonts.regular14(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ),
                  ],
                ),
              ),
              if (product.allergens.isNotEmpty) ...[
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.productAllergens,
                        style: AppFonts.semiBold12(context)
                            .copyWith(color: AppColor.textSecondary),
                      ),
                      Text(
                        product.allergens.join(
                          AppLocale.instance.isArabic ? '، ' : ', ',
                        ),
                        style: AppFonts.regular14(context),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),

          for (final group in groups) ...[
            SizedBox(height: AppSpacing.lg),
            if (modern)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColor.cardSurface,
                  borderRadius: BorderRadius.circular(AppRadius.r18),
                  border: Border.all(color: AppColor.borderColor),
                ),
                child: _OptionGroupSection(
                  group: group,
                  selection: state.selection,
                  showCupArt: group.code == 'size',
                  cupSize: cupSizeFor(groups, state.selection),
                ),
              )
            else
              _OptionGroupSection(
                group: group,
                selection: state.selection,
                showCupArt: group.code == 'size',
                cupSize: cupSizeFor(groups, state.selection),
              ),
          ],

          // Reviews and companion products are real network-backed sections.
          // They are omitted for a placeholder so no request is ever made with
          // presentation-only ids; their absence is also the real empty state.
          if (!placeholder) ...[
            SizedBox(height: AppSpacing.xl),
            ProductReviewsSection(productId: product.id),
          ],

          if (!placeholder && state.pairs.isNotEmpty) ...[
            SizedBox(height: AppSpacing.xl),
            HomeProductsCarousel(
              title: S.goesWellWith,
              products: state.pairs,
              maxItems: 5,
            ),
          ],
        ],
      ),
    );
  }

  Widget _quantityRow(
    BuildContext context,
    ProductDetailsState state,
    bool placeholder,
  ) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: DesignText(
          S.quantity,
          page: 'product_details',
          label: 'quantity',
          style: AppFonts.semiBold16(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      QuantityStepper(
        quantity: state.quantity,
        onIncrement: placeholder
            ? () {}
            : () => context.read<ProductDetailsCubit>().incrementQuantity(),
        onDecrement: placeholder
            ? () {}
            : () => context.read<ProductDetailsCubit>().decrementQuantity(),
      ),
    ],
  );
}

class _ModernProductHeading extends StatelessWidget {
  const _ModernProductHeading({
    required this.category,
    required this.name,
    required this.price,
    required this.regularPrice,
    required this.averageRating,
    required this.reviewCount,
  });

  final String category;
  final String name;
  final double price;
  final double? regularPrice;
  final double averageRating;
  final int reviewCount;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColor.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.semiBold12(context),
              ),
            ),
          ),
          SizedBox(width: AppSizes.px12),
          ProductReviewRatingBadge(
            averageRating: averageRating,
            reviewCount: reviewCount,
          ),
        ],
      ),
      SizedBox(height: AppSpacing.md),
      Text(name, style: AppFonts.semiBold24(context), semanticsLabel: name),
      SizedBox(height: AppSpacing.md),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColor.primaryColor,
          borderRadius: BorderRadius.circular(AppRadius.r18),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              S.priceLabel,
              style: AppFonts.medium14(context)
                  .copyWith(color: AppColor.whiteColor),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                PriceLabel(
                  amount: price,
                  style: AppFonts.semiBold20(context)
                      .copyWith(color: AppColor.whiteColor),
                  iconSize: AppSizes.px18,
                  iconColor: AppColor.whiteColor,
                ),
                if (regularPrice != null)
                  Text(
                    Formatters.amount(regularPrice!),
                    style: AppFonts.regular12(context).copyWith(
                      color: AppColor.whiteMuted,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class _UnavailableBanner extends StatelessWidget {
  const _UnavailableBanner({this.reason});

  final String? reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.errorColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.r10),
      ),
      child: Row(
        children: [
          Icon(
            AppIcons.information,
            size: AppSizes.px18,
            color: AppColor.errorColor,
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              reason ?? S.unavailableNow,
              style: AppFonts.medium14(context)
                  .copyWith(color: AppColor.errorColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionGroupSection extends StatelessWidget {
  const _OptionGroupSection({
    required this.group,
    required this.selection,
    required this.showCupArt,
    required this.cupSize,
  });

  final OptionGroup group;
  final OptionSelection selection;
  final bool showCupArt;
  final CupSize cupSize;

  @override
  Widget build(BuildContext context) {
    final name = group.name;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: AppFonts.semiBold16(context)),
        if (group.minSelect > 0)
          Padding(
            padding: EdgeInsets.only(
              top: AppSpacing.xxs,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              S.required,
              style: AppFonts.regular12(context)
                  .copyWith(color: AppColor.greyColor),
            ),
          )
        else
          SizedBox(height: AppSpacing.xs),
        if (group.isSingleSelect)
          LayoutBuilder(
            builder: (context, constraints) {
              // Keep choices readable for long names and larger option sets.
              // A fixed Row of Expanded chips squeezed every choice into one
              // line and overflowed on narrow phones or with many values.
              final columns = constraints.maxWidth >= 520
                  ? 4
                  : constraints.maxWidth >= 340
                  ? 3
                  : 2;
              final gap = AppSpacing.sm;
              final chipWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final value in group.values)
                    SizedBox(
                      width: chipWidth,
                      child: _ValueChip(
                        label: _label(value),
                        hint: _delta(value),
                        selected: selection
                            .inGroup(group.id)
                            .contains(value.id),
                        icon: showCupArt
                            ? CupIcon(
                                size: CupSize.fromCode(value.code),
                                selected: selection
                                    .inGroup(group.id)
                                    .contains(value.id),
                              )
                            : null,
                        onTap: () => context
                            .read<ProductDetailsCubit>()
                            .toggleValue(group.id, value.id),
                      ),
                    ),
                ],
              );
            },
          )
        else
          for (final value in group.values)
            _ValueTile(
              label: _label(value),
              hint: _delta(value),
              selected: selection.inGroup(group.id).contains(value.id),
              onTap: () => context.read<ProductDetailsCubit>().toggleValue(
                group.id,
                value.id,
              ),
            ),
      ],
    );
  }

  static String _label(OptionValue value) => value.name;

  static double? _delta(OptionValue value) =>
      value.priceDelta == 0 ? null : value.priceDelta;
}

class _ValueChip extends StatelessWidget {
  const _ValueChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.hint,
    this.icon,
  });

  final String label;
  final double? hint;
  final Widget? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hintAmount = hint;
    final surface = Theme.of(context).brightness == Brightness.dark
        ? AppColor.darkSurface
        : AppColor.cardSurface;
    return Material(
      color: AppColor.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColor.primaryColor.withValues(alpha: 0.1)
                : surface,
            borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
            border: Border.all(
              color: selected ? AppColor.primaryColor : AppColor.borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[icon!, SizedBox(height: AppSpacing.xs)],
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppFonts.medium14(context).copyWith(
                  color: selected
                      ? AppColor.primaryColor
                      : AppColor.textPrimary,
                ),
              ),
              if (hintAmount != null)
                PriceLabel(
                  amount: hintAmount,
                  prefix: '+',
                  style: AppFonts.regular12(context).copyWith(
                    color: selected
                        ? AppColor.primaryColor
                        : AppColor.greyColor,
                  ),
                  iconSize: 12,
                  iconColor: selected
                      ? AppColor.primaryColor
                      : AppColor.greyColor,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ValueTile extends StatelessWidget {
  const _ValueTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.hint,
  });

  final String label;
  final double? hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColor.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        child: Container(
          margin: EdgeInsets.only(bottom: AppSpacing.sm),
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColor.cardSurface,
            borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
            border: Border.all(
              color: selected ? AppColor.primaryColor : AppColor.borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                height: AppSizes.px22,
                width: AppSizes.px22,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColor.primaryColor
                      : AppColor.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.r6),
                  border: Border.all(
                    color: selected
                        ? AppColor.primaryColor
                        : AppColor.greyColor,
                  ),
                ),
                child: selected
                    ? Icon(
                        AppIcons.checkmark,
                        size: AppSpacing.lg,
                        color: AppColor.whiteColor,
                      )
                    : null,
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(label, style: AppFonts.medium14(context))),
              if (hint != null)
                PriceLabel(
                  amount: hint!,
                  prefix: '+',
                  style: AppFonts.semiBold14(context)
                      .copyWith(color: AppColor.primaryColor),
                  iconSize: 13,
                  iconColor: AppColor.primaryColor,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
