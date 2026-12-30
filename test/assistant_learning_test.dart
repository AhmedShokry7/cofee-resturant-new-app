// The assistant's contract with the language model.
//
// Two things matter here: the question is sent in the form the memory is keyed
// by, and a question whose answer goes stale is never learned.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/assistant/data/assistant_conversation_log.dart';
import 'package:new_coffee/features/assistant/data/assistant_conversations.dart';
import 'package:new_coffee/features/assistant/data/assistant_engine.dart';
import 'package:new_coffee/features/assistant/data/assistant_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_learned_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_memory.dart';
import 'package:new_coffee/features/assistant/data/assistant_storage_scope.dart';
import 'package:new_coffee/features/assistant/data/assistant_retrieval.dart';
import 'package:new_coffee/features/assistant/data/assistant_server_memory.dart';
import 'package:new_coffee/features/assistant/data/llm/llm_client.dart';
import 'package:new_coffee/features/assistant/data/llm/supabase_llm_client.dart';
import 'package:new_coffee/features/assistant/data/llm/llm_reply_sanitizer.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';
import 'package:new_coffee/features/assistant/presentation/manager/assistant/assistant_cubit.dart';

import 'support/mock_product_repository.dart';

import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';

/// Records what the cubit asked the model.
class _RecordingLlmClient implements LlmClient, CustomerAgentTaskClient {
  final List<({bool learn, bool personal, String query})> calls = [];
  final List<String?> conversationIds = [];
  String? serverTaskState;
  String? serverTaskResult;
  Completer<LlmReply?>? gate;
  String lastPromptContext = '';
  LlmReply? reply;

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
    calls.add((learn: learn, personal: personal, query: query));
    conversationIds.add(conversationId);
    lastPromptContext = [
      system,
      for (final message in history) message['content'] ?? '',
    ].join('\n');
    final pending = gate;
    if (pending != null) return pending.future;
    return reply ?? const LlmReply(text: 'رد الموديل', provider: 'groq');
  }

  @override
  Future<bool> cancelCustomerAgentTask(String taskId) async => false;

  @override
  Future<CustomerAgentTaskSnapshot?> getCustomerAgentTaskState(
    String taskId,
  ) async => serverTaskState == null
      ? null
      : CustomerAgentTaskSnapshot(
          state: serverTaskState!,
          resultText: serverTaskResult,
        );
}

class _ThrowingLlmClient implements LlmClient {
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
  }) async => throw StateError('provider failed');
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

class _RecordingMemoryStore extends NoAssistantMemoryStore {
  bool memoryEnabled = true;
  final List<({String role, String text})> logged = [];
  int rememberedCount = 0;

  @override
  Future<void> setConsent({
    required bool memory,
    bool webSearch = false,
  }) async {
    memoryEnabled = memory;
  }

  @override
  Future<void> erase() async {
    logged.clear();
    rememberedCount = 0;
  }

