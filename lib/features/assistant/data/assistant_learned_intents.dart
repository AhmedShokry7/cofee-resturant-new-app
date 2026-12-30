import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/features/assistant/data/assistant_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_language.dart';
import 'package:new_coffee/features/assistant/data/assistant_storage_scope.dart';

/// Training on conversations, the honest way.
///
/// Every question the offline engine managed to ground — including ones the
/// keyword scorer missed and only typo-recovery or conversation context
/// rescued — is filed here as `normalized query → intent`. The next time the
/// customer phrases it the same way (or near-identically), the intent is
/// replayed before any scoring, so a lesson is never paid for twice.
///
/// Deliberately bounded and conservative:
/// - exact normalized matches replay instantly;
/// - near matches need ≥0.93 whole-sentence similarity, so "امسح ذاكرتي"
///   never leaks into "اسال ذاكرتي"-shaped questions;
/// - the store holds a bounded number of entries and expires lessons after
///   six months without confirmation;
/// - nothing is written from failed answers, so a wrong reading never gets
///   rehearsed into a habit.
class AssistantLearnedIntents {
  AssistantLearnedIntents([Map<String, String>? entries])
    : this._(entries, const AssistantStorageScope.guest());

  AssistantLearnedIntents.scoped(
    AssistantStorageScope scope, [
    Map<String, String>? entries,
  ]) : this._(entries, scope);

  @visibleForTesting
  AssistantLearnedIntents.withClock(
    AssistantStorageScope scope, {
    Map<String, String>? entries,
    required DateTime Function() clock,
  }) : this._(entries, scope, clock: clock);

  AssistantLearnedIntents._(
    Map<String, String>? entries,
    this.scope, {
    DateTime Function()? clock,
    Map<String, DateTime>? lastConfirmedAt,
  }) : _entries = entries ?? <String, String>{},
       _lastConfirmedAt = lastConfirmedAt ?? <String, DateTime>{},
       _clock = clock ?? DateTime.now {
    final now = _clock().toUtc();
    for (final key in _entries.keys) {
      _lastConfirmedAt.putIfAbsent(key, () => now);
    }
  }

  static const _storageKey = 'assistant_learned_intents_v1';
  final AssistantStorageScope scope;
  static const _maxEntries = 300;
  static const _minSimilarity = 0.93;
  static const _maxAge = Duration(days: 180);
  static const _correctionSafeIntents = <AssistantIntent>{
    AssistantIntent.suggestDrink,
    AssistantIntent.orderStatus,
    AssistantIntent.showCoupons,
    AssistantIntent.greeting,
    AssistantIntent.thanks,
    AssistantIntent.botIdentity,
    AssistantIntent.farewell,
    AssistantIntent.memory,
  };

  final Map<String, String> _entries;
  final Map<String, DateTime> _lastConfirmedAt;
  final DateTime Function() _clock;
  Future<void> _writeTail = Future<void>.value();

  bool get isEmpty => length == 0;
  int get length => _entries.keys.where(_isFresh).length;

  static Future<AssistantLearnedIntents> load({
    AssistantStorageScope scope = const AssistantStorageScope.guest(),
    DateTime Function()? clock,
  }) async {
    final raw = await SharedPref.getValue(key: scope.keyFor(_storageKey));
    if (raw == null || raw.isEmpty) {
      return AssistantLearnedIntents._(null, scope, clock: clock);
    }
    try {
      final decoded = _decodeMap(raw, now: (clock ?? DateTime.now)());
      final lessons = AssistantLearnedIntents._(
        decoded.entries,
        scope,
        clock: clock,
        lastConfirmedAt: decoded.lastConfirmedAt,
      );
      if (decoded.needsMigration || lessons._pruneExpired()) {
        await lessons._persist();
      }
      return lessons;
    } catch (_) {
      return AssistantLearnedIntents._(null, scope, clock: clock);
    }
  }

  /// The intent this exact (or near-identical) phrasing was answered with
  /// before, or null when nothing learned applies.
  AssistantIntent? lookup(String query) {
    final normalized = normalizeText(query);
    if (normalized.length < 4 || length == 0) return null;
    final exact = _isFresh(normalized) ? _entries[normalized] : null;
    if (exact != null) return _intentFromName(exact);
    final key = _bestNearMatch(normalized);
    return key == null ? null : _intentFromName(_entries[key]!);
  }

  /// The best near-duplicate lesson. The map is insertion ordered, so equal
  /// scores intentionally select the newest recorded correction.
  String? _bestNearMatch(String normalized) {
    // Near-identical phrasing: one small typo away from a question that was
    // answered correctly before. Whole-sentence similarity, not token overlap,
    // so a longer unrelated question cannot borrow a short lesson.
    String? bestKey;
    var bestSimilarity = _minSimilarity;
    for (final entry in _entries.entries) {
      if (!_isFresh(entry.key)) continue;
      if ((entry.key.length - normalized.length).abs() > 3) continue;
      final candidateSimilarity = similarity(normalized, entry.key);
      if (candidateSimilarity >= bestSimilarity) {
        // Highest whole-sentence similarity wins; insertion order breaks a
        // tie in favor of the newest correction/confirmed interpretation.
        bestSimilarity = candidateSimilarity;
        bestKey = entry.key;
      }
    }
    return bestKey;
  }

