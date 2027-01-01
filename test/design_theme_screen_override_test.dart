import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';

import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/favorites/data/repositories/favorite_repository.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/products_grid_view.dart';

import 'support/fake_design_repository.dart';
import 'support/mock_product_repository.dart';

void main() {
  testWidgets('page colors survive caching and stay local to their page', (
    tester,
  ) async {
    final design = PublishedDesign.fromJson({
      'schema_version': 2,
      'pages': [
        {
          'page': 'cart',
          'root': {
            'type': 'page.home',
            'properties': {
              'screenBackground': '#FAF1EA',
              'screenPrimary': '#008899',
              'screenText': 'invalid',
            },
            'children': [],
          },
        },
      ],
    })!;
    expect(design.screenColors['cart']?.text, isNull);
    expect(
      PublishedDesign.fromJson(design.toDocument())!.screenColors,
      design.screenColors,
    );
    final cubit = DesignCubit(repository: FakeDesignRepository(design));
    addTearDown(cubit.close);
    await cubit.initialLoad;
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          home: Column(
            children: [
              for (final id in ['cart', 'home'])
                DesignScreenTheme(pageId: id, child: Text(id)),
            ],
          ),
        ),
      ),
    );
    final cart = Theme.of(tester.element(find.text('cart')));
    expect(cart.scaffoldBackgroundColor, const Color(0xfffaf1ea));
    expect(cart.colorScheme.primary, const Color(0xff008899));
    expect(
      Theme.of(tester.element(find.text('home'))).colorScheme.primary,
      isNot(cart.colorScheme.primary),
    );
  });

  test('screen overrides select only registered built-in presets', () {
    final raw = {
      'preset': 'classic',
      'screen_overrides': {'home': 'modern', 'checkout': 'classic'},
    };

    expect(PublishedTheme.isValid(raw), isTrue);
    final theme = PublishedTheme.fromJson(raw);
    expect(theme.presetForScreen('home'), DesignPreset.modern);
    expect(theme.presetForScreen('checkout'), DesignPreset.classic);
    expect(theme.presetForScreen('orders'), DesignPreset.classic);
    expect(
      theme.componentVariantsForScreen('home'),
      DesignComponentVariants.modern,
    );
    expect(
      theme.componentVariantsForScreen('checkout'),
      DesignComponentVariants.none,
    );
    expect(theme.toJson()['screen_overrides'], raw['screen_overrides']);
  });

  test('invalid screens, values, and override shapes are rejected', () {
    expect(
      PublishedTheme.isValid({
        'screen_overrides': {'admin_console': 'modern'},
      }),
      isFalse,
    );
    expect(
      PublishedTheme.isValid({
        'screen_overrides': {'checkout': 'remote_widget'},
      }),
      isFalse,
    );
    expect(PublishedTheme.isValid({'screen_overrides': []}), isFalse);
    expect(
      PublishedTheme.isValid({
        'screen_overrides': {'see_all_products': 'modern'},
      }),
      isTrue,
    );
  });

  test('v2 rejects a v3 screen override while v3 accepts it', () {
    final document = {
      'theme': {
        'screen_overrides': {'checkout': 'modern'},
      },
      'pages': const [],
    };
    expect(
      PublishedDesign.fromJson({'schema_version': 2, ...document}),
      isNull,
    );
    expect(
      PublishedDesign.fromJson({'schema_version': 3, ...document}),
      isNotNull,
    );
  });

  test('forward SQL validator constrains screen ids and preset values', () {
    final migration = File(
      'supabase/migrations/20261207190000_theme_screen_preset_overrides.sql',
    ).readAsStringSync();
    expect(migration, contains("'screen_overrides'"));
    expect(migration, contains("return 'theme_screen_key'"));
    expect(migration, contains("return 'theme_screen_preset'"));
    expect(migration, contains("not in ('classic', 'modern')"));
    expect(migration, contains("v_theme ? 'screen_overrides'"));
    expect(migration, contains('core.app_design_uses_modern_preset'));
    expect(
      migration,
      contains('core.prevent_modern_theme_approval_revocation'),
    );
    expect(migration, contains('trg_app_design_screen_override_approval'));
  });

  test('cart product cards read the cart screen preset', () {
    final source = File('lib/features/cart/presentation/views/cart_page.dart')
        .readAsStringSync();
    expect(source, contains("designScreenKey: 'cart'"));
  });

  test('all product grids declare their customer screen preset', () {
    final favorites = File(
      'lib/features/favorites/presentation/views/favorites_page.dart',
    ).readAsStringSync();
    final seeAll = File(
      'lib/features/home/presentation/views/see_all_products_page.dart',
    ).readAsStringSync();
    final search = File(
      'lib/features/search/presentation/views/search_page.dart',
    ).readAsStringSync();
    final categories = File(
      'lib/features/categories/presentation/views/widgets/category_body.dart',
    ).readAsStringSync();
    expect(favorites, contains("designScreenKey: 'favourites'"));
    expect(seeAll, contains("designScreenKey: 'see_all_products'"));
    expect(search, contains("designScreenKey: 'search'"));
    expect(categories, contains("designScreenKey: 'categories'"));
  });

  testWidgets(
    'screen preset selects a local card variant while others inherit',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 500);
      final design = DesignCubit(
        repository: FakeDesignRepository(
          const PublishedDesign(
            theme: PublishedTheme(
              screenPresets: {
                'home': DesignPreset.modern,
                'cart': DesignPreset.modern,
              },
            ),
          ),
        ),
      );
      await design.initialLoad;
      addTearDown(design.close);
      const product = ProductModel(
        id: 'coffee',
        nameEn: 'House coffee',
        nameAr: 'قهوة البيت',
        categoryEn: 'Coffee',
        categoryAr: 'قهوة',
        descriptionEn: 'Freshly prepared',
        descriptionAr: 'تحضير طازج',
        price: 15,
        image: '',
      );

      await tester.pumpWidget(
        BlocProvider.value(
          value: design,
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: Scaffold(
              body: Row(
                children: [
                  Expanded(
                    child: ProductCard(
                      key: const ValueKey('cart-product'),
                      product: product,
                      showFavorite: false,
                      designScreenKey: 'cart',
                    ),
                  ),
                  Expanded(
                    child: ProductCard(
                      key: const ValueKey('home-product'),
                      product: product,
                      showFavorite: false,
                      designScreenKey: 'home',
                    ),
                  ),
                  Expanded(
                    child: ProductCard(
                      key: const ValueKey('catalog-product'),
                      product: product,
                      showFavorite: false,
                      designScreenKey: 'categories',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      RoundedRectangleBorder cardShape(String key) {
        final surfaces = tester.widgetList<Material>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Material),
          ),
        );
        return surfaces
                .firstWhere(
                  (surface) => surface.shape is RoundedRectangleBorder,
                )
                .shape!
            as RoundedRectangleBorder;
      }

      expect(cardShape('home-product').borderRadius, BorderRadius.circular(24));
      expect(cardShape('cart-product').borderRadius, BorderRadius.circular(24));
      expect(
        cardShape('catalog-product').borderRadius,
        BorderRadius.circular(AppRadius.r18),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('product grid forwards the selected screen preset', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final design = DesignCubit(
      repository: FakeDesignRepository(
        const PublishedDesign(
          theme: PublishedTheme(
            screenPresets: {'favourites': DesignPreset.modern},
          ),
        ),
      ),
    );
    await design.initialLoad;
    addTearDown(design.close);
    final favorites = FavoritesCubit(
      repository: const MockProductRepository(),
      favorites: FavoritesRepositoryImpl(userIdProvider: () => null),
    );
    addTearDown(favorites.close);
    const product = ProductModel(
      id: 'coffee',
      nameEn: 'House coffee',
      nameAr: 'قهوة البيت',
      categoryEn: 'Coffee',
      categoryAr: 'قهوة',
      descriptionEn: 'Freshly prepared',
      descriptionAr: 'تحضير طازج',
      price: 15,
      image: '',
    );

    await tester.pumpWidget(
      BlocProvider.value(
        value: design,
        child: BlocProvider.value(
          value: favorites,
          child: MaterialApp(
            theme: ThemeClass.light(),
            home: const Scaffold(
              body: ProductsGridView(
                products: [product],
                designScreenKey: 'favourites',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final card = tester.widget<ProductCard>(find.byType(ProductCard));
    expect(card.designScreenKey, 'favourites');
    final material = tester
        .widgetList<Material>(
          find.descendant(
            of: find.byType(ProductCard),
            matching: find.byType(Material),
          ),
        )
        .firstWhere((surface) => surface.shape is RoundedRectangleBorder);
    expect(
      (material.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(24),
    );
    expect(tester.takeException(), isNull);
  });
}
