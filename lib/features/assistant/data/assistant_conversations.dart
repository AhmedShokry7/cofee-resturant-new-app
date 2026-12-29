import 'dart:convert';

import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/features/assistant/data/model/chat_message.dart';
import 'package:new_coffee/features/assistant/data/assistant_storage_scope.dart';

/// One conversation the customer had with the assistant, kept on this device.
///
/// The messages are the point: someone coming back tomorrow wants the answer
/// they were given, with the sources it cited — not a summary of it.
class AssistantConversation {
  static final RegExp _serverConversationIdPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  const AssistantConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
    this.serverConversationId,
    this.agentTaskId,
    this.agentTaskState,
  });

  /// Arabic carries the same question in fewer glyphs, so a row of a Latin
  /// title would already be trailing off where an Arabic one still fits.
  static const int _titleArabicLength = 28;
  static const int _titleLatinLength = 42;

  static final RegExp _arabicRunes = RegExp(r'[؀-ۿ]');

  /// The customer's own first question, on one short line. A conversation with
  /// no question in it has no title, and is not a conversation yet.
  static String titleOf(List<ChatMessage> messages) {
    final index = messages.indexWhere(
      (message) => message.role == MessageRole.user,
    );
    if (index < 0) return '';
    final line = messages[index].text.replaceAll('\n', ' ').trim();
    if (line.isEmpty) return '';
    final limit = _arabicRunes.hasMatch(line)
        ? _titleArabicLength
        : _titleLatinLength;
    return line.length <= limit ? line : '${line.substring(0, limit)}…';
  }

  final String id;

  /// Derived from [messages] by [titleOf] and stored, so listing a month of
  /// chats never means re-reading every line of them.
  final String title;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  /// Server transcript id, separate from the device conversation key.
  /// Older local conversations may not have one.
  final String? serverConversationId;

  /// Latest durable Customer Agent checkpoint associated with this chat.
  final String? agentTaskId;
  final String? agentTaskState;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toIso8601String(),
    'messages': [for (final message in messages) message.toJson()],
    if (serverConversationId != null)
      'serverConversationId': serverConversationId,
    if (agentTaskId != null) 'agentTaskId': agentTaskId,
    if (agentTaskState != null) 'agentTaskState': agentTaskState,
  };

  /// Null for anything unreadable. Half a conversation shown as a whole one is
  /// worse than the customer finding it missing.
  static AssistantConversation? fromJson(dynamic value) {
    if (value is! Map) return null;
    final id = value['id']?.toString();
    if (id == null || id.isEmpty) return null;
    final rawMessages = value['messages'];
    final messages = rawMessages is List
        ? rawMessages
              .map(ChatMessage.fromJson)
              .whereType<ChatMessage>()
              .toList()
        : const <ChatMessage>[];
    if (messages.isEmpty) return null;
    final title = value['title']?.toString() ?? '';
    return AssistantConversation(
      id: id,
      title: title.isEmpty ? titleOf(messages) : title,
      updatedAt:
          DateTime.tryParse(value['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
      messages: messages,
      serverConversationId:
          value['serverConversationId'] is String &&
              _serverConversationIdPattern.hasMatch(
                value['serverConversationId'] as String,
              )
          ? value['serverConversationId'] as String
          : null,
      agentTaskId:
          value['agentTaskId'] is String &&
              _serverConversationIdPattern.hasMatch(
                value['agentTaskId'] as String,
              )
          ? value['agentTaskId'] as String
          : null,
      agentTaskState:
          const {
            'running',
            'stale',
            'completed',
            'partially_completed',
            'blocked',
            'cancelled',
          }.contains(value['agentTaskState'])
          ? value['agentTaskState'] as String
          : null,
    );
  }
}

/// The customer's own chat history: newest first, capped, on the device.
///
/// The history drawer lives in SharedPreferences, with a separate device
/// namespace for each signed-in account and the guest. When the customer has
/// enabled memory, the local row may also retain the server transcript id so
/// model context can resume from that same owned conversation. The drawer does
/// not depend on a server conversation-list endpoint.
///
/// It is not shared with another customer and it is not a brain: the prompt
/// history is built from the conversation open on screen, never from this list.
class AssistantConversations {
  AssistantConversations([List<AssistantConversation>? items])
    : this._(items, const AssistantStorageScope.guest());

  AssistantConversations.scoped(
    AssistantStorageScope scope, [
    List<AssistantConversation>? items,
  ]) : this._(items, scope);

  AssistantConversations._(List<AssistantConversation>? items, this.scope)
    : _items = items ?? [];

  static const _storageKey = 'assistant_conversations_v1';
  final AssistantStorageScope scope;

  /// Thirty chats is months of ordinary use. The list is an aid, not an archive:
  /// past that a row is noise, and all of them are read on every open.
  static const int maxChats = 30;

  /// The same ceiling the open chat keeps, so nothing is lost by being stored
  /// that was not already lost by being on screen.
  static const int maxMessagesPerChat = 100;

  final List<AssistantConversation> _items;
  Future<void> _writeTail = Future<void>.value();

  /// Newest first — the order the history drawer draws.
  List<AssistantConversation> get all => List.unmodifiable(_items);

  AssistantConversation? byId(String id) {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  static Future<AssistantConversations> load({
    AssistantStorageScope scope = const AssistantStorageScope.guest(),
  }) async {
    try {
      final raw = await SharedPref.getValue(key: scope.keyFor(_storageKey));
      if (raw == null || raw.isEmpty) {
        return AssistantConversations.scoped(scope);
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) return AssistantConversations.scoped(scope);
      return AssistantConversations.scoped(
        scope,
        decoded
            .map(AssistantConversation.fromJson)
            .whereType<AssistantConversation>()
            .toList(),
      );
    } catch (_) {
      return AssistantConversations.scoped(scope);
    }
  }

  Future<void> _persist() async {
    final value = jsonEncode(_items.map((item) => item.toJson()).toList());
    final previous = _writeTail;
    final write = () async {
      try {
        await previous;
        await SharedPref.setValue(key: scope.keyFor(_storageKey), value: value);
      } catch (_) {
        // Storage failure must not stop the chat. Every later write still
        // runs, so a remove that follows a save remains the final disk state.
      }
    }();
    _writeTail = write;
    await write;
  }

  /// Adds or replaces one conversation, newest first.
  ///
  /// An untitled one is dropped: a greeting on its own is not a conversation,
  /// and a drawer full of them would say nothing about the customer.
  Future<void> save(AssistantConversation conversation) async {
    final title = conversation.title.isNotEmpty
        ? conversation.title
        : AssistantConversation.titleOf(conversation.messages);
    if (title.isEmpty) return;
    var messages = conversation.messages;
    if (messages.length > maxMessagesPerChat) {
      messages = messages.sublist(messages.length - maxMessagesPerChat);
    }
    _items.removeWhere((item) => item.id == conversation.id);
    _items.add(
      AssistantConversation(
        id: conversation.id,
        title: title,
        updatedAt: conversation.updatedAt,
        messages: messages,
        serverConversationId: conversation.serverConversationId,
        agentTaskId: conversation.agentTaskId,
        agentTaskState: conversation.agentTaskState,
      ),
    );
    _sortNewestFirst();
    if (_items.length > maxChats) _items.removeRange(maxChats, _items.length);
    await _persist();
  }

  Future<void> remove(String id) async {
    _items.removeWhere((item) => item.id == id);
    await _persist();
  }

  /// Clears server-owned memory/task anchors after the customer opts out.
  /// Local conversation text stays available on this device.
  Future<void> clearServerLinks() async {
    for (var index = 0; index < _items.length; index++) {
      final conversation = _items[index];
      if (conversation.serverConversationId == null &&
          conversation.agentTaskId == null &&
          conversation.agentTaskState == null) {
        continue;
      }
      _items[index] = AssistantConversation(
        id: conversation.id,
        title: conversation.title,
        updatedAt: conversation.updatedAt,
        messages: conversation.messages,
      );
    }
    await _persist();
  }

  /// Puts a deleted conversation back where its own date says it belongs, which
  /// is where the customer pressed undo.
  Future<void> restore(AssistantConversation conversation) async {
    if (byId(conversation.id) != null) return;
    _items.add(conversation);
    _sortNewestFirst();
    if (_items.length > maxChats) _items.removeRange(maxChats, _items.length);
    await _persist();
  }

  void _sortNewestFirst() {
    _items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
}
