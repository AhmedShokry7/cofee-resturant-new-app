// What the assistant hands to the language model.
//
// The model only ever sees what this file builds, so a missing fact here is a
// fact the model has to guess. It guessed the currency once: "35 dinars" and
// "40 IQD" for a shop that charges riyals.
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/features/assistant/data/assistant_memory.dart';
import 'package:new_coffee/features/assistant/data/assistant_snapshot.dart';
import 'package:new_coffee/features/assistant/data/llm/rag_context.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';

import 'support/mock_product_repository.dart';

void main() {
  final snapshot = AssistantSnapshot(
    products: const [
      ProductModel(
        id: 'p1',
        name: 'Latte',
        nameAr: 'لاتيه',
        nameEn: 'Latte',
        category: 'Hot Coffee',
        description: 'Espresso and steamed milk.',
        price: 35,
        image: '',
        allergens: ['milk'],
        isAvailableAtBranch: true,
      ),
    ],
    orders: const <OrderItemModel>[],
  );

  test('the live context does not expose a cached price as a quote', () {
    final context = buildLiveContext(
      AssistantMemory(replyArabic: true),
      snapshot: snapshot,
    );

    expect(context, contains('Canonical price resolver'));
    expect(
      context,
      contains('Exact prices and modifier totals are not present'),
    );
    expect(context, isNot(contains('35')));
  });

  test('the system prompt keeps the model on the shop currency', () {
    final prompt = buildSystemPrompt(
      memory: AssistantMemory(replyArabic: true),
    );

    expect(prompt, contains('SAR'));
    expect(prompt, contains('Latin digits'));
    expect(prompt, contains('never invent products, prices'));
  });

  test('no example answer ends by pitching something', () {
    // The examples teach the shape of an answer better than the rules do, so a
    // single "تحب أضيفه لك؟" in one of them reappears in every reply.
    final prompt = buildSystemPrompt(
      memory: AssistantMemory(replyArabic: true),
    );
    final examples = prompt
        .split('Examples of the right answer')
        .last
        .split('\n')
        .where((line) => line.startsWith('Assistant: '))
        .toList();

    expect(examples, isNotEmpty);
    for (final line in examples) {
      expect(line, isNot(contains('؟')));
      expect(line, isNot(contains('?')));
    }
  });

  test(
    'the menu is grounded with catalogue facts without quoting cached price',
    () {
      final context = buildLiveContext(
        AssistantMemory(replyArabic: true),
        snapshot: snapshot,
      );

      expect(context, contains('Latte'));
      expect(context, isNot(contains('لاتيه')));
      expect(context, contains('Espresso and steamed milk'));
      expect(context, contains('milk'));
      expect(context, contains('branch ordering available'));
      expect(context, contains('physical stock unknown'));
      expect(context, isNot(contains('35')));
      expect(
        context,
        contains('Exact prices and modifier totals are not present'),
      );
    },
  );

  test('branch availability does not claim physical stock', () {
    final unavailable = snapshot.products.single.copyWith(
      isAvailableAtBranch: false,
      branchUnavailableReason: 'temporarily paused',
      allergens: const [],
    );
    final context = buildLiveContext(
      AssistantMemory(replyArabic: true),
      snapshot: AssistantSnapshot(products: [unavailable]),
    );

    expect(context, contains('branch ordering unavailable'));
    expect(context, contains('physical stock unknown'));
    expect(context, contains('allergens not listed'));
    expect(context, isNot(contains('in stock')));
  });

  test(
    'order and cart details are omitted unless their subject is relevant',
    () {
      final privateSnapshot = AssistantSnapshot(
        products: snapshot.products,
        orders: [
          OrderItemModel(
            id: 'order-line-a',
            orderId: 'order-a',
            orderNumber: 'ORDER-A-PRIVATE',
            product: snapshot.products.single,
            status: OrderStatus.active,
            quantity: 2,
          ),
          OrderItemModel(
            id: 'order-line-b',
            orderId: 'order-b',
            orderNumber: 'ORDER-B-PRIVATE',
            product: const ProductModel(
              id: 'p2',
              name: 'Mocha',
              nameAr: 'موكا',
              nameEn: 'Mocha',
              category: 'Hot Coffee',
              price: 38,
              image: '',
            ),
            status: OrderStatus.active,
            quantity: 1,
          ),
        ],
      );

      final generalContext = buildLiveContext(
        AssistantMemory(replyArabic: true),
        snapshot: privateSnapshot,
        cartProductIds: const {'p1'},
        includeMenu: false,
        includeOrders: false,
        includeCart: false,
        includePersonalization: false,
      );
      expect(generalContext, isEmpty);

      final orderContext = buildLiveContext(
        AssistantMemory(replyArabic: true),
        snapshot: privateSnapshot,
        cartProductIds: const {'p1'},
        includeMenu: false,
        includeOrders: true,
        relevantOrderIds: const {'ORDER-A-PRIVATE'},
        includeCart: false,
        includePersonalization: false,
      );
      expect(orderContext, contains('Orders (product | status | qty)'));
      expect(orderContext, contains('Latte'));
      expect(orderContext, isNot(contains('Mocha')));
      expect(orderContext, isNot(contains('Cart:')));
      expect(orderContext, isNot(contains('Menu (name |')));

      final cartContext = buildLiveContext(
        AssistantMemory(replyArabic: true),
        snapshot: privateSnapshot,
        cartProductIds: const {'p1'},
        includeMenu: false,
        includeOrders: false,
        includeCart: true,
        includePersonalization: false,
      );
      expect(cartContext, contains('Cart: Latte.'));
      expect(cartContext, isNot(contains('Orders:')));
    },
  );

  test(
    'general questions can omit learned profile details from the prompt',
    () {
      final memory = AssistantMemory(replyArabic: true, totalChats: 12);
      memory.recordCategory('hot-coffee');

      final prompt = buildSystemPrompt(
        memory: memory,
        includePersonalization: false,
      );
      expect(prompt, isNot(contains('The user enjoys')));
      expect(prompt, isNot(contains('They have chatted')));
    },
  );

  test('Arabic prompts tell the model to preserve English product names', () {
    final prompt = buildSystemPrompt(
      memory: AssistantMemory(replyArabic: true),
    );

    expect(prompt, contains('Keep product names exactly as written'));
    expect(prompt, contains('write every other word in the customer language'));
  });

  test('a failed orders read is not reported as "no orders"', () {
    final context = buildLiveContext(
      AssistantMemory(replyArabic: true),
      snapshot: const AssistantSnapshot(
        products: [],
        ordersState: DataState.failed,
      ),
    );

    expect(context, isNot(contains('Orders: none.')));
    expect(context, contains('Orders: temporarily unavailable'));
  });

  test('a failed menu read is not reported as an empty shop', () {
    final context = buildLiveContext(
      AssistantMemory(replyArabic: true),
      snapshot: const AssistantSnapshot(
        products: [],
        productsState: DataState.failed,
      ),
    );

    expect(context, contains('Menu: temporarily unavailable'));
    expect(context, isNot(contains('Menu (name | category')));
  });

  test('load marks a failed orders read instead of an empty one', () async {
    final loaded = await AssistantSnapshot.load(
      catalog: const MockProductRepository(),
      activeOrders: () async => throw Exception('orders read failed'),
    );

    expect(loaded.ordersState, DataState.failed);
    expect(loaded.orders, isEmpty);
    expect(loaded.productsState, DataState.loaded);
    expect(loaded.products, isNotEmpty);
  });
}
