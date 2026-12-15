import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/bundles/presentation/views/widgets/bundle_list_tile.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_dots.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_image.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/category_circle_item.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_products_carousel.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';
import 'package:new_coffee/shared/widgets/loading/skeleton_placeholders.dart';

/// Loading skeletons in this file are deliberately thin presenters.
///
/// Each one renders the **actual production widget** with presentation-only
/// placeholder rows inside [AppSkeletonizer]. There is no second hand-drawn
/// layout to keep in sync: image aspect ratios, corner radii, paddings,
/// typography, variants, RTL/LTR and responsive columns come from the real
/// components. The class names are retained so existing call sites and tests
/// migrate without a flag day.

/// The real [ProductCard] in its grid/carousel variant, skeletonized.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key, this.width});

  /// Fixed width only for unbounded horizontal parents. Null lets a grid cell
  /// dictate the width, exactly like the real card.
  final double? width;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final resolved =
            width ??
            (constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : AppDimensions.productCardWidth);
        return SizedBox(
          width: resolved,
          child: AppSkeletonizer(
            child: ProductCard(
              product: SkeletonPlaceholders.product(),
              showFavorite: false,
              isPlaceholder: true,
              // Navigation, favorites, cart animation and expandable slots are
              // structurally disabled in placeholder mode.
              onTap: () {},
              enableExpandableTransition: false,
            ),
          ),
        );
      },
    );
  }
}

/// Grid of real product cards, using the same self-counting delegate tokens as
/// [ProductsGridView] so columns follow the responsive breakpoint.
class ProductsGridSkeleton extends StatelessWidget {
  const ProductsGridSkeleton({super.key, this.itemCount = 6, this.padding});

  final int itemCount;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: AppBreakpoints.productCardMaxWidth,
        crossAxisSpacing: AppSpacing.md,
        mainAxisSpacing: AppSpacing.md,
        mainAxisExtent: ProductCard.cardHeight,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) => const ProductCardSkeleton(),
    );
  }
}

/// Real home products section with placeholder rows. The title, subtitle and
/// card strip are the production ones, not a drawing of them.
class ProductsCarouselSkeleton extends StatelessWidget {
  const ProductsCarouselSkeleton({
    super.key,
    this.itemCount = 4,
    this.showSubtitle = false,
  });

  final int itemCount;
  final bool showSubtitle;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonizer(
      child: HomeProductsCarousel(
        title: SkeletonPlaceholders.words(2),
        subtitle: showSubtitle ? SkeletonPlaceholders.words(3) : null,
        products: SkeletonPlaceholders.products(itemCount),
        maxItems: itemCount,
        isPlaceholder: true,
      ),
    );
  }
}

/// Real bundle row in vertical lists, skeletonized.
class BundleCardSkeleton extends StatelessWidget {
  const BundleCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const BundleListTileSkeleton();
}

/// One real [BundleListTile], skeletonized with a placeholder bundle.
class BundleListTileSkeleton extends StatelessWidget {
  const BundleListTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonizer(
      child: BundleListTile(
        bundle: SkeletonPlaceholders.bundle(),
        productsById: const {},
      ),
    );
  }
}

/// Vertical list of real bundle rows.
class BundleListSkeleton extends StatelessWidget {
  const BundleListSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: AppLayout.pageBody,
      itemCount: itemCount,
      itemBuilder: (context, index) => const BundleListTileSkeleton(),
    );
  }
}

/// Placeholder pills for the cubit-bound category tab bar.
///
/// Justified exception: the real CategoryTabs reads CategoriesCubit in build
/// and scrolls a selected pill into view, so it cannot be rendered with fake
/// rows without injecting business state. The bar height comes from the same
/// token the real tabs use; the placeholder is skeletonized by the official
/// package rather than by the retired hand-rolled shimmer painter.
class CategoryTabsSkeleton extends StatelessWidget {
  const CategoryTabsSkeleton({super.key, this.tabCount = 4});

  final int tabCount;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppDimensions.tabBarHeight,
      child: AppSkeletonizer(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
          itemCount: tabCount,
          separatorBuilder: (context, index) => SizedBox(width: AppSpacing.md),
          itemBuilder: (context, index) => Center(
            child: Container(
              width: index == 0
                  ? AppDimensions.skeletonTabWidth
                  : AppDimensions.skeletonTabShortWidth,
              height: AppSpacing.lg,
              decoration: BoxDecoration(
                color: AppColor.skeletonBaseFor(Theme.of(context).brightness),
                borderRadius: BorderRadius.circular(AppRadius.r8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One real [CategoryCircleItem], skeletonized with a placeholder category.
class CategoryCircleItemSkeleton extends StatelessWidget {
  const CategoryCircleItemSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return AppSkeletonizer(
      child: CategoryCircleItem(
        category: SkeletonPlaceholders.category(),
        onTap: () {},
      ),
    );
  }
}

/// Real category chips laid out by their own [CategoryCircleItem.slot] and
/// [CategoryCircleItem.height] measurements.
class HomeCategoriesSkeleton extends StatelessWidget {
  const HomeCategoriesSkeleton({super.key});

  static const int chipCount = 6;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSkeletonizer(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                SkeletonPlaceholders.words(2),
                style: AppFonts.semiBold18(context),
              ),
              Text(
                SkeletonPlaceholders.words(1),
                style: AppFonts.regular12(context),
              ),
            ],
          ),
        ),
        SizedBox(height: AppSpacing.lg),
        SizedBox(
          height: CategoryCircleItem.height(context),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemExtent: CategoryCircleItem.slot,
            itemCount: chipCount,
            itemBuilder: (context, index) => const CategoryCircleItemSkeleton(),
          ),
        ),
      ],
    );
  }
}

/// Real banner image and dot indicator with a placeholder banner. No page
/// controller, timer or autoplay animation is created for a loading state.
class BannerSkeleton extends StatelessWidget {
  const BannerSkeleton({
    super.key,
    this.borderRadius = 0,
    this.height = AppDimensions.homeBannerHeight,
    this.showDots = true,
  });

  final double borderRadius;
  final double height;
  final bool showDots;

  @override
  Widget build(BuildContext context) {
    return AppSkeletonizer(
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: height,
            child: BannerImage(
              banner: SkeletonPlaceholders.banner(),
              borderRadius: borderRadius,
            ),
          ),
          if (showDots) ...[
            SizedBox(height: AppSpacing.md),
            const BannerDots(count: 3, current: 0),
          ],
        ],
      ),
    );
  }
}
