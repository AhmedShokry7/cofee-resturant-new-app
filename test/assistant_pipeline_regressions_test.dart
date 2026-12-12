// Regression tests for the assistant reply pipeline hardening: superseded
// turns, canned fallback answers, false action claims, replies that empty
// out during sanitizing, fresh consent reads, and decoupled turn recording.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/features/assistant/data/assistant_retrieval.dart';
import 'package:new_coffee/features/assistant/data/assistant_server_memory.dart';
import 'package:new_coffee/features/assistant/data/llm/llm_client.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';
import 'package:new_coffee/features/assistant/presentation/manager/assistant/assistant_cubit.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

import 'support/mock_product_repository.dart';

class _NoOrders implements OrdersRepository {
  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  @override
  Future<void> syncCart({
    required String branchId,
    required List<PlaceOrderLine> lines,
  }) async {}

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

class _FakeStore implements AssistantMemoryStore {
  bool memoryEnabled = false;
  bool failUserLog = false;
  final List<({String role, String text})> logged = [];
  final List<String> rememberedKeys = [];
  List<AssistantMemoryItem> items = [];

  @override
  Future<AssistantMemoryConsent> consent() async => AssistantMemoryConsent(
    memoryEnabled: memoryEnabled,
    version: memoryEnabled ? 'v1' : '',
  );

  @override
  Future<void> setConsent({
    required bool memory,
    bool webSearch = false,
  }) async {
    memoryEnabled = memory;
  }

  @override
  Future<List<AssistantMemoryItem>> recall({
    String query = '',
    int limit = 12,
  }) async => items;

  @override
  Future<String?> remember({
    required AssistantMemoryKind kind,
    required String key,
    required String value,
    AssistantMemorySource source = AssistantMemorySource.userSaid,
    double confidence = 0.8,
    bool isSecret = false,
    String? conversationId,
    String? locale,
  }) async {
    rememberedKeys.add(key);
    return 'm-${rememberedKeys.length}';
  }

  @override
  Future<({String conversationId, String messageId})?> logMessage({
    String? conversationId,
    required String role,
    required String text,
    String? topic,
    List<String> sources = const [],
  }) async {
    if (failUserLog && role == 'user') return null;
    logged.add((role: role, text: text));
    return (
      conversationId: conversationId ?? 'c-1',
      messageId: 'srv-${logged.length}',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubClient implements LlmClient {
  _StubClient(this.reply);

  final LlmReply? reply;
  Completer<LlmReply?>? gate;
  bool lastPersonal = false;

  @override
  Future<LlmReply?> complete({
    required String system,
    required List<Map<String, String>> history,
    required String query,
    String questionKey = '',
    bool learn = true,
    bool personal = false,
    bool webSearch = false,
    bool captureKnowledgeGap = false,
  }) {
    lastPersonal = personal;
    final pending = gate;
    if (pending != null) return pending.future;
    return Future<LlmReply?>.value(reply);
  }
}

Future<AssistantCubit> _openChat(
  AssistantMemoryStore store, {
  LlmClient? llmClient,
}) async {
  final cubit = AssistantCubit(
    catalog: const MockProductRepository(),
    orders: _NoOrders(),
    memoryStore: store,
    retrieval: const NoRetrieval(),
    llmClient: llmClient,
  );
  addTearDown(cubit.close);
  await cubit.start();
  await Future<void>.delayed(const Duration(milliseconds: 50));
  return cubit;
}

String _lastAssistantText(AssistantCubit cubit) => cubit.state.messages
    .lastWhere((message) => message.role == MessageRole.assistant)
    .text;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a reply still in flight is dropped when the chat switches', () async {
    final gate = Completer<LlmReply?>();
    final client = _StubClient(null)..gate = gate;
    final cubit = await _openChat(_FakeStore(), llmClient: client);

    await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
    await cubit.newChat();
    gate.complete(const LlmReply(text: 'رد النموذج المتأخر', provider: 'groq'));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final texts = cubit.state.messages.map((m) => m.text).join('\n');
    expect(texts, isNot(contains('رد النموذج المتأخر')));
  });

  test(
    'a canned server fallback never replaces the grounded local answer',
    () async {
      final client = _StubClient(
        const LlmReply(text: 'CANNED FALLBACK', provider: 'fallback'),
      );
      final cubit = await _openChat(_FakeStore(), llmClient: client);

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(_lastAssistantText(cubit), isNot(contains('CANNED FALLBACK')));
      expect(_lastAssistantText(cubit).trim(), isNotEmpty);
    },
  );

  test(
    'a reply claiming an action that never happened falls back local',
    () async {
      final client = _StubClient(
        const LlmReply(
          text: 'تمت إضافة اللاتيه إلى السلة بنجاح',
          provider: 'groq',
        ),
      );
      final cubit = await _openChat(_FakeStore(), llmClient: client);

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(_lastAssistantText(cubit), isNot(contains('إلى السلة')));
    },
  );

  test(
    'an emoji-only reply that sanitizes to empty falls back local',
    () async {
      final client = _StubClient(
        const LlmReply(text: '😀😀😀', provider: 'groq'),
      );
      final cubit = await _openChat(_FakeStore(), llmClient: client);

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      final shown = _lastAssistantText(cubit);
      expect(shown.trim(), isNotEmpty);
      expect(shown, isNot('😀😀😀'));
    },
  );

  test('consent granted mid-chat is honored by the next model call', () async {
    final store = _FakeStore();
    final client = _StubClient(const LlmReply(text: 'تمام', provider: 'groq'));
    final cubit = await _openChat(store, llmClient: client);

    store.memoryEnabled = true;
    await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(client.lastPersonal, isTrue);
  });

  test('a failed user-line log does not drop what the customer said', () async {
    final store = _FakeStore()
      ..memoryEnabled = true
      ..failUserLog = true;
    final cubit = await _openChat(store);

    await cubit.sendMessage('انا بحب اللاتيه جدا');
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(store.rememberedKeys, isNotEmpty);
  });
}
