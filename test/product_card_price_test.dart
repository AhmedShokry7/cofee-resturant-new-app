import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/favorites/data/repositories/favorite_repository.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/data/repositories/design_repository.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';

import 'support/mock_product_repository.dart';

import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/shared/utils/formatters.dart';

/// The card must show the whole price. When a product is discounted the row
/// holds the live price, the currency symbol and the struck-through old price;
/// the live price used to be squeezed to zero width and disappear.
Future<void> _pumpCard(WidgetTester tester, ProductCard card) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(360, 800) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final favorites = FavoritesCubit(
    repository: MockProductRepository(),
    favorites: FavoritesRepositoryImpl(),
  );
  addTearDown(favorites.close);

  await tester.pumpWidget(
    MaterialApp(
      home: MultiBlocProvider(
        providers: [
          BlocProvider.value(
            value: CartCubit(
              cartRepository: LocalCartRepository(),
              catalogRepository: MockProductRepository(),
            ),
          ),
          BlocProvider.value(value: favorites),
        ],
        child: Scaffold(
          body: SizedBox(width: ProductCard.stripWidth, child: card),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// True when the text had to be shortened to fit its box.
bool _isTruncated(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  return paragraph.didExceedMaxLines;
}

void main() {
  testWidgets(
    'cached card opens details and offers favorites without exposing a price',
    (tester) async {
      final live = (await MockProductRepository().getProducts()).first;
      final cached = live.copyWith(price: double.nan, presentationOnly: true);
      var opens = 0;
      await _pumpCard(
        tester,
        ProductCard(product: cached, pricePending: true, onTap: () => opens++),
      );

      expect(find.text(S.pricePending), findsOneWidget);
      expect(find.byTooltip(S.addToFavorites), findsOneWidget);
      expect(find.text(Formatters.amount(live.price)), findsNothing);
      await tester.tap(find.text(cached.name));
      expect(opens, 1);
    },
  );

  testWidgets('a discounted card shows the live price in full', (tester) async {
    final products = await MockProductRepository().getProducts();
    final discounted = products.firstWhere((p) => p.hasDiscount);

    await _pumpCard(tester, ProductCard(product: discounted));

    // The live price and the old price are both on screen...
    expect(find.text(Formatters.amount(discounted.price)), findsOneWidget);
    expect(find.text(Formatters.amount(discounted.oldPrice!)), findsOneWidget);
    // ...and the live price is not cut short.
    expect(_isTruncated(tester, Formatters.amount(discounted.price)), isFalse);
  });

  testWidgets('a discounted card shows two prices and no percentage', (
    tester,
  ) async {
    // The corner badge used to repeat this pair as a percentage. The card
    // keeps the money: what the customer pays and, struck through, what the
    // product cost before the discount.
    final products = await MockProductRepository().getProducts();
    final discounted = products.firstWhere((p) => p.hasDiscount);

    await _pumpCard(tester, ProductCard(product: discounted));

    expect(find.text(Formatters.amount(discounted.price)), findsOneWidget);
    expect(find.text(Formatters.amount(discounted.oldPrice!)), findsOneWidget);
    expect(
      find.textContaining('%'),
      findsNothing,
      reason: 'no percentage mark is left on a card',
    );
  });

  testWidgets('a plain card shows the price in full', (tester) async {
    final products = await MockProductRepository().getProducts();
    final plain = products.firstWhere((p) => !p.hasDiscount);

    await _pumpCard(tester, ProductCard(product: plain));

    expect(find.text(Formatters.amount(plain.price)), findsOneWidget);
    expect(_isTruncated(tester, Formatters.amount(plain.price)), isFalse);
  });

  testWidgets('a cart card shows the piece price beside the add button', (
    tester,
  ) async {
    final products = await MockProductRepository().getProducts();
    final product = products.firstWhere((p) => !p.hasDiscount);
    const quantity = 3;

    await _pumpCartCard(
      tester,
      ProductCard(product: product, quantity: quantity),
    );

    // The price of one piece sits next to the add button...
    expect(find.text(Formatters.amount(product.price)), findsOneWidget);
    // ...and the line total stays where it was.
    expect(
      find.text(Formatters.amount(product.price * quantity)),
      findsOneWidget,
    );
    // The add button is still there.
    expect(find.byIcon(AppIcons.add), findsOneWidget);
  });

  testWidgets('cart quantity actions are localized 48dp targets', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    final products = await MockProductRepository().getProducts();
    final product = products.first;
    await _pumpCartCard(tester, ProductCard(product: product, quantity: 3));

    for (final label in [S.quantityDecrease, S.quantityIncrease]) {
      final target = find.byTooltip(label);
      expect(target, findsOneWidget);
      final size = tester.getSize(target);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }

    final count = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == S.quantity &&
            widget.properties.value == '3',
      ),
    );
    expect(count.properties.liveRegion, isTrue);
  });

  testWidgets('cart row follows the published radius and density scales', (
    tester,
  ) async {
    final products = await MockProductRepository().getProducts();
    final theme = PublishedTheme(
      radiusScale: DesignRadiusScale.soft,
      spacingScale: DesignSpacingScale.spacious,
    );
    await _pumpCartCard(
      tester,
      ProductCard(product: products.first, quantity: 2),
      theme: theme,
    );

    final row = tester.widget<Container>(
      find
          .ancestor(
            of: find.text(products.first.name),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container &&
                  widget.decoration is BoxDecoration &&
                  ((widget.decoration! as BoxDecoration).borderRadius ==
                      BorderRadius.circular(AppDimensions.cardRadius * 1.25)),
            ),
          )
          .first,
    );
    expect(row.padding, EdgeInsets.all(AppSpacing.md * 1.12));
  });

  testWidgets('cart quantity changes settle on the latest count', (
    tester,
  ) async {
    final products = await MockProductRepository().getProducts();
    await _pumpCartCard(tester, _QuantityCartCard(product: products.first));

    await tester.tap(find.byTooltip(S.quantityIncrease));
    await tester.pump();

    expect(find.text('3'), findsOneWidget, reason: 'the old count exits');
    expect(find.text('4'), findsOneWidget, reason: 'the new count enters');

    await tester.pumpAndSettle();
    expect(find.text('3'), findsNothing);
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('reduced motion updates cart quantity immediately', (
    tester,
  ) async {
    final products = await MockProductRepository().getProducts();
    await _pumpCartCard(
      tester,
      _QuantityCartCard(product: products.first),
      reducedMotion: true,
    );

    await tester.tap(find.byTooltip(S.quantityIncrease));
    await tester.pump();

    expect(find.text('3'), findsNothing);
    expect(find.text('4'), findsOneWidget);
  });
}

/// Pumps a cart card the way the cart page does: full width, inside a list.
Future<void> _pumpCartCard(
  WidgetTester tester,
  Widget child, {
  bool reducedMotion = false,
  PublishedTheme? theme,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(360, 800) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final favorites = FavoritesCubit(
    repository: MockProductRepository(),
    favorites: FavoritesRepositoryImpl(),
  );
  addTearDown(favorites.close);
  final design = theme == null
      ? null
      : DesignCubit(
          repository: _FixedDesignRepository(PublishedDesign(theme: theme)),
        );
  if (design != null) {
    await design.initialLoad;
    addTearDown(design.close);
  }

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reducedMotion),
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(
                value: CartCubit(
                  cartRepository: LocalCartRepository(),
                  catalogRepository: MockProductRepository(),
                ),
              ),
              BlocProvider.value(value: favorites),
              if (design != null) BlocProvider.value(value: design),
            ],
            child: Scaffold(body: ListView(children: [child])),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

class _FixedDesignRepository implements DesignRepository {
  const _FixedDesignRepository(this.design);

  final PublishedDesign design;

  @override
  Future<PublishedDesign?> published({bool forceRefresh = false}) async =>
      design;

  @override
  Future<PublishedDesign?> lastKnown() async => design;
}

class _QuantityCartCard extends StatefulWidget {
  const _QuantityCartCard({required this.product});

  final ProductModel product;

  @override
  State<_QuantityCartCard> createState() => _QuantityCartCardState();
}

class _QuantityCartCardState extends State<_QuantityCartCard> {
  int quantity = 3;

  @override
  Widget build(BuildContext context) => ProductCard(
    product: widget.product,
    quantity: quantity,
    onIncrement: () => setState(() => quantity++),
    onDecrement: () => setState(() => quantity--),
  );
}
