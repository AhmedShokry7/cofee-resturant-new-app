import 'dart:io';

import 'package:admin_app/features/admin_assistant/local/controller.dart';
import 'package:admin_app/features/admin_assistant/local/agent.dart';
import 'package:admin_app/features/admin_assistant/local/models.dart';
import 'package:admin_app/features/admin_assistant/local/native.dart';
import 'package:admin_app/features/admin_assistant/local/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final path = Platform.environment['LOCAL_AI_TEST_FILE'];
  test(
    'verified GGUF runs in Flutter with a synthetic read and no server',
    () async {
      final file = File(path!);
      final ai = LocalAi(
        prepare: (_, cancelled) async {
          final integrity = await verifyDetailed(
            file,
            Model.small,
            cancelled: cancelled,
          );
          expect(integrity.valid, isTrue);
          return LocalEngine()..integrity = integrity;
        },
        load: (e, m, n) => e.load(file.path, n),
      )..mode = Mode.local;
      final transitions = <Phase>[];
      final sub = ai.stream.listen(transitions.add);
      LocalToolName? selected;
      final endToEnd = Stopwatch()..start();
      final response = await ai.run('اعرض الطلبات', true, (call) async {
        selected = call.tool;
        return const LocalToolResult(
          context: 'عدد الطلبات المؤكد: 12.',
          fallbackAnswer: 'عدد الطلبات المؤكد 12.',
        );
      });
      expect(
        selected,
        LocalToolName.orders,
        reason: 'Local request ended in ${ai.state}.',
      );
      expect(response, contains('12'));
      final metrics = ai.lastMetrics!;
      expect(metrics.fullHash, isTrue);
      expect(metrics.fileRead, greaterThan(Duration.zero));
      expect(metrics.modelLoadWall, greaterThan(Duration.zero));
      expect(metrics.promptTokens, greaterThan(0));
      expect(metrics.generatedTokens, greaterThan(0));
      expect(metrics.toolCalls, 1);
      // Includes digest verification, native model load, the tool read,
      // answer generation, disposal, and return to the caller.
      // ignore: avoid_print
      print(
        'Native full request=${endToEnd.elapsedMilliseconds}ms '
        'verify=${metrics.verification.inMilliseconds}ms '
        'read+sha=${metrics.fileRead.inMilliseconds}ms '
        'load=${metrics.modelLoadWall.inMilliseconds}ms '
        'nativeLoad=${metrics.modelLoadNative.inMilliseconds}ms '
        'prompt=${metrics.promptEvaluation.inMilliseconds}ms/${metrics.promptTokens} '
        'generate=${metrics.tokenGeneration.inMilliseconds}ms/${metrics.generatedTokens} '
        'tools=${metrics.toolExecution.inMilliseconds}ms/${metrics.toolCalls} '
        'dispose=${metrics.disposal.inMilliseconds}ms '
        'complete=${metrics.elapsed.inMilliseconds}ms '
        'rate=${metrics.generatedTokensPerSecond.toStringAsFixed(1)}tok/s',
      );
      expect(ai.state, Phase.idle);
      expect(
        transitions,
        containsAllInOrder([
          Phase.loading,
          Phase.running,
          Phase.waiting,
          Phase.generating,
          Phase.disposing,
        ]),
      );
      await sub.cancel();
      await ai.close();
    },
    skip: path == null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
