import 'dart:convert';
import 'dart:io';

import 'package:admin_app/features/admin_assistant/local/agent.dart';
import 'package:admin_app/features/admin_assistant/local/bridge.dart';
import 'package:admin_app/features/admin_assistant/local/controller.dart';
import 'package:admin_app/features/admin_assistant/local/models.dart';
import 'package:admin_app/features/admin_assistant/local/native.dart';
import 'package:admin_app/features/admin_assistant/local/store.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackedEngine extends LocalEngine {
  _TrackedEngine(this.onDisposed);
  final void Function() onDisposed;

  @override
  Future<void> dispose() async {
    onDisposed();
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final modelPath = Platform.environment['LOCAL_AI_TEST_FILE'];
  final enabled = Platform.environment['RUN_LOCAL_HELD_OUT'] == '1';

  test(
    'native Qwen 0.6B selects tools across the held-out bilingual workflows',
    () async {
      expect(modelPath, isNotNull);
      final modelFile = File(modelPath!);
      expect(await verify(modelFile, Model.small), isTrue);
      final rows = modelFileSystemEvalRows()
          .where((row) => row['split'] == 'held_out')
          .toList(growable: false);
      expect(rows, hasLength(150));
      final requestedRows = int.tryParse(
        Platform.environment['LOCAL_AGENT_EVAL_MAX_ROWS'] ?? '',
      );
      final requestedIds = Platform.environment['LOCAL_AGENT_EVAL_IDS']
          ?.split(',')
          .where((value) => value.trim().isNotEmpty)
          .map((value) => value.trim())
          .toSet();
      final selectedRows = requestedIds == null
          ? rows
          : rows.where((row) => requestedIds.contains(row['id'])).toList();
      final evaluationRows = requestedRows == null
          ? selectedRows
          : selectedRows.take(requestedRows).toList();

      var prepared = 0;
      var loaded = 0;
      var disposed = 0;
      final ai = LocalAi(
        prepare: (model, cancelled) async {
          prepared++;
          if (model != Model.small ||
              !await verify(modelFile, model, cancelled: cancelled)) {
            throw StateError('Held-out model failed integrity verification');
          }
          return _TrackedEngine(() => disposed++);
        },
        load: (engine, model, threads) async {
          loaded++;
          await engine.load(modelFile.path, threads);
        },
      )..mode = Mode.local;

      final mismatches = <String>[];
      final latencies = <int>[];
      final rssBefore = ProcessInfo.currentRss;
      var rssHighWater = rssBefore;
      var evaluated = 0;
      for (final row in evaluationRows) {
        final query = '${row['query']}';
        final expected = (row['expected_calls'] as List)
            .map((value) => '$value')
            .toList(growable: false);
        final candidates = relevantLocalCalls(query);
        final candidateFingerprints = candidates
            .map((call) => call.fingerprint)
            .toList(growable: false);
        if (candidateFingerprints.isEmpty) {
          if (expected.isNotEmpty) {
            mismatches.add('${row['id']}: expected calls but router closed');
          }
          continue;
        }

        evaluated++;
        final actual = <String>[];
        final watch = Stopwatch()..start();
        await ai.run(query, RegExp(r'[\u0600-\u06ff]').hasMatch(query), (
          call,
        ) async {
          actual.add(call.fingerprint);
          return LocalToolResult(
            context:
                'Synthetic verified ${call.tool.wireName} ${call.period ?? 'default'} aggregate: 7.',
            fallbackAnswer:
                'Synthetic ${call.tool.wireName} ${call.period ?? 'default'} aggregate: 7.',
          );
        });
        latencies.add(watch.elapsedMilliseconds);
        if (ProcessInfo.currentRss > rssHighWater) {
          rssHighWater = ProcessInfo.currentRss;
        }
        if (evaluated % 10 == 0) {
          // ignore: avoid_print
          print(
            'Held-out progress: $evaluated sessions, RSS=${ProcessInfo.currentRss}',
          );
        }
        final sortedActual = actual.toList()..sort();
        final sortedExpected = expected.toList()..sort();
        if (sortedActual.join('|') != sortedExpected.join('|')) {
          mismatches.add(
            '${row['id']}: expected ${sortedExpected.join('|')}, '
            'got ${sortedActual.join('|')}',
          );
        }
      }

      final sortedLatencies = latencies.toList()..sort();
      final median = sortedLatencies[sortedLatencies.length ~/ 2];
      final p95 = sortedLatencies[(sortedLatencies.length * .95).ceil() - 1];
      // ignore: avoid_print
      print(
        'Held-out native tool selection: ${evaluated - mismatches.length}/'
        '$evaluated; end-to-end median ${median}ms p95 ${p95}ms; '
        'sessions prepared=$prepared loaded=$loaded disposed=$disposed; '
        'RSS before=$rssBefore high=$rssHighWater after=${ProcessInfo.currentRss}',
      );
      expect(evaluated, greaterThan(0));
      expect(prepared, evaluated);
      expect(loaded, evaluated);
      expect(disposed, evaluated);
      expect(mismatches, isEmpty, reason: mismatches.take(12).join('; '));
      await ai.close();
    },
    skip: !enabled || modelPath == null,
    timeout: const Timeout(Duration(minutes: 30)),
  );
}

List<Map<String, dynamic>> modelFileSystemEvalRows() =>
    File('test/data/local_agent_eval_v1.jsonl')
        .readAsLinesSync()
        .where((line) => line.trim().isNotEmpty)
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .toList(growable: false);
