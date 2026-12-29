// The assistant's long-term memory and its retrieval, both behind the
// consent switch.
//
// What these tests guard is the privacy contract, not the wording of an
// answer: nothing is written for a customer who never agreed, a preference
// they stated is written once they did, and taking the agreement back deletes
// the island rather than muting it.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/assistant/data/assistant_conversation_log.dart';
import 'package:new_coffee/features/assistant/data/assistant_retrieval.dart';
import 'package:new_coffee/features/assistant/data/assistant_server_memory.dart';
import 'package:new_coffee/features/assistant/data/llm/llm_client.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';
import 'package:new_coffee/features/assistant/presentation/manager/assistant/assistant_cubit.dart';
import 'package:new_coffee/features/assistant/presentation/manager/assistant_memory/assistant_memory_cubit.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

import 'support/mock_product_repository.dart';

/// No order history: these tests are about what is remembered, not about the
/// catalogue the answer is built from.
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

/// Records every call the assistant makes against the customer's island.
class _FakeStore implements AssistantMemoryStore {
  _FakeStore({
    this.memoryEnabled = false,
    this.webSearchEnabled = false,
    List<AssistantMemoryItem>? items,
    this.consentError,
    this.setConsentError,
    this.forgetError,
    this.eraseError,
  }) : items = items ?? [];

  bool memoryEnabled;
  bool webSearchEnabled;
  final Object? setConsentError;
  final Object? forgetError;
  final Object? eraseError;
  final Object? consentError;
  final List<({String role, String text})> logged = [];
  final List<({AssistantMemoryKind kind, String key, bool isSecret})>
  remembered = [];
  final List<int> ratings = [];
  List<AssistantMemoryItem> items;
  AssistantTranscript transcript = const AssistantTranscript();
  int eraseCount = 0;
  int setConsentCount = 0;
  int recallCount = 0;

  @override
  Future<AssistantMemoryConsent> consent() async {
    if (consentError != null) throw consentError!;
    return AssistantMemoryConsent(
      memoryEnabled: memoryEnabled,
      webSearchEnabled: webSearchEnabled,
      version: memoryEnabled ? 'v1' : '',
    );
  }

  @override
  Future<void> setConsent({
    required bool memory,
    bool webSearch = false,
  }) async {
    if (setConsentError != null) throw setConsentError!;
    setConsentCount++;
    memoryEnabled = memory;
    webSearchEnabled = webSearch;
  }

  @override
  Future<List<AssistantMemoryItem>> recall({
    String query = '',
    int limit = 12,
  }) async {
    recallCount++;
    return items;
  }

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
    remembered.add((kind: kind, key: key, isSecret: isSecret));
    return 'm-${remembered.length}';
  }

  @override
  Future<int> forget({String? id, String? key}) async {
    if (forgetError != null) throw forgetError!;
    items.removeWhere((item) => item.id == id || item.key == key);
    return 1;
  }

  @override
  Future<void> erase() async {
    if (eraseError != null) throw eraseError!;
    eraseCount++;
    items = [];
  }

  @override
  Future<({String conversationId, String messageId})?> logMessage({
    String? conversationId,
    required String role,
    required String text,
    String? topic,
    List<String> sources = const [],
  }) async {
    logged.add((role: role, text: text));
    return (
      conversationId: conversationId ?? 'c-1',
      messageId: 'srv-${logged.length}',
    );
  }

  @override
  Future<AssistantTranscript> recentTranscript({int limit = 8}) async =>
      transcript;

  @override
  Future<void> recordFeedback({
    String? messageId,
    String? conversationId,
    required int rating,
    String? correction,
    String? question,
    String? answer,
  }) async {
    ratings.add(rating);
  }
}

/// A model that keeps what it was shown, so the prompt can be asserted.
class _RecordingClient implements LlmClient {
  final List<Map<String, String>> lastHistory = [];
  String lastSystem = '';
  bool lastLearn = true;
  bool lastPersonal = true;
  bool lastWebSearch = false;

  @override
  Future<LlmReply?> complete({
    required String system,
    required List<Map<String, String>> history,
    required String query,
    String? conversationId,
    String? resumeTaskId,
    bool learn = true,
    bool personal = false,
    bool webSearch = false,
    bool captureKnowledgeGap = false,
  }) async {
    lastSystem = system;
    lastLearn = learn;
    lastPersonal = personal;
    lastWebSearch = webSearch;
    lastHistory
      ..clear()
      ..addAll(history);
    return const LlmReply(text: 'المتجر يفتح السابعة صباحاً', provider: 'groq');
  }

