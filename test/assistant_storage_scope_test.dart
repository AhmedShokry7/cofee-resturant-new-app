import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/features/assistant/data/assistant_conversation_log.dart';
import 'package:new_coffee/features/assistant/data/assistant_conversations.dart';
import 'package:new_coffee/features/assistant/data/assistant_improvement_log.dart';
import 'package:new_coffee/features/assistant/data/assistant_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_learned_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_memory.dart';
import 'package:new_coffee/features/assistant/data/assistant_storage_scope.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('rejected near-match lesson is removed only for its owner', () async {
    final accountA = AssistantStorageScope.user('user-a');
    final accountB = AssistantStorageScope.user('user-b');
    final lessonsA = AssistantLearnedIntents.scoped(accountA);
    final lessonsB = AssistantLearnedIntents.scoped(accountB);
    await lessonsA.record(
      'recommend a cold drink',
      AssistantIntent.suggestDrink,
    );
    await lessonsB.record(
      'recommend a cold drink',
      AssistantIntent.suggestDrink,
    );

    expect(
      lessonsA.lookup('recommend a cold drnk'),
      AssistantIntent.suggestDrink,
    );
    await lessonsA.forget('recommend a cold drnk');

    expect(
      (await AssistantLearnedIntents.load(scope: accountA))
          .lookup('recommend a cold drink'),
      isNull,
    );
    expect(
      (await AssistantLearnedIntents.load(scope: accountB))
          .lookup('recommend a cold drink'),
      AssistantIntent.suggestDrink,
    );
  });

  test(
    'UID namespaces keep profiles, logs, lessons, and chat history apart',
    () async {
      final accountA = AssistantStorageScope.user('user-a');
      final accountB = AssistantStorageScope.user('user-b');

      final memoryA = AssistantMemory(scope: accountA);
      memoryA.recordCategory('hot-coffee');
      await memoryA.save();
      expect(
        (await AssistantMemory.load(scope: accountB)).topCategory(),
        isNull,
      );
      expect(
        (await AssistantMemory.load(scope: accountA)).topCategory(),
        'hot-coffee',
      );

      final logA = ConversationLog.scoped(accountA);
      await logA.logUser('private question from A');
      expect((await ConversationLog.load(scope: accountB)).messages, isEmpty);
      expect(
        (await ConversationLog.load(scope: accountA)).userMessages.single.text,
        'private question from A',
      );

      final learnedA = AssistantLearnedIntents.scoped(accountA);
      await learnedA.record('hello from account a', AssistantIntent.greeting);
      expect(
        (await AssistantLearnedIntents.load(scope: accountB)).isEmpty,
        isTrue,
      );
      expect(
        (await AssistantLearnedIntents.load(scope: accountA))
            .lookup('hello from account a'),
        AssistantIntent.greeting,
      );

      final issueLogA = AssistantImprovementLog.scoped(accountA);
      await issueLogA.recordUnknown('private unknown question');
      expect(
        (await AssistantImprovementLog.load(scope: accountB)).entries,
        isEmpty,
      );
      expect(
        (await AssistantImprovementLog.load(scope: accountA)).entries,
        hasLength(1),
      );

      final chat = AssistantConversation(
        id: 'chat-a',
        title: 'private chat',
        updatedAt: DateTime.utc(2026),
        messages: const [
          ChatMessage(
            id: 'question-a',
            role: MessageRole.user,
            text: 'private chat question',
          ),
        ],
      );
      await AssistantConversations.scoped(accountA).save(chat);
      expect((await AssistantConversations.load(scope: accountB)).all, isEmpty);
      expect(
        (await AssistantConversations.load(scope: accountA)).all,
        hasLength(1),
      );
    },
  );

  test(
    'guest storage is separate and legacy unscoped values are ignored',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'assistant_memory_v1':
            '{"totalChats":99,"categoryScores":{"private":5}}',
      });
      const guest = AssistantStorageScope.guest();
      final account = AssistantStorageScope.user('first-login');

      final legacyLoadedForUser = await AssistantMemory.load(scope: account);
      expect(legacyLoadedForUser.totalChats, 0);
      expect(legacyLoadedForUser.categoryScores, isEmpty);
      final legacyLoadedForGuest = await AssistantMemory.load(scope: guest);
      expect(legacyLoadedForGuest.totalChats, 0);

      final guestMemory = AssistantMemory(scope: guest);
      guestMemory.recordCategory('guest-choice');
      await guestMemory.save();
      expect(
        (await AssistantMemory.load(scope: account)).topCategory(),
        isNull,
      );
      expect(
        (await AssistantMemory.load(scope: guest)).topCategory(),
        'guest-choice',
      );
    },
  );
}