  /// Files a successful answer under the phrasing that produced it.
  Future<void> record(String query, AssistantIntent intent) async {
    final normalized = normalizeText(query);
    if (normalized.length < 4) return;
    _pruneExpired();
    final name = intent.name;
    _lastConfirmedAt.remove(normalized);
    _lastConfirmedAt[normalized] = _clock().toUtc();
    if (_entries[normalized] == name) {
      // A repeated successful lesson is recent evidence. Refresh its position
      // in the bounded store so frequently used intents are not evicted as
      // though they were old merely because their meaning stayed unchanged.
      _entries.remove(normalized);
      _entries[normalized] = name;
      await _persist();
      return;
    }
    _entries.remove(normalized);
    _entries[normalized] = name;
    // Reinsert the timestamp after refreshing the lesson order above.
    _lastConfirmedAt.remove(normalized);
    _lastConfirmedAt[normalized] = _clock().toUtc();
    while (_entries.length > _maxEntries) {
      final oldest = _entries.keys.first;
      _entries.remove(oldest);
      _lastConfirmedAt.remove(oldest);
    }
    await _persist();
  }

  /// Applies an explicit user correction only when the existing local intent
  /// scorer identifies one safe, read-only interpretation with a clear lead.
  /// Business writes are deliberately excluded: a correction must never teach
  /// a phrase that can place, pay for, or cancel an order.
  Future<bool> learnCorrection(String query, String correction) async {
    if (correction.trim().length > 500) return false;
    final normalizedCorrection = normalizeText(correction);
    if (normalizedCorrection.length < 4) return false;
    final correctionTokens = tokenize(correction);
    if (correctionTokens.length < 3) return false;
    final scores = scoreIntents(
      normalizedCorrection,
      correctionTokens,
    ).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    // A single known phrase can be a conversational follow-up ("something
    // else") rather than an actual correction. Require multiple scorer points
    // so the correction names a target clearly.
    if (scores.isEmpty || scores.first.value < 3) return false;
    final winner = scores.first;
    final runnerUp = scores.length > 1 ? scores[1].value : 0.0;
    if (winner.value - runnerUp < 1 ||
        !_correctionSafeIntents.contains(winner.key)) {
      return false;
    }
    await record(query, winner.key);
    return true;
  }

  /// A rejected answer must not keep teaching the same interpretation.
  /// Remove the exact lesson, or the near-identical lesson that lookup used.
  Future<void> forget(String query) async {
    final normalized = normalizeText(query);
    if (normalized.length < 4 || length == 0) return;
    final key = _entries.containsKey(normalized)
        ? normalized
        : _bestNearMatch(normalized);
    if (key == null) return;
    _entries.remove(key);
    _lastConfirmedAt.remove(key);
    await _persist();
  }

  bool _isFresh(String key) {
    final confirmedAt = _lastConfirmedAt[key];
    if (confirmedAt == null) return false;
    return _clock().toUtc().difference(confirmedAt) <= _maxAge;
  }

  bool _pruneExpired() {
    final expired = _entries.keys.where((key) => !_isFresh(key)).toList();
    for (final key in expired) {
      _entries.remove(key);
      _lastConfirmedAt.remove(key);
    }
    return expired.isNotEmpty;
  }

  Future<void> _persist() async {
    final snapshot = jsonEncode({
      for (final entry in _entries.entries)
        entry.key: {
          'intent': entry.value,
          'lastConfirmedAt': _lastConfirmedAt[entry.key]!.toIso8601String(),
        },
    });
    final previous = _writeTail;
    final write = () async {
      try {
        await previous;
        await SharedPref.setValue(
          key: scope.keyFor(_storageKey),
          value: snapshot,
        );
      } catch (_) {
        // Learning persistence is best-effort; it must not interrupt a reply.
      }
    }();
    _writeTail = write;
    await write;
  }
}

class _DecodedLessons {
  const _DecodedLessons({
    required this.entries,
    required this.lastConfirmedAt,
    required this.needsMigration,
  });

  final Map<String, String> entries;
  final Map<String, DateTime> lastConfirmedAt;
  final bool needsMigration;
}

_DecodedLessons _decodeMap(String raw, {required DateTime now}) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map) {
    return _DecodedLessons(
      entries: const {},
      lastConfirmedAt: const {},
      needsMigration: true,
    );
  }
  final entries = <String, String>{};
  final lastConfirmedAt = <String, DateTime>{};
  var needsMigration = false;
  for (final item in decoded.entries) {
    final key = '${item.key}';
    final value = item.value;
    String? intentName;
    DateTime? confirmedAt;
    if (value is String) {
      intentName = value;
      confirmedAt = now.toUtc();
      needsMigration = true;
    } else if (value is Map) {
      intentName = value['intent']?.toString();
      confirmedAt = DateTime.tryParse(
        value['lastConfirmedAt']?.toString() ?? '',
      );
      if (confirmedAt == null) {
        confirmedAt = now.toUtc();
        needsMigration = true;
      }
    }
    if (intentName == null || _intentFromName(intentName) == null) {
      needsMigration = true;
      continue;
    }
    entries[key] = intentName;
    lastConfirmedAt[key] = confirmedAt!.toUtc();
  }
  return _DecodedLessons(
    entries: entries,
    lastConfirmedAt: lastConfirmedAt,
    needsMigration: needsMigration,
  );
}

AssistantIntent? _intentFromName(String name) {
  for (final intent in AssistantIntent.values) {
    if (intent.name == name) return intent;
  }
  return null;
}
