import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/category_circle_item.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_image.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';
import 'package:new_coffee/shared/widgets/shimmer/catalog_skeletons.dart';
import 'package:new_coffee/shared/widgets/shimmer/page_skeletons.dart';
import 'package:new_coffee/shared/widgets/shimmer/shimmer.dart';

import 'support/pump_harness.dart';

/// Pumps [child] inside a 375x812 ScreenUtil context, matching the app's
/// responsive setup, so `.w` / `.h` / `.r` extensions resolve 1:1.
Future<void> pumpSkeleton(
  WidgetTester tester,
  Widget child, {
  Size surface = const Size(375, 812),
}) async {
  tester.view.physicalSize = Size(surface.width * 3, surface.height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

void main() {
  group('Shimmer primitives', () {
    testWidgets('render child statically when animations are disabled', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Shimmer(child: ShimmerLine(width: 100, height: 12)),
          ),
        ),
      );
      expect(find.byType(ShimmerLine), findsOneWidget);
      // No ticker means no endless animation to settle.
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(ShimmerLine), findsOneWidget);
    });

    testWidgets('ShimmerBox paints the centralized base color', (tester) async {
      await pumpSkeleton(
        tester,
        const Shimmer(child: ShimmerBox(width: 64, height: 64)),
      );
      final container = tester.widget<Container>(find.byType(Container).first);
      final decoration = container.decoration! as BoxDecoration;
      expect(
        decoration.color,
        ShimmerColors.baseOf(tester.element(find.byType(ShimmerBox))),
      );
    });
  });

  group('Catalog skeletons match real layouts', () {
    testWidgets('ProductCardSkeleton uses the real card height', (
      tester,
    ) async {
      await pumpSkeleton(tester, const ProductCardSkeleton(width: 168));
      final skeletonSize = tester.getSize(find.byType(ProductCardSkeleton));
      expect(skeletonSize.width, 168);
      expect(skeletonSize.height, ProductCard.cardHeight);
      // The presenter must use the production card inside the centralized
      // Skeletonizer wrapper; tests no longer depend on legacy ShimmerBoxes.
      expect(find.byType(ProductCard), findsOneWidget);
      expect(find.byType(AppSkeletonizer), findsOneWidget);
    });

    testWidgets('ProductsGridSkeleton shows six cards in a phone row', (
      tester,
    ) async {
      await pumpSkeleton(
        tester,
        const SizedBox(width: 375, height: 1200, child: ProductsGridSkeleton()),
      );
      expect(find.byType(ProductCardSkeleton), findsNWidgets(6));
      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithMaxCrossAxisExtent;
      expect(delegate.maxCrossAxisExtent, AppBreakpoints.productCardMaxWidth);
      expect(delegate.mainAxisExtent, ProductCard.cardHeight);
      // The same self-counting row the real grid uses: two cards at this width.
      expect(columnCount(find.byType(ProductCardSkeleton)), 2);
    });

    testWidgets('ProductsCarouselSkeleton keeps the derived list height', (
      tester,
    ) async {
      await pumpSkeleton(
        tester,
        const SizedBox(
          width: 375,
          height: 400,
          child: ProductsCarouselSkeleton(),
        ),
      );
      // The derived-height strip is laid out; only viewport-visible cards are built,
      // exactly like the real horizontal carousel.
      final strip = tester.getSize(find.byType(ListView));
      expect(strip.height, closeTo(ProductCard.stripHeight, 1));
      expect(find.byType(ProductCard), findsWidgets);
      // Placeholder content is deliberately non-interactive; verify the
      // visible production cards keep their normal fixed height.
      expect(
        tester.getSize(find.byType(ProductCard).first).height,
        ProductCard.cardHeight,
      );
    });

    testWidgets('CategoryTabsSkeleton keeps the AppSizes.px50 bar height', (
      tester,
    ) async {
      await pumpSkeleton(tester, const CategoryTabsSkeleton());
      final box = tester.getSize(find.byType(CategoryTabsSkeleton));
      expect(box.height, 50);
    });

    testWidgets(
      'HomeCategoriesSkeleton mirrors the single walking category row',
      (tester) async {
        await pumpSkeleton(
          tester,
          const SizedBox(
            width: 375,
            height: 400,
            child: HomeCategoriesSkeleton(),
          ),
        );
        // The horizontal ListView builds only chips in its viewport.
        expect(
          find.byType(CategoryCircleItemSkeleton),
          findsAtLeastNWidgets(5),
        );
        expect(
          tester
              .widget<ListView>(find.byType(ListView))
              .childrenDelegate
              .estimatedChildCount,
          HomeCategoriesSkeleton.chipCount,
        );
        // One row of chips, and as tall as the row it stands in for: the page
        // must not jump when the real categories land.
        final strip = find.byType(ListView);
        expect(
          tester.getSize(strip).height,
          CategoryCircleItem.height(tester.element(strip)),
        );
      },
    );

    testWidgets('BannerSkeleton defaults to the full-bleed carousel size', (
      tester,
    ) async {
      await pumpSkeleton(
        tester,
        const SizedBox(width: 375, height: 260, child: BannerSkeleton()),
      );
      final box = tester.getSize(find.byType(BannerImage));
      // The skeleton mirrors the real slide, so it follows the token rather
      // than repeating its number.
      expect(box.height, AppDimensions.homeBannerHeight);
      expect(box.width, 375);
    });

    testWidgets('banner skeleton tracks production carousel dimensions', (
      tester,
    ) async {
      const configuredHeight = 173.0;
      const radius = 13.0;
      await pumpSkeleton(
        tester,
        const SizedBox(
          width: 375,
          child: BannerSkeleton(height: configuredHeight, borderRadius: radius),
        ),
      );
      final skeletonImage = find.byType(BannerImage);
      expect(tester.getSize(skeletonImage).height, configuredHeight);
      expect(tester.widget<BannerImage>(skeletonImage).borderRadius, radius);
    });

    testWidgets('BundleListSkeleton mirrors bundle rows', (tester) async {
      await pumpSkeleton(
        tester,
        const SizedBox(width: 375, height: 800, child: BundleListSkeleton()),
      );
      expect(find.byType(BundleListTileSkeleton), findsNWidgets(4));
    });
  });

  group('Page skeletons', () {
    testWidgets('ProductDetailsSkeleton shows hero, title and option groups', (
      tester,
    ) async {
      await pumpSkeleton(tester, const ProductDetailsSkeleton());
      expect(find.byType(ShimmerBox), findsWidgets);
      expect(find.byType(ShimmerLine), findsWidgets);
    });

    testWidgets('BundleDetailsSkeleton shows hero and inside rows', (
      tester,
    ) async {
      await pumpSkeleton(tester, const BundleDetailsSkeleton());
      // 1 hero + 3 thumbs + price value boxes.
      expect(find.byType(ShimmerBox), findsWidgets);
    });

    testWidgets('OrdersSkeleton renders order cards', (tester) async {
      await pumpSkeleton(tester, const OrdersSkeleton());
      expect(find.byType(OrderCardSkeleton), findsNWidgets(4));
    });

    testWidgets('NotificationsSkeleton renders notification tiles', (
      tester,
    ) async {
      await pumpSkeleton(tester, const NotificationsSkeleton());
      expect(find.byType(NotificationTileSkeleton), findsNWidgets(5));
    });

    testWidgets('CouponsLoadingView renders coupon cards', (tester) async {
      await pumpSkeleton(tester, const CouponsLoadingView());
      expect(find.byType(CouponCardSkeleton), findsNWidgets(3));
    });

    testWidgets('LoyaltyLoadingView renders balance card and rewards', (
      tester,
    ) async {
      await pumpSkeleton(tester, const LoyaltyLoadingView());
      expect(find.byType(RewardCardSkeleton), findsNWidgets(3));
    });

    testWidgets('TrackTimelineSkeleton renders timeline rows', (tester) async {
      await pumpSkeleton(tester, const TrackTimelineSkeleton());
      expect(find.byType(ShimmerCircle), findsNWidgets(3));
    });

    testWidgets('FaqLoadingView renders FAQ tiles', (tester) async {
      await pumpSkeleton(tester, const FaqLoadingView());
      expect(find.byType(ShimmerLine), findsWidgets);
    });

    testWidgets('PolicyLoadingView renders paragraph lines', (tester) async {
      await pumpSkeleton(tester, const PolicyLoadingView());
      expect(find.byType(ShimmerLine), findsNWidgets(9));
    });

    testWidgets('CategoriesLoadingView renders the product grid', (
      tester,
    ) async {
      await pumpSkeleton(
        tester,
        const SizedBox(
          width: 375,
          height: 1200,
          child: CategoriesLoadingView(),
        ),
      );
      expect(find.byType(ProductCardSkeleton), findsNWidgets(6));
    });
  });

  group('DbImage behavior is preserved', () {
    testWidgets('null image stays a neutral static placeholder', (
      tester,
    ) async {
      await pumpSkeleton(tester, const DbImage(image: null));
      expect(find.byIcon(AppIcons.imageMissing), findsOneWidget);
      expect(find.byType(Shimmer), findsNothing);
    });

    testWidgets('empty image stays a neutral static placeholder', (
      tester,
    ) async {
      await pumpSkeleton(tester, const DbImage(image: '  '));
      expect(find.byIcon(AppIcons.imageMissing), findsOneWidget);
      expect(find.byType(Shimmer), findsNothing);
    });
  });
}