  /// كل ما رآه النموذج فعلًا: النظام زائد رسالة البيانات والتاريخ.
  String get combinedPrompt => [
    lastSystem,
    for (final message in lastHistory) message['content'] ?? '',
  ].join('\n');
}

class _FakeRetrieval implements AssistantRetrieval {
  _FakeRetrieval(this.sources);

  final List<RetrievedSource> sources;
  int calls = 0;

  @override
  Future<List<RetrievedSource>> search(
    String query, {
    String? branchId,
    required String locale,
    int limit = 6,
  }) async {
    calls++;
    return sources;
  }
}

const _hoursSource = RetrievedSource(
  sourceType: 'article',
  sourceId: 'faq-hours',
  title: 'مواعيد العمل',
  body: 'من السابعة صباحاً حتى الحادية عشرة مساءً',
  score: 0.8,
);

AssistantMemoryItem _memory({
  required String id,
  required AssistantMemoryKind kind,
  required String key,
  String value = '',
}) => AssistantMemoryItem(
  id: id,
  kind: kind,
  key: key,
  value: value,
  confidence: 0.8,
  source: AssistantMemorySource.userSaid,
  lastSeen: DateTime(2026, 11, 5),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocale.instance.debugSet(AppLanguage.arabic);
  });

  Future<AssistantCubit> openChat(
    AssistantMemoryStore store, {
    AssistantRetrieval retrieval = const NoRetrieval(),
    LlmClient? llmClient,
  }) async {
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      memoryStore: store,
      retrieval: retrieval,
      llmClient: llmClient,
    );
    addTearDown(cubit.close);
    await cubit.start();
    return cubit;
  }

  /// The island is read in the background so the greeting never waits; a test
  /// that needs it gives it the same room.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  group('the consent gate', () {
    test('nothing is written for a customer who never agreed', () async {
      final store = _FakeStore();
      final cubit = await openChat(store);

      await cubit.sendMessage('انا بحب اللاتيه');
      await settle();

      expect(store.logged, isEmpty);
      expect(store.remembered, isEmpty);
    });

    test(
      'unknown consent fails closed for assistant personalization',
      () async {
        final store = _FakeStore(
          memoryEnabled: true,
          items: [
            _memory(
              id: 'm-1',
              kind: AssistantMemoryKind.fact,
              key: 'name:first',
              value: 'Ahmed',
            ),
          ],
          consentError: StateError('private backend detail'),
        );
        final cubit = await openChat(store);
        await settle();

        expect(cubit.state.consent.memoryEnabled, isFalse);
        expect(cubit.state.memories, isEmpty);
      },
    );

    test(
      'a stated preference is remembered once the customer agreed',
      () async {
        final store = _FakeStore(memoryEnabled: true);
        final cubit = await openChat(store);

        await cubit.sendMessage('انا بحب اللاتيه');
        await settle();

        expect(
          store.remembered.map((memory) => memory.key),
          contains('prefers:latte'),
        );
        expect(
          store.logged.map((turn) => turn.role),
          containsAllInOrder(['user', 'assistant']),
        );
      },
    );

    test('taking consent back deletes the island', () async {
      final store = _FakeStore(
        memoryEnabled: true,
        items: [
          _memory(
            id: 'm-1',
            kind: AssistantMemoryKind.preference,
            key: 'prefers:لاتيه',
            value: 'انا بحب اللاتيه',
          ),
        ],
      );
      final cubit = await openChat(store);
      await settle();
      expect(cubit.state.memories, isNotEmpty);

      await cubit.setMemoryConsent(enabled: false);

      expect(store.eraseCount, 1);
      expect(cubit.state.memories, isEmpty);
    });

    test('a thumbs-up is recorded against the answer it is about', () async {
      final store = _FakeStore(memoryEnabled: true);
      final cubit = await openChat(store);

      await cubit.sendMessage('عايز قهوة سادة');
      await settle();
      final answer = cubit.state.messages.lastWhere(
        (message) => message.role == MessageRole.assistant,
      );

      await cubit.giveFeedback(answer.id, true);

      expect(store.ratings, contains(1));
    });
  });

  group('what the model is shown', () {
    test('a current shop article answers a business fact directly', () async {
      final client = _RecordingClient();
      final cubit = await openChat(
        _FakeStore(),
        retrieval: _FakeRetrieval(const [_hoursSource]),
        llmClient: client,
      );

      await cubit.sendMessage('انتم بتقفلوا امتى؟');
      await settle();

      final answer = cubit.state.messages.lastWhere(
        (message) => message.role == MessageRole.assistant,
      );
      expect(answer.text, contains('الحادية عشرة'));
      expect(answer.sources.map((source) => source.sourceId), ['faq-hours']);
      expect(client.lastSystem, isEmpty, reason: 'the provider is not needed');
    });

    test('a business fact without a shop article stays unverified', () async {
      final client = _RecordingClient();
      final cubit = await openChat(_FakeStore(), llmClient: client);

      await cubit.sendMessage('انتم بتقفلوا امتى؟');
      await settle();

      final answer = cubit.state.messages.lastWhere(
        (message) => message.role == MessageRole.assistant,
      );
      expect(answer.sourceId, 'shop-fact-unverified');
      expect(answer.text, contains('موثقة'));
      expect(answer.text, isNot(contains('9:00')));
      expect(answer.text, isNot(contains('10:00')));
      expect(
        client.lastSystem,
        isEmpty,
        reason: 'the model cannot fill the gap',
      );
    });

    test('retrieved documents replace the whole-catalogue dump', () async {
      final client = _RecordingClient();
      final cubit = await openChat(
        _FakeStore(),
        retrieval: _FakeRetrieval(const [_hoursSource]),
        llmClient: client,
      );

      // A question the local engine cannot answer, so the model is asked.
      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(client.combinedPrompt, contains('[faq-hours]'));
      expect(
        client.combinedPrompt,
        isNot(contains('Menu (name | category | price in SAR')),
        reason: 'the menu is not dumped when the shop already answered the question',
      );
    });

    test('the answer keeps the document it was read from', () async {
      final cubit = await openChat(
        _FakeStore(),
        retrieval: _FakeRetrieval(const [_hoursSource]),
        llmClient: _RecordingClient(),
      );

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      final answer = cubit.state.messages.lastWhere(
        (message) => message.role == MessageRole.assistant,
      );
      expect(answer.sources.map((source) => source.sourceId), ['faq-hours']);
    });

    test('a customer memory is only read back when consent is on', () async {
      final client = _RecordingClient();
      final store = _FakeStore(
        memoryEnabled: true,
        items: [
          _memory(
            id: 'm-1',
            kind: AssistantMemoryKind.preference,
            key: 'prefers:لاتيه',
            value: 'انا بحب اللاتيه',
          ),
        ],
      );
      final cubit = await openChat(
        store,
        retrieval: _FakeRetrieval(const [_hoursSource]),
        llmClient: client,
      );
      await settle();

      await cubit.sendMessage('رشحلي مشروب يناسب ذوقي');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(client.combinedPrompt, contains('[preference] prefers:لاتيه'));
    });

    test(
      'personal turns refresh memory so expired or deleted rows go stale',
      () async {
        final client = _RecordingClient();
        final store = _FakeStore(
          memoryEnabled: true,
          items: [
            _memory(
              id: 'm-1',
              kind: AssistantMemoryKind.preference,
              key: 'prefers:لاتيه',
              value: 'انا بحب اللاتيه',
            ),
          ],
        );
        final cubit = await openChat(
          store,
          retrieval: _FakeRetrieval(const [_hoursSource]),
          llmClient: client,
        );
        await settle();
        final startupRecallCount = store.recallCount;
        expect(cubit.state.memories, hasLength(1));

        // Model a deletion/expiry in another device while this screen remains open.
        store.items = [];
        await cubit.sendMessage('رشحلي مشروب يناسب ذوقي');
        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(store.recallCount, greaterThan(startupRecallCount));
        expect(cubit.state.memories, isEmpty);
        expect(client.combinedPrompt, isNot(contains('[preference]')));
      },
    );

    test(
      'consent alone does not attach customer memories to a general question',
      () async {
        final client = _RecordingClient();
        final store = _FakeStore(
          memoryEnabled: true,
          items: [
            _memory(
              id: 'm-1',
              kind: AssistantMemoryKind.preference,
              key: 'prefers:لاتيه',
              value: 'انا بحب اللاتيه',
            ),
          ],
        );
        final cubit = await openChat(store, llmClient: client);
        await settle();

        await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(client.combinedPrompt, isNot(contains('[preference]')));
        expect(client.lastPersonal, isFalse);
      },
    );

    test(
      'a personalised answer is never offered to the shared cache',
      () async {
        final client = _RecordingClient();
        final cubit = await openChat(
          _FakeStore(memoryEnabled: true),
          llmClient: client,
        );
        await settle();

        await cubit.sendMessage('رشحلي مشروب يناسب ذوقي');
        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(client.lastPersonal, isTrue);
        expect(
          client.lastLearn,
          isFalse,
          reason: "an answer built from one customer is not every customer's",
        );
      },
    );

    test(
      'the internet is not read for a customer who did not allow it',
      () async {
        final client = _RecordingClient();
        final cubit = await openChat(_FakeStore(), llmClient: client);
        await settle();

        await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(client.lastWebSearch, isFalse);
      },
    );

    test('the internet is read when the customer allowed it and the shop was silent', () async {
      final client = _RecordingClient();
      final cubit = await openChat(
        _FakeStore(webSearchEnabled: true),
        llmClient: client,
      );
      await settle();

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(client.lastWebSearch, isTrue);
    });

    test('the shop own pages answer first, so the web stays unread', () async {
      final client = _RecordingClient();
      final cubit = await openChat(
        _FakeStore(webSearchEnabled: true),
        retrieval: _FakeRetrieval(const [_hoursSource]),
        llmClient: client,
      );
      await settle();

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(client.combinedPrompt, contains('[faq-hours]'));
      expect(
        client.lastWebSearch,
        isFalse,
        reason: 'a question the shop can answer is not sent to a search engine',
      );
    });

    test('a new conversation is not handed the lines of the last one', () async {
      // The page opens a fresh chat every time, and the customer sees nothing of
      // the chat before it. An answer written from lines that are not on screen
      // would be the assistant remembering a conversation the customer closed.
      final client = _RecordingClient();
      final store = _FakeStore(memoryEnabled: true)
        ..transcript = AssistantTranscript(
          conversationId: 'c-old',
          messages: [
            LoggedMessage(
              id: 'l-1',
              role: 'user',
              text: 'كام سعر الموكا؟',
              at: DateTime(2026, 11, 1),
            ),
          ],
        );
      final cubit = await openChat(store, llmClient: client);
      await settle();

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(
        client.lastHistory,
        isNot(contains(equals({'role': 'user', 'content': 'كام سعر الموكا؟'}))),
      );
    });

    test(
      'a product follow-up gets only its public catalogue reference',
      () async {
        // The raw customer question stays in local history. The model gets only
        // the product name reconstructed from the current public catalogue.
        final client = _RecordingClient();
        final cubit = await openChat(
          _FakeStore(memoryEnabled: true),
          llmClient: client,
        );
        await settle();

        await cubit.sendMessage('What does Mocha taste like?');
        await cubit.sendMessage('Does it have caffeine?');
        await Future<void>.delayed(const Duration(milliseconds: 200));

        expect(
          client.lastHistory,
          contains(
            equals({
              'role': 'user',
              'content': 'Follow-up reference: public catalog product Mocha.',
            }),
          ),
        );
        expect(
          client.lastHistory,
          isNot(
            contains(
              equals({
                'role': 'user',
                'content': 'What does Mocha taste like?',
              }),
            ),
          ),
        );
      },
    );
  });

  group('the review screen', () {
    test('failed consent load is an error, not an empty memory list', () async {
      final store = _FakeStore(
        memoryEnabled: true,
        items: [
          _memory(
            id: 'm-1',
            kind: AssistantMemoryKind.fact,
            key: 'name:first',
            value: 'Ahmed',
          ),
        ],
        consentError: StateError('private backend detail'),
      );
      final cubit = AssistantMemoryCubit(store: store);
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.loadFailed, isTrue);
      expect(cubit.state.memories, isEmpty);
      expect(cubit.state.errorMessage, S.tryAgainLater);
    });

    test('it loads the island and forgets one row on request', () async {
      final store = _FakeStore(
        memoryEnabled: true,
        items: [
          _memory(
            id: 'm-1',
            kind: AssistantMemoryKind.preference,
            key: 'prefers:لاتيه',
            value: 'انا بحب اللاتيه',
          ),
          _memory(
            id: 'm-2',
            kind: AssistantMemoryKind.fact,
            key: 'health:allergy',
          ),
        ],
      );
      final cubit = AssistantMemoryCubit(store: store);
      addTearDown(cubit.close);

      await cubit.load();
      expect(cubit.state.memories, hasLength(2));

      await cubit.forget(store.items.first);
      expect(cubit.state.memories, hasLength(1));
      expect(cubit.state.memories.single.key, 'health:allergy');
    });

    test(
      'a failed forget keeps the row and exposes a safe retry message',
      () async {
        final item = _memory(
          id: 'm-1',
          kind: AssistantMemoryKind.fact,
          key: 'name:first',
          value: 'Ahmed',
        );
        final store = _FakeStore(
          memoryEnabled: true,
          items: [item],
          forgetError: StateError('private backend detail'),
        );
        final cubit = AssistantMemoryCubit(store: store);
        addTearDown(cubit.close);
        await cubit.load();

        await cubit.forget(item);

        expect(cubit.state.memories, [item]);
        expect(cubit.state.errorMessage, S.tryAgainLater);
        expect(
          cubit.state.errorMessage,
          isNot(contains('private backend detail')),
        );
      },
    );

    test('a failed erase does not claim the memory was deleted', () async {
      final item = _memory(
        id: 'm-1',
        kind: AssistantMemoryKind.fact,
        key: 'name:first',
        value: 'Ahmed',
      );
      final store = _FakeStore(
        memoryEnabled: true,
        items: [item],
        eraseError: StateError('private backend detail'),
      );
      final cubit = AssistantMemoryCubit(store: store);
      addTearDown(cubit.close);
      await cubit.load();

      await cubit.eraseAll();

      expect(cubit.state.memories, [item]);
      expect(cubit.state.erased, isFalse);
      expect(cubit.state.errorMessage, S.tryAgainLater);
    });

    test('turning memory off keeps data visible if erasure fails', () async {
      final item = _memory(
        id: 'm-1',
        kind: AssistantMemoryKind.fact,
        key: 'name:first',
        value: 'Ahmed',
      );
      final store = _FakeStore(
        memoryEnabled: true,
        items: [item],
        eraseError: StateError('private backend detail'),
      );
      final cubit = AssistantMemoryCubit(store: store);
      addTearDown(cubit.close);
      await cubit.load();

      await cubit.setMemoryEnabled(false);

      expect(cubit.state.consent.memoryEnabled, isFalse);
      expect(cubit.state.memories, [item]);
      expect(cubit.state.errorMessage, S.tryAgainLater);
    });

    test('a failed consent write preserves the confirmed choice', () async {
      final store = _FakeStore(
        memoryEnabled: true,
        setConsentError: StateError('private backend detail'),
      );
      final cubit = AssistantMemoryCubit(store: store);
      addTearDown(cubit.close);
      await cubit.load();

      await cubit.setMemoryEnabled(false);

      expect(cubit.state.consent.memoryEnabled, isTrue);
      expect(cubit.state.errorMessage, S.tryAgainLater);
    });

    test('turning memory off from the review screen deletes it', () async {
      final store = _FakeStore(
        memoryEnabled: true,
        items: [
          _memory(
            id: 'm-1',
            kind: AssistantMemoryKind.fact,
            key: 'name:first',
            value: 'احمد',
          ),
        ],
      );
      final cubit = AssistantMemoryCubit(store: store);
      addTearDown(cubit.close);
      await cubit.load();

      await cubit.setMemoryEnabled(false);

      expect(store.eraseCount, 1);
      expect(cubit.state.memories, isEmpty);
      expect(cubit.state.consent.memoryEnabled, isFalse);
    });

    test(
      'concurrent consent changes keep database operations in tap order',
      () async {
        final store = _SequencedConsentStore(
          memoryEnabled: true,
          items: [
            _memory(
              id: 'm-1',
              kind: AssistantMemoryKind.fact,
              key: 'name:first',
              value: 'Ahmed',
            ),
          ],
        );
        final cubit = AssistantMemoryCubit(store: store);
        addTearDown(cubit.close);
        await cubit.load();

        final disable = cubit.setMemoryEnabled(false);
        await store.firstConsentStarted.future;
        final enable = cubit.setMemoryEnabled(true);
        await Future<void>.delayed(Duration.zero);
        expect(store.setConsentCount, 1);

        store.consentGates[0].complete();
        await store.eraseStarted.future;
        expect(store.setConsentCount, 1);
        store.eraseGate.complete();

        await store.secondConsentStarted.future;
        store.consentGates[1].complete();
        await Future.wait([disable, enable]);

        expect(store.eraseCount, 1);
        expect(store.memoryEnabled, isTrue);
        expect(cubit.state.consent.memoryEnabled, isTrue);
      },
    );

    test('a signed-out device has no island to show', () async {
      final cubit = AssistantMemoryCubit(store: _FakeStore(), signedIn: false);
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.signedIn, isFalse);
    });

    test(
      'a late account A memory load cannot replace account B memory',
      () async {
        final changes = StreamController<String?>.broadcast(sync: true);
        addTearDown(changes.close);
        final accountB = _memory(
          id: 'b-memory',
          kind: AssistantMemoryKind.fact,
          key: 'coffee:preference',
          value: 'B only memory',
        );
        final store = _DelayedFirstConsentStore(accountB);
        String? currentUserId = 'customer-a';
        final cubit = AssistantMemoryCubit(
          store: store,
          currentUserId: () => currentUserId,
          userIdChanges: changes.stream,
        );
        addTearDown(cubit.close);
        cubit.start();
        await store.firstConsentStarted.future;

        currentUserId = 'customer-b';
        changes.add(currentUserId);
        await store.accountBLoaded.future;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(cubit.state.memories.single.value, 'B only memory');

        store.firstConsentGate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(cubit.state.memories.single.value, 'B only memory');
      },
    );

    test(
      'a consent response after logout cannot continue into erase',
      () async {
        final changes = StreamController<String?>.broadcast(sync: true);
        addTearDown(changes.close);
        final store = _DelayedMutationStore();
        String? currentUserId = 'customer-a';
        final cubit = AssistantMemoryCubit(
          store: store,
          currentUserId: () => currentUserId,
          userIdChanges: changes.stream,
        );
        addTearDown(cubit.close);
        cubit.start();
        await store.initialConsentLoaded.future;

        final disabling = cubit.setMemoryEnabled(false);
        await store.mutationStarted.future;
        currentUserId = null;
        changes.add(null);
        expect(cubit.state.signedIn, isFalse);
        expect(cubit.state.memories, isEmpty);

        store.mutationGate.complete();
        await disabling;
        expect(store.eraseCount, 0);
        expect(cubit.state.signedIn, isFalse);
        expect(cubit.state.memories, isEmpty);
      },
    );
  });
}

