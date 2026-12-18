import 'package:expandable_animation/expandable_animation.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/navigation/app_route_generator.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/bundles/presentation/views/widgets/bundle_list_tile.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/favorites/data/repositories/favorite_repository.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/shared/widgets/animated_add_to_cart_button.dart';
import 'package:new_coffee/shared/widgets/expandable_transition.dart';

import 'support/mock_product_repository.dart';

class _FakeBranchRepository implements BranchRepository {
  @override
  Future<List<Branch>> activeBranches() async => const [];
}

void main() {
  setUpAll(() async {
    final font = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await font.load();
    final icons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await icons.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });

  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  Future<void> pumpExtraFrames(WidgetTester tester) async {
    // The details cubit loads asynchronously; a few frames at the expand
    // duration's scale let both the morph and the load settle without
    // pumpAndSettle chasing the page's shimmer.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<
    ({
      CartCubit cart,
      FavoritesCubit favorites,
      GlobalKey<NavigatorState> navigatorKey,
    })
  >
  pumpHost(
    WidgetTester tester, {
    required Widget child,
    bool disableAnimations = false,
    TextDirection textDirection = TextDirection.ltr,
    bool providersAboveApp = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final favorites = FavoritesCubit(
      repository: MockProductRepository(),
      favorites: FavoritesRepositoryImpl(),
    );
    addTearDown(favorites.close);
    await favorites.stream.firstWhere((state) => !state.isLoading);

    final cart = CartCubit(
      cartRepository: LocalCartRepository(),
      catalogRepository: MockProductRepository(),
    );
    addTearDown(cart.close);
    final branch = BranchCubit(repository: _FakeBranchRepository());
    addTearDown(branch.close);
    final navigatorKey = GlobalKey<NavigatorState>();

    Widget provided(Widget inner) => MultiBlocProvider(
      providers: [
        BlocProvider<BranchCubit>.value(value: branch),
        BlocProvider<FavoritesCubit>.value(value: favorites),
        BlocProvider<CartCubit>.value(value: cart),
      ],
      child: RepositoryProvider<CatalogRepository>.value(
        value: MockProductRepository(),
        child: inner,
      ),
    );
    final homeChild = Directionality(
      textDirection: textDirection,
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: Scaffold(body: child),
        ),
      ),
    );
    await tester.pumpWidget(
      // Providers deliberately sit *below* MaterialApp by default (the shape
      // previews and older tests use): the expanded route must still receive
      // the very same cubit instances. The named-route fallback cannot see
      // providers scoped to another route, so its test opts into the real
      // app's placement (providers above MaterialApp).
      provided(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeClass.light(),
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            fl.GlobalWidgetsLocalizations.delegate,
          ],
          navigatorKey: navigatorKey,
          onGenerateRoute: AppRouteGenerator.onGenerateRoute,
          home: providersAboveApp ? homeChild : provided(homeChild),
        ),
      ),
    );
    await tester.pump();
    return (cart: cart, favorites: favorites, navigatorKey: navigatorKey);
  }

  Future<ProductModel> firstProduct() async =>
      (await MockProductRepository().getProducts()).first;

  test('coordinator guards duplicate opens and zeroes reduced motion', () {
    expect(
      ProductTransitionCoordinator.canExpand(
        enabled: true,
        phase: ExpandableAnimationPhase.collapsed,
      ),
      isTrue,
    );
    expect(
      ProductTransitionCoordinator.canExpand(
        enabled: true,
        phase: ExpandableAnimationPhase.collapsing,
      ),
      isTrue,
    );
    for (final phase in [
      ExpandableAnimationPhase.expanding,
      ExpandableAnimationPhase.expanded,
    ]) {
      expect(
        ProductTransitionCoordinator.canExpand(enabled: true, phase: phase),
        isFalse,
        reason: phase.name,
      );
    }
    expect(
      ProductTransitionCoordinator.canExpand(
        enabled: false,
        phase: ExpandableAnimationPhase.collapsed,
      ),
      isFalse,
    );
    expect(
      ProductTransitionCoordinator.openDuration(
        true,
        DesignMotionPreset.standard,
      ),
      Duration.zero,
    );
    expect(
      ProductTransitionCoordinator.openDuration(
        false,
        DesignMotionPreset.standard,
      ),
      const Duration(milliseconds: 420),
    );
    expect(
      ProductTransitionCoordinator.closeDuration(
        false,
        DesignMotionPreset.expressive,
      ),
      greaterThan(const Duration(milliseconds: 340)),
    );
  });

  testWidgets('tapping a product card expands into the details page', (
    tester,
  ) async {
    final product = await firstProduct();
    await pumpHost(
      tester,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 320,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cart card overlay has a Material surface for both quantity InkWells',
    (tester) async {
      final product = await firstProduct();
      var increments = 0;
      var decrements = 0;
      await pumpHost(
        tester,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
              width: 288,
            child: ProductCard(
              product: product,
              quantity: 2,
              showFavorite: false,
              onIncrement: () => increments++,
              onDecrement: () => decrements++,
            ),
          ),
        ),
      );

      // Quantity controls must win over the cart card's expandable tap.
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pump();
      await tester.tap(find.byTooltip('Decrease quantity'));
      await tester.pump();
      expect(increments, 1);
      expect(decrements, 1);
      expect(find.byType(ProductDetailsPage), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text(product.name));
      await pumpExtraFrames(tester);

      expect(find.byType(ProductDetailsPage), findsOneWidget);
      expect(find.byTooltip('Increase quantity'), findsWidgets);
      expect(find.byTooltip('Decrease quantity'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Add to Cart on the card adds without opening the page', (
    tester,
  ) async {
    final product = await firstProduct();
    final host = await pumpHost(
      tester,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 320,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.byType(AnimatedAddToCartIconButton));
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsNothing);
    expect(find.byType(ProductCard), findsOneWidget);
    // The pending-hold animation delays the authoritative add; pump past
    // its hold and confirm the cart changed instead of a page opening.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 100));
    expect(host.cart.state.items, isNotEmpty);
    expect(find.byType(ProductDetailsPage), findsNothing);
  });

  testWidgets('rapid repeated taps open the details page only once', (
    tester,
  ) async {
    final product = await firstProduct();
    await pumpHost(
      tester,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 320,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await tester.tap(find.text(product.name), warnIfMissed: false);
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back collapses the expanded page into the card', (tester) async {
    final product = await firstProduct();
    final host = await pumpHost(
      tester,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 180,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await pumpExtraFrames(tester);
    expect(find.byType(ProductDetailsPage), findsOneWidget);

    host.navigatorKey.currentState!.pop();
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsNothing);
    expect(find.byType(ProductCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion opens the page without the morph', (
    tester,
  ) async {
    final product = await firstProduct();
    await pumpHost(
      tester,
      disableAnimations: true,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 180,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(ProductDetailsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled transition falls back to the named route', (
    tester,
  ) async {
    final product = await firstProduct();
    await pumpHost(
      tester,
      providersAboveApp: true,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 180,
          child: ProductCard(
            product: product,
            showFavorite: false,
            enableExpandableTransition: false,
          ),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing the source while expanded dismisses gracefully', (
    tester,
  ) async {
    final product = await firstProduct();
    final host = await pumpHost(
      tester,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 180,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await pumpExtraFrames(tester);
    expect(find.byType(ProductDetailsPage), findsOneWidget);

    // Rebuild the host route without the card (a list refresh replaced it)
    // while its page is still open, then dismiss.
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: host.navigatorKey,
        onGenerateRoute: AppRouteGenerator.onGenerateRoute,
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    );
    await tester.pump();
    host.navigatorKey.currentState!.pop();
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expansion works in RTL', (tester) async {
    final product = await firstProduct();
    await pumpHost(
      tester,
      textDirection: TextDirection.rtl,
      child: Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          width: 180,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging down from the top collapses the page', (tester) async {
    final product = await firstProduct();
    await pumpHost(
      tester,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 180,
          child: ProductCard(product: product, showFavorite: false),
        ),
      ),
    );

    await tester.tap(find.text(product.name));
    await pumpExtraFrames(tester);
    expect(find.byType(ProductDetailsPage), findsOneWidget);

    // The details scrollable is at its top, so a downward drag is the
    // package's dismiss gesture, not a scroll.
    await tester.drag(find.byType(ProductDetailsPage), const Offset(0, 500));
    await pumpExtraFrames(tester);

    expect(find.byType(ProductDetailsPage), findsNothing);
    expect(find.byType(ProductCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a bundle tile expands into bundle details', (
    tester,
  ) async {
    const bundle = BundleModel(
      id: 'bundle-1',
      title: 'Test bundle',
      subtitle: 'Two drinks',
      productIds: ['p1'],
      price: 30,
    );
    await pumpHost(tester, child: const BundleListTile(bundle: bundle));

    await tester.tap(find.text('Test bundle'));
    await pumpExtraFrames(tester);

    expect(find.byType(BundleDetailsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
