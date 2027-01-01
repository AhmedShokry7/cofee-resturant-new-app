// The cart page's load states, tested through the page.
//
// A cart is only known after a read — a device slot and, for a signed-in
// customer, a server round trip — so the page must not present "Your cart is
// empty" while that read is still running. The other half matters just as much:
// a customer who genuinely has nothing must not be left staring at a skeleton.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/cart/presentation/views/cart_page.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_card.dart';
import 'package:new_coffee/shared/widgets/shimmer/page_skeletons.dart';

import 'support/mock_product_repository.dart';
import 'support/fake_design_repository.dart';
import 'support/toastification_test_setup.dart';

/// A catalogue that answers only when the test releases it, standing in for the
/// round trip a restored cart has to wait on.
class _SlowCatalog extends MockProductRepository {
  _SlowCatalog(this._release);

  final Completer<void> _release;

  @override
  Future<ProductModel?> getById(String id, {String? branchId}) async {
    await _release.future;
    return super.getById(id, branchId: branchId);
  }
}

class _FailingCartRepository implements CartRepository {
  int reads = 0;

  @override
  Future<CartSnapshot?> fetchSnapshot({required String branchId}) async {
    reads++;
    throw StateError('isolated server snapshot failure');
  }

  @override
  Future<CartSnapshot> replaceSnapshot({
    required String branchId,
    required int expectedRevision,
    required String operationId,
    required List<CartLine> lines,
  }) => throw UnimplementedError();
}

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);
  Future<CartCubit> pumpCart(
    WidgetTester tester,
    CatalogRepository catalog, {
    DesignCubit? design,
    CartRepository? cartRepository,
    String? Function()? userIdProvider,
    String? branchId,
  }) async {
    tester.view.physicalSize = const Size(360, 690) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = CartCubit(
      cartRepository: cartRepository ?? LocalCartRepository(),
      catalogRepository: catalog,
      userIdProvider: userIdProvider,
      branchId: branchId,
    );
    addTearDown(cubit.close);

    Widget page = BlocProvider.value(value: cubit, child: const CartPage());
    if (design != null) {
      page = BlocProvider.value(value: design, child: page);
    }
    await tester.pumpWidget(
      ToastificationWrapper(child: MaterialApp(home: page)),
    );
    await tester.pump();
    return cubit;
  }

  testWidgets(
    'the studio publication changes the title and preserves the cart items',
    (tester) async {
      final locale = AppLocale.instance;
      final previous = locale.language;
      addTearDown(() => locale.debugSet(previous));
      locale.debugSet(AppLanguage.arabic);
      SharedPreferences.setMockInitialValues({
        'cart_v1_guest': jsonEncode([
          {'productId': '1', 'quantity': 2},
        ]),
      });
      // The Admin UI test compares the entire publish payload to this fixture.
      final file = File('app/admin_app/test/fixtures/published_cart.json');
      final design = DesignCubit(
        repository: FakeDesignRepository(
          PublishedDesign.fromJson(jsonDecode(file.readAsStringSync())),
        ),
      );
      addTearDown(design.close);
      await design.initialLoad;
      final cart = await pumpCart(
        tester,
        const MockProductRepository(),
        design: design,
      );
      await cart.settled;
      await tester.pumpAndSettle();
      expect(find.text('سلة الطلبات'), findsOneWidget);
      expect(find.text(S.cart), findsNothing);
      expect(find.text('Espresso'), findsOneWidget);
      expect(find.byType(ProductCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a cart still on its way is not announced as empty', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cart_v1_guest': jsonEncode([
        {'productId': '1', 'quantity': 2},
      ]),
    });
    final release = Completer<void>();

    await pumpCart(tester, _SlowCatalog(release));

    expect(find.byType(CartLinesSkeleton), findsOneWidget);
    expect(find.text(S.cartEmpty), findsNothing);

    release.complete();
    await tester.pumpAndSettle();

    expect(find.byType(CartLinesSkeleton), findsNothing);
    expect(find.byType(ProductCard), findsOneWidget);
    expect(find.text('Espresso'), findsOneWidget);
    expect(find.text(S.cartEmpty), findsNothing);
  });

  testWidgets('a cart that is really empty stops loading', (tester) async {
    SharedPreferences.setMockInitialValues({});

    final cubit = await pumpCart(tester, const MockProductRepository());
    await cubit.settled;
    await tester.pumpAndSettle();

    expect(find.byType(CartLinesSkeleton), findsNothing);
    expect(find.text(S.cartEmpty), findsOneWidget);
  });

  testWidgets('a failed server cart read is not shown as an empty cart', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = _FailingCartRepository();
    final cubit = await pumpCart(
      tester,
      const MockProductRepository(),
      cartRepository: repository,
      userIdProvider: () => 'customer-fixture',
      branchId: 'branch-fixture',
    );
    await cubit.settled;
    await tester.pump();

    expect(find.text(S.cartEmpty), findsNothing);
    expect(find.text(S.couldNotLoadCart), findsWidgets);
    expect(find.text(S.retry), findsOneWidget);

    await tester.tap(find.text(S.retry));
    await cubit.settled;
    await tester.pump();
    expect(repository.reads, 2);
    expect(find.text(S.cartEmpty), findsNothing);
  });

  testWidgets('Modern cart uses the shared rounded summary surface', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cart_v1_guest': jsonEncode([
        {'productId': '1', 'quantity': 2},
      ]),
    });
    final design = DesignCubit(
      repository: FakeDesignRepository(
        const PublishedDesign(
          theme: PublishedTheme(
            screenPresets: {'cart': DesignPreset.modern},
            spacingScale: DesignSpacingScale.spacious,
            radiusScale: DesignRadiusScale.soft,
          ),
        ),
      ),
    );
    await design.initialLoad;
    addTearDown(design.close);

    final cart = await pumpCart(
      tester,
      const MockProductRepository(),
      design: design,
    );
    await cart.settled;
    await tester.pumpAndSettle();

    expect(find.byType(Card), findsOneWidget);
    final summary = tester.widget<Card>(find.byType(Card));
    expect(
      (summary.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(AppRadius.r24 * DesignRadiusScale.soft.factor),
    );
    expect(
      summary.margin,
      EdgeInsets.fromLTRB(
        AppSpacing.lg * DesignSpacingScale.spacious.factor,
        AppSpacing.sm * DesignSpacingScale.spacious.factor,
        AppSpacing.lg * DesignSpacingScale.spacious.factor,
        AppSpacing.lg * DesignSpacingScale.spacious.factor,
      ),
    );
    expect(find.text(S.proceedToCheckout), findsOneWidget);
    expect(find.byType(ProductCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