class _SequencedConsentStore extends _FakeStore {
  _SequencedConsentStore({required super.memoryEnabled, super.items})
    : consentGates = [Completer<void>(), Completer<void>()];

  final List<Completer<void>> consentGates;
  final Completer<void> eraseGate = Completer<void>();
  final Completer<void> firstConsentStarted = Completer<void>();
  final Completer<void> secondConsentStarted = Completer<void>();
  final Completer<void> eraseStarted = Completer<void>();

  @override
  Future<void> setConsent({
    required bool memory,
    bool webSearch = false,
  }) async {
    final index = setConsentCount++;
    if (index == 0) firstConsentStarted.complete();
    if (index == 1) secondConsentStarted.complete();
    await consentGates[index].future;
    memoryEnabled = memory;
    webSearchEnabled = webSearch;
  }

  @override
  Future<void> erase() async {
    eraseCount++;
    eraseStarted.complete();
    await eraseGate.future;
    items = [];
  }
}

class _DelayedFirstConsentStore extends _FakeStore {
  _DelayedFirstConsentStore(this.accountBMemory) : super(memoryEnabled: true);

  final AssistantMemoryItem accountBMemory;
  final Completer<void> firstConsentStarted = Completer<void>();
  final Completer<void> firstConsentGate = Completer<void>();
  final Completer<void> accountBLoaded = Completer<void>();
  int _consentCalls = 0;

  @override
  Future<AssistantMemoryConsent> consent() async {
    if (_consentCalls++ == 0) {
      firstConsentStarted.complete();
      await firstConsentGate.future;
    }
    return const AssistantMemoryConsent(memoryEnabled: true, version: 'v1');
  }

  @override
  Future<List<AssistantMemoryItem>> recall({
    String query = '',
    int limit = 12,
  }) async {
    accountBLoaded.complete();
    return [accountBMemory];
  }
}

class _DelayedMutationStore extends _FakeStore {
  _DelayedMutationStore() : super(memoryEnabled: true);

  final Completer<void> initialConsentLoaded = Completer<void>();
  final Completer<void> mutationStarted = Completer<void>();
  final Completer<void> mutationGate = Completer<void>();
  int _consentChanges = 0;

  @override
  Future<AssistantMemoryConsent> consent() async {
    initialConsentLoaded.complete();
    return const AssistantMemoryConsent(memoryEnabled: true, version: 'v1');
  }

  @override
  Future<void> setConsent({
    required bool memory,
    bool webSearch = false,
  }) async {
    if (_consentChanges++ == 0) {
      mutationStarted.complete();
      await mutationGate.future;
    }
    await super.setConsent(memory: memory, webSearch: webSearch);
  }
}