  @override
  Future<AssistantMemoryConsent> consent() async => AssistantMemoryConsent(
    memoryEnabled: memoryEnabled,
    version: memoryEnabled ? 'v1' : '',
  );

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
      conversationId: conversationId ?? '123e4567-e89b-42d3-a456-426614174001',
      messageId: 'message-${logged.length}',
    );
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
    rememberedCount++;
    return 'memory-$rememberedCount';
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocale.instance.debugSet(AppLanguage.arabic);
  });

  test(
    'stores the server transcript id on the customer conversation',
    () async {
      final llm = _RecordingLlmClient();
      final memoryStore = _RecordingMemoryStore();
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        memoryStore: memoryStore,
        llmClient: llm,
      );
      addTearDown(cubit.close);
      await cubit.start();
      await cubit.sendMessage('A private conversation marker 731');
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final firstChat = cubit.state.activeChatId!;
      expect(llm.conversationIds, [null]);
      expect(memoryStore.logged, isNotEmpty);
      expect(
        (await AssistantConversations.load())
            .byId(firstChat)
            ?.serverConversationId,
        '123e4567-e89b-42d3-a456-426614174001',
      );
    },
  );

  test(
    'refreshes a saved task state from its owner-scoped server row',
    () async {
      const taskId = '123e4567-e89b-42d3-a456-426614174001';
      final chats = AssistantConversations();
      await chats.save(
        AssistantConversation(
          id: 'saved-task-chat',
          title: 'Saved task',
          updatedAt: DateTime(2026, 12, 29),
          messages: [
            ChatMessage(
              id: 'saved-user',
              role: MessageRole.user,
              text: 'Find a current drink',
            ),
            ChatMessage(
              id: 'saved-answer',
              role: MessageRole.assistant,
              text: 'I am checking the menu.',
            ),
          ],
          serverConversationId: '123e4567-e89b-42d3-a456-426614174002',
          agentTaskId: taskId,
          agentTaskState: 'running',
        ),
      );
      final llm = _RecordingLlmClient()
        ..serverTaskState = 'completed'
        ..serverTaskResult = 'The current menu is verified.';
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        llmClient: llm,
      );
      addTearDown(cubit.close);
      await cubit.start();
      await cubit.openChat('saved-task-chat');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cubit.state.agentTaskState, 'completed');
      expect(cubit.state.messages.last.text, 'The current menu is verified.');
      expect(
        (await AssistantConversations.load())
            .byId('saved-task-chat')
            ?.agentTaskState,
        'completed',
      );
      expect(
        (await AssistantConversations.load())
            .byId('saved-task-chat')
            ?.messages
            .last
            .text,
        'The current menu is verified.',
      );
      await cubit.refreshAgentTask();
      expect(
        cubit.state.messages
            .where((message) => message.text == 'The current menu is verified.')
            .length,
        1,
      );
    },
  );

  test(
    'memory opt-out fences an in-flight task reply and clears server links',
    () async {
      final gate = Completer<LlmReply?>();
      final llm = _RecordingLlmClient()..gate = gate;
      final memoryStore = _RecordingMemoryStore();
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        memoryStore: memoryStore,
        llmClient: llm,
      );
      addTearDown(cubit.close);
      await cubit.start();
      final send = cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(llm.calls, isNotEmpty);
      await cubit.setMemoryConsent(enabled: false);
      gate.complete(
        const LlmReply(
          text: 'Task resumed',
          topic: 'customer_agent',
          provider: 'fixture',
          taskId: '123e4567-e89b-42d3-a456-426614174001',
          taskState: 'running',
        ),
      );
      await send;
      expect(cubit.state.consent.memoryEnabled, isFalse);
      expect(cubit.state.agentTaskId, isNull);
      expect(cubit.state.typing, isFalse);
      final chat = (await AssistantConversations.load()).all.single;
      expect(chat.serverConversationId, isNull);
      expect(chat.agentTaskId, isNull);
      expect(memoryStore.logged, isEmpty);
    },
  );

  test('negative feedback retracts the local learned interpretation', () async {
    const question = 'recommend a cold drink';
    final lessons = AssistantLearnedIntents.scoped(
      const AssistantStorageScope.guest(),
    );
    await lessons.record(question, AssistantIntent.suggestDrink);
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      llmClient: _RecordingLlmClient(),
    );
    addTearDown(cubit.close);
    await cubit.start();
    await cubit.sendMessage(question);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final reply = cubit.state.messages.last;
    expect(reply.role, MessageRole.assistant);

    await cubit.giveFeedback(reply.id, false);

    expect((await AssistantLearnedIntents.load()).lookup(question), isNull);
  });

  test(
    'an explicit correction teaches a clear read-only local intent',
    () async {
      final lessons = AssistantLearnedIntents.scoped(
        const AssistantStorageScope.guest(),
      );

      expect(
        await lessons.learnCorrection(
          'qvx original wording from a held out case',
          'I meant recommend a cold drink',
        ),
        isTrue,
      );
      expect(
        lessons.lookup('qvx original wording from a held out case'),
        AssistantIntent.suggestDrink,
      );
      expect(
        lessons.lookup('qvx original wording from a held out caxe'),
        AssistantIntent.suggestDrink,
        reason: 'a clear correction should also survive a small typo',
      );
    },
  );

  test(
    'correction learning rejects ambiguous and business-write intents',
    () async {
      final lessons = AssistantLearnedIntents.scoped(
        const AssistantStorageScope.guest(),
      );

      expect(
        await lessons.learnCorrection(
          'held out ambiguous wording 815',
          'I meant something else',
        ),
        isFalse,
      );
      expect(
        await lessons.learnCorrection(
          'held out action wording 816',
          'Please place an order for an iced latte',
        ),
        isFalse,
      );
      expect(lessons.lookup('held out ambiguous wording 815'), isNull);
      expect(lessons.lookup('held out action wording 816'), isNull);
    },
  );

  test('a correction is learned on device only with memory consent', () async {
    final memoryStore = _RecordingMemoryStore()..memoryEnabled = true;
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      memoryStore: memoryStore,
    );
    addTearDown(cubit.close);
    await cubit.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    const question = 'qvx locally corrected phrase 731';
    await cubit.sendMessage(question);
    final reply = cubit.state.messages.last;
    await cubit.giveFeedback(
      reply.id,
      false,
      correction: 'I meant recommend a cold drink',
    );

    expect(
      (await AssistantLearnedIntents.load()).lookup(question),
      AssistantIntent.suggestDrink,
    );
  });

  test(
    'a correction is not stored locally when memory consent is off',
    () async {
      final memoryStore = _RecordingMemoryStore()..memoryEnabled = false;
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        memoryStore: memoryStore,
      );
      addTearDown(cubit.close);
      await cubit.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      const question = 'qvx correction without consent 732';
      await cubit.sendMessage(question);
      final reply = cubit.state.messages.last;
      await cubit.giveFeedback(
        reply.id,
        false,
        correction: 'I meant recommend a cold drink',
      );

      expect((await AssistantLearnedIntents.load()).lookup(question), isNull);
    },
  );

  test(
    'repeated successful lessons refresh recency before bounded eviction',
    () async {
      const scope = AssistantStorageScope.guest();
      final lessons = AssistantLearnedIntents.scoped(scope);
      for (var index = 0; index < 300; index++) {
        await lessons.record(
          'learned sample phrase $index coffee context',
          AssistantIntent.suggestDrink,
        );
      }
      await lessons.record(
        'learned sample phrase 0 coffee context',
        AssistantIntent.suggestDrink,
      );

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(scope.keyFor('assistant_learned_intents_v1'));
      expect(raw, isNotNull);
      final beforeEviction = (jsonDecode(raw!) as Map<String, dynamic>).keys;
      expect(beforeEviction.last, 'learned sample phrase 0 coffee context');

      await lessons.record(
        'learned sample phrase 300 coffee context',
        AssistantIntent.suggestDrink,
      );
      final afterRaw = prefs.getString(
        scope.keyFor('assistant_learned_intents_v1'),
      );
      final afterEviction =
          (jsonDecode(afterRaw!) as Map<String, dynamic>).keys;

      expect(afterEviction, hasLength(300));
      expect(afterEviction, contains('learned sample phrase 0 coffee context'));
      expect(
        afterEviction,
        isNot(contains('learned sample phrase 1 coffee context')),
      );
    },
  );

  test('near-duplicate learned interpretations prefer and retract the selected correction', () async {
    final lessons = AssistantLearnedIntents.scoped(
      const AssistantStorageScope.guest(),
    );
    await lessons.record(
      'please route to suggestion',
      AssistantIntent.suggestDrink,
    );
    await lessons.record(
      'please route to suggestiom',
      AssistantIntent.orderStatus,
    );

    expect(
      lessons.lookup('please route to suggestioa'),
      AssistantIntent.orderStatus,
    );
    await lessons.forget('please route to suggestioa');
    expect(
      lessons.lookup('please route to suggestioa'),
      AssistantIntent.suggestDrink,
    );
  });

  test(
    'learned intents expire after six months without confirmation',
    () async {
      const scope = AssistantStorageScope.guest();
      var now = DateTime.utc(2026, 1, 1);
      final lessons = AssistantLearnedIntents.withClock(
        scope,
        clock: () => now,
      );
      await lessons.record(
        'i always order an iced latte',
        AssistantIntent.suggestDrink,
      );

      now = now.add(const Duration(days: 180));
      expect(
        lessons.lookup('i always order an iced latte'),
        AssistantIntent.suggestDrink,
      );
      now = now.add(const Duration(days: 1));
      expect(lessons.lookup('i always order an iced latte'), isNull);

      final restored = await AssistantLearnedIntents.load(
        scope: scope,
        clock: () => now,
      );
      expect(restored.isEmpty, isTrue);
    },
  );

  test(
    'legacy learned intents migrate with a confirmation timestamp',
    () async {
      const scope = AssistantStorageScope.guest();
      final now = DateTime.utc(2026, 2, 1);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        scope.keyFor('assistant_learned_intents_v1'),
        jsonEncode({'i prefer iced latte': AssistantIntent.suggestDrink.name}),
      );

      final restored = await AssistantLearnedIntents.load(
        scope: scope,
        clock: () => now,
      );

      expect(
        restored.lookup('i prefer iced latte'),
        AssistantIntent.suggestDrink,
      );
      final migrated = jsonDecode(
        prefs.getString(scope.keyFor('assistant_learned_intents_v1'))!,
      ) as Map<String, dynamic>;
      expect(migrated['i prefer iced latte'], {
        'intent': AssistantIntent.suggestDrink.name,
        'lastConfirmedAt': now.toIso8601String(),
      });
    },
  );

  test('customer agent source IDs select current catalogue cards', () async {
    final llm = _RecordingLlmClient()
      ..reply = const LlmReply(
        text: 'Iced Latte is an option.',
        topic: 'customer_agent',
        provider: 'fixture',
        sources: [
          RetrievedSource(
            sourceType: 'product',
            sourceId: '6',
            title: 'Iced Latte',
            body: 'Available',
            score: 0.8,
          ),
        ],
      );
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      llmClient: llm,
    );
    addTearDown(cubit.close);
    await cubit.start();
    await cubit.sendMessage('recommend a cold drink');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(cubit.state.products.first.id, '6');
    final memory = await AssistantMemory.load();
    expect(memory.lastSuggestedIds, ['6']);

    expect(detectIntent('اول واحد'), AssistantIntent.selectOrdinal);
    await cubit.sendMessage('اول واحد');
    expect(
      cubit.state.messages.last.sourceId,
      'suggest-select',
      reason: cubit.state.messages.last.text,
    );
    expect(cubit.state.products.single.id, '6');

    await cubit.sendMessage('ضيفه للسلة');
    expect(cubit.state.messages.last.sourceId, 'order-confirm');
    expect(cubit.state.messages.last.text, contains('Iced Latte'));
  });

  Future<({AssistantCubit cubit, _RecordingLlmClient llm})> open() async {
    final llm = _RecordingLlmClient();
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      llmClient: llm,
    );
    addTearDown(cubit.close);
    await cubit.start();
    return (cubit: cubit, llm: llm);
  }

  test(
    'the client sends the raw question and leaves shared keys to the server',
    () async {
      final opened = await open();

      await opened.cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      // The model is only asked when the local engine cannot answer.
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(opened.llm.calls, isNotEmpty);
      final call = opened.llm.calls.last;
      expect(call.query, 'ايه رأيك في طقس اليوم؟');
      expect(call.personal, isFalse);
    },
  );

  test(
    'a general question does not send order or cart state to the model',
    () async {
      final opened = await open();

      await opened.cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(opened.llm.calls, isNotEmpty);
      expect(opened.llm.lastPromptContext, isNot(contains('Orders:')));
      expect(opened.llm.lastPromptContext, isNot(contains('Cart:')));
    },
  );

  test('a personal name in the greeting is not sent with an unrelated model question', () async {
    final llm = _RecordingLlmClient();
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      llmClient: llm,
    );
    addTearDown(cubit.close);
    await cubit.start(firstName: 'PrivateCustomerName731');

    await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(llm.calls, isNotEmpty);
    expect(llm.lastPromptContext, isNot(contains('PrivateCustomerName731')));
  });

  test('an order question from an earlier turn is not sent with a general question', () async {
    final opened = await open();

    await opened.cubit.sendMessage('فين طلبي؟');
    await opened.cubit.sendMessage('ايه رأيك في طقس اليوم؟');
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(opened.llm.calls, isNotEmpty);
    expect(opened.llm.lastPromptContext, isNot(contains('فين طلبي؟')));
  });

  test(
    'cart contents from an earlier turn are not sent with a general question',
    () async {
      final opened = await open();

      await opened.cubit.sendMessage(
        'ايه في السلة؟',
        cartProductIds: const {'1'},
      );
      await opened.cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(opened.llm.calls, isNotEmpty);
      expect(opened.llm.lastPromptContext, isNot(contains('ايه في السلة؟')));
      expect(opened.llm.lastPromptContext, isNot(contains('Cart:')));
      expect(opened.llm.lastPromptContext, isNot(contains('Espresso.')));
    },
  );

  test(
    'long mixed conversations send no prior personal or order text',
    () async {
      final llm = _RecordingLlmClient();
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        llmClient: llm,
      );
      addTearDown(cubit.close);
      await cubit.start(firstName: 'LongThreadPrivateName821');

      await cubit.sendMessage('فين طلبي ORDER-THREAD-PRIVATE؟');
      for (var index = 0; index < 14; index++) {
        await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(llm.calls, isNotEmpty);
      expect(
        llm.lastPromptContext,
        isNot(contains('LongThreadPrivateName821')),
      );
      expect(llm.lastPromptContext, isNot(contains('ORDER-THREAD-PRIVATE')));
      expect(llm.lastPromptContext, isNot(contains('فين طلبي')));
    },
  );

  test('a user turn interrupted by an account change is not logged in the new scope', () async {
    final accountChanges = StreamController<String?>.broadcast(sync: true);
    addTearDown(accountChanges.close);
    var currentUserId = 'customer-a';
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      currentUserId: () => currentUserId,
      userIdChanges: accountChanges.stream,
    );
    addTearDown(cubit.close);
    await cubit.start();

    final oldTurn = cubit.sendMessage('private account A phrase 731');
    currentUserId = 'customer-b';
    accountChanges.add(currentUserId);
    await oldTurn;
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final accountBLog = await ConversationLog.load(
      scope: AssistantStorageScope.user('customer-b'),
    );
    expect(
      accountBLog.userMessages.map((message) => message.text),
      isNot(contains('private account A phrase 731')),
    );
  });

  test(
    'a late model reply after logout cannot write local or server history',
    () async {
      final accountChanges = StreamController<String?>.broadcast(sync: true);
      addTearDown(accountChanges.close);
      final llm = _RecordingLlmClient()..gate = Completer<LlmReply?>();
      final store = _RecordingMemoryStore();
      String? currentUserId = 'customer-a';
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        llmClient: llm,
        memoryStore: store,
        currentUserId: () => currentUserId,
        userIdChanges: accountChanges.stream,
      );
      addTearDown(cubit.close);
      await cubit.start();

      final oldTurn = cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      for (var attempt = 0; attempt < 30 && llm.calls.isEmpty; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(llm.calls, isNotEmpty);

      currentUserId = null;
      accountChanges.add(null);
      llm.gate!.complete(
        const LlmReply(text: 'late customer A reply 731', provider: 'test'),
      );
      await oldTurn;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final accountALog = await ConversationLog.load(
        scope: AssistantStorageScope.user('customer-a'),
      );
      final guestLog = await ConversationLog.load();
      expect(
        accountALog.messages.map((message) => message.text),
        isNot(contains('late customer A reply 731')),
      );
      expect(
        guestLog.messages.map((message) => message.text),
        isNot(contains('ايه رأيك في طقس اليوم؟')),
      );
      expect(store.logged, isEmpty);
      expect(store.rememberedCount, 0);
    },
  );

  test(
    'A to B to A invalidates the first A turn even after returning to A',
    () async {
      final accountChanges = StreamController<String?>.broadcast(sync: true);
      addTearDown(accountChanges.close);
      final llm = _RecordingLlmClient()..gate = Completer<LlmReply?>();
      String? currentUserId = 'customer-a';
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        llmClient: llm,
        currentUserId: () => currentUserId,
        userIdChanges: accountChanges.stream,
      );
      addTearDown(cubit.close);
      await cubit.start();

      final oldTurn = cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      for (var attempt = 0; attempt < 30 && llm.calls.isEmpty; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(llm.calls, isNotEmpty);
      currentUserId = 'customer-b';
      accountChanges.add(currentUserId);
      currentUserId = 'customer-a';
      accountChanges.add(currentUserId);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      llm.gate!.complete(
        const LlmReply(text: 'reply from the retired A turn', provider: 'test'),
      );
      await oldTurn;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(
        cubit.state.messages.map((message) => message.text),
        isNot(contains('reply from the retired A turn')),
      );
      final accountALog = await ConversationLog.load(
        scope: AssistantStorageScope.user('customer-a'),
      );
      final accountBLog = await ConversationLog.load(
        scope: AssistantStorageScope.user('customer-b'),
      );
      expect(
        [
          ...accountALog.messages,
          ...accountBLog.messages,
        ].map((message) => message.text),
        isNot(contains('reply from the retired A turn')),
      );
    },
  );

  test(
    'simultaneous account cubits write only to their own storage scope',
    () async {
      final accountA = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        currentUserId: () => 'customer-a',
        llmClient: _RecordingLlmClient(),
      );
      final accountB = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        currentUserId: () => 'customer-b',
        llmClient: _RecordingLlmClient(),
      );
      addTearDown(accountA.close);
      addTearDown(accountB.close);
      await Future.wait([accountA.start(), accountB.start()]);

      await Future.wait([
        accountA.sendMessage('A private conversation marker 731'),
        accountB.sendMessage('B private conversation marker 942'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final accountALog = await ConversationLog.load(
        scope: AssistantStorageScope.user('customer-a'),
      );
      final accountBLog = await ConversationLog.load(
        scope: AssistantStorageScope.user('customer-b'),
      );
      final aText = accountALog.messages
          .map((message) => message.text)
          .join('\n');
      final bText = accountBLog.messages
          .map((message) => message.text)
          .join('\n');
      expect(aText, contains('A private conversation marker 731'));
      expect(aText, isNot(contains('B private conversation marker 942')));
      expect(bText, contains('B private conversation marker 942'));
      expect(bText, isNot(contains('A private conversation marker 731')));
    },
  );

  test('the actual Edge request omits prior name and order text', () async {
    Map<String, dynamic>? edgeBody;
    final client = SupabaseLlmClient(
      functionInvoker: (functionName, body) async {
        expect(functionName, 'ai-assistant');
        edgeBody = body;
        return (
          status: 200,
          data: <String, dynamic>{
            'text': 'A general coffee answer.',
            'provider': 'test',
          },
        );
      },
    );
    final cubit = AssistantCubit(
      catalog: const MockProductRepository(),
      orders: _NoOrders(),
      llmClient: client,
    );
    addTearDown(cubit.close);
    await cubit.start(firstName: 'PrivateCustomerName731');

    await cubit.sendMessage('فين طلبي ORDER-A-PRIVATE؟');
    await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(edgeBody, isNotNull);
    final wireMessages = (edgeBody!['messages'] as List)
        .cast<Map<String, dynamic>>();
    final wireText = wireMessages
        .map((message) => message['content'])
        .join('\n');
    expect(wireText, isNot(contains('PrivateCustomerName731')));
    expect(wireText, isNot(contains('ORDER-A-PRIVATE')));
    expect(wireText, isNot(contains('فين طلبي')));
  });

  test(
    'a question the customer already answered locally never reaches the model',
    () async {
      final opened = await open();

      await opened.cubit.sendMessage('كام سعر اللاتيه؟');
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(
        opened.llm.calls,
        isEmpty,
        reason: 'the local engine answered, so the model is not asked',
      );
    },
  );

  test('an answer about the customer own order is never learned', () async {
    expect(
      AssistantEngine.isPerishableQuestion('فين طلبي؟'),
      isTrue,
      reason: 'the answer is true for that customer and false for the next one',
    );
    expect(AssistantEngine.isPerishableQuestion('كام سعر اللاتيه؟'), isTrue);
    expect(
      AssistantEngine.isPerishableQuestion('ايه رأيك في طقس اليوم؟'),
      isFalse,
      reason: 'a general question is worth remembering',
    );
  });

  test(
    'switching accounts clears old chats and drops an in-flight reply',
    () async {
      final scopeA = AssistantStorageScope.user('customer-a');
      final oldConversation = AssistantConversation(
        id: 'old-a',
        title: 'Private account A question',
        updatedAt: DateTime.utc(2026),
        messages: const [
          ChatMessage(
            id: 'old-user',
            role: MessageRole.user,
            text: 'my old order',
          ),
        ],
      );
      await AssistantConversations.scoped(scopeA, [
        oldConversation,
      ]).save(oldConversation);

      final accountChanges = StreamController<String?>.broadcast();
      addTearDown(accountChanges.close);
      final llm = _RecordingLlmClient()..gate = Completer<LlmReply?>();
      var currentUserId = 'customer-a';
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        llmClient: llm,
        currentUserId: () => currentUserId,
        userIdChanges: accountChanges.stream,
      );
      addTearDown(cubit.close);
      await cubit.start(firstName: 'Account A');
      expect(cubit.state.chats.single.id, 'old-a');

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(llm.calls, isNotEmpty);

      currentUserId = 'customer-b';
      accountChanges.add(currentUserId);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cubit.state.chats, isEmpty);
      expect(
        cubit.state.messages.map((message) => message.text),
        isNot(contains('my old order')),
      );
      expect(
        cubit.state.messages.map((message) => message.text),
        isNot(contains('Account A')),
      );

      llm.gate!.complete(
        const LlmReply(text: 'stale reply from account A', provider: 'test'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        cubit.state.messages.map((message) => message.text),
        isNot(contains('stale reply from account A')),
      );
    },
  );

  test('the reply says where it came from', () {
    expect(const LlmReply(text: 'x', provider: 'memory').fromMemory, isTrue);
    expect(const LlmReply(text: 'x', provider: 'groq').fromMemory, isFalse);
  });

  test('the model reply loses its markdown', () {
    expect(sanitizeLlmReply('السعر **35 ريال**'), 'السعر 35 ريال');
  });

  test(
    'an unexpected model failure clears typing and uses the local reply',
    () async {
      final cubit = AssistantCubit(
        catalog: const MockProductRepository(),
        orders: _NoOrders(),
        llmClient: _ThrowingLlmClient(),
      );
      addTearDown(cubit.close);
      await cubit.start();

      await cubit.sendMessage('ايه رأيك في طقس اليوم؟');
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(cubit.state.typing, isFalse);
      expect(cubit.state.messages.last.role, MessageRole.assistant);
    },
  );
}
