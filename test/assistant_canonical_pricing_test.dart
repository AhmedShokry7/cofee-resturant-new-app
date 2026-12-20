import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/assistant/presentation/manager/assistant/assistant_cubit.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

import 'support/mock_product_repository.dart';

class _PricingCatalog extends MockProductRepository {
  _PricingCatalog({
    this.failResolution = false,
    this.available = true,
    this.requireSize = false,
  });

  final bool failResolution;
  final bool available;
  final bool requireSize;
  String? seenBranchId;
  List<String> seenOptionIds = const [];

  static const _groups = <OptionGroup>[
    OptionGroup(
      id: 'size',
      code: 'size',
      nameAr: 'الحجم',
      nameEn: 'Size',
      isSingleSelect: true,
      minSelect: 0,
      maxSelect: 1,
      isRequired: false,
      values: [
        OptionValue(
          id: 'medium-id',
          code: 'medium',
          nameAr: 'وسط',
          nameEn: 'Medium',
          priceDelta: 5,
        ),
      ],
    ),
    OptionGroup(
      id: 'extras',
      code: 'extras',
      nameAr: 'إضافات',
      nameEn: 'Extras',
      isSingleSelect: false,
      minSelect: 0,
      maxSelect: 3,
      isRequired: false,
      values: [
        OptionValue(
          id: 'shot-id',
          code: 'extra-shot',
          nameAr: 'جرعة إسبرسو إضافية',
          nameEn: 'Extra Espresso Shot',
          priceDelta: 8,
        ),
      ],
    ),
  ];

  @override
  Future<Map<String, List<OptionGroup>>> getOptionsByProduct(
    List<String> productIds,
  ) async {
    if (productIds.isNotEmpty && !productIds.contains('3')) return const {};
    if (!requireSize) return const {'3': _groups};
    final size = _groups.first;
    return {
      '3': [
        OptionGroup(
          id: size.id,
          code: size.code,
          nameAr: size.nameAr,
          nameEn: size.nameEn,
          isSingleSelect: size.isSingleSelect,
          minSelect: 1,
          maxSelect: size.maxSelect,
          isRequired: true,
          values: size.values,
        ),
        _groups.last,
      ],
    };
  }

  @override
  Future<ResolvedPrice?> resolvePrice(
    String productId, {
    String? branchId,
    List<String> optionValueIds = const [],
  }) async {
    seenBranchId = branchId;
    seenOptionIds = List<String>.of(optionValueIds);
    if (failResolution) throw StateError('synthetic pricing outage');
    return ResolvedPrice(
      unitPrice: optionValueIds.isEmpty ? 12.75 : 26.25,
      currencyCode: 'SAR',
      isAvailable: available,
    );
  }
}

class _NoOrders implements OrdersRepository {
  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  @override
  Future<PlacedOrder> placeOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {}

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async => const [];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  Future<AssistantCubit> startAssistant(_PricingCatalog catalog) async {
    final cubit = AssistantCubit(
      catalog: catalog,
      orders: _NoOrders(),
      branchId: 'branch-north',
    );
    await cubit.start();
    return cubit;
  }

  Future<void> ask(AssistantCubit cubit, String question) async {
    await cubit.sendMessage(question);
    for (var i = 0; i < 200 && cubit.state.typing; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test('uses canonical effective price and selected branch', () async {
    final catalog = _PricingCatalog();
    final cubit = await startAssistant(catalog);
    addTearDown(cubit.close);

    await ask(cubit, 'How much is the Latte?');

    expect(catalog.seenBranchId, 'branch-north');
    expect(catalog.seenOptionIds, isEmpty);
    expect(cubit.state.messages.last.text, contains('12.75 SAR'));
    expect(cubit.state.messages.last.text, isNot(contains('35.00')));
  });

  test('sends explicitly named modifier ids to canonical pricing', () async {
    final catalog = _PricingCatalog();
    final cubit = await startAssistant(catalog);
    addTearDown(cubit.close);

    await ask(cubit, 'How much is the Latte, Medium with Extra Espresso Shot?');

    expect(catalog.seenOptionIds, containsAll(['medium-id', 'shot-id']));
    expect(cubit.state.messages.last.text, contains('26.25 SAR'));
  });

  test('separates branch unavailability from the quoted price', () async {
    final catalog = _PricingCatalog(available: false);
    final cubit = await startAssistant(catalog);
    addTearDown(cubit.close);

    await ask(cubit, 'How much is the Latte?');

    expect(cubit.state.messages.last.text, contains('12.75 SAR'));
    expect(cubit.state.messages.last.text, contains('unavailable to order'));
  });

  test(
    'does not fall back to the cached snapshot price on resolver failure',
    () async {
      final catalog = _PricingCatalog(failResolution: true);
      final cubit = await startAssistant(catalog);
      addTearDown(cubit.close);

      await ask(cubit, 'How much is the Latte?');

      expect(cubit.state.messages.last.text, contains('could not be verified'));
      expect(cubit.state.messages.last.text, isNot(contains('35.00')));
    },
  );

  test(
    'does not quote base price when a required modifier is missing',
    () async {
      final catalog = _PricingCatalog(requireSize: true);
      final cubit = await startAssistant(catalog);
      addTearDown(cubit.close);

      await ask(cubit, 'How much is the Latte?');

      expect(catalog.seenBranchId, isNull);
      expect(cubit.state.messages.last.text, contains('required to verify'));
      expect(cubit.state.messages.last.text, isNot(contains('35.00')));
    },
  );
}
