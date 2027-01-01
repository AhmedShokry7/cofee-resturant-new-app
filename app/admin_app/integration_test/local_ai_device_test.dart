import 'dart:io';
import 'dart:async';

import 'package:admin_app/features/admin_assistant/local/android_budget.dart';
import 'package:admin_app/features/admin_assistant/local/controller.dart';
import 'package:admin_app/features/admin_assistant/local/agent.dart';
import 'package:admin_app/features/admin_assistant/local/models.dart';
import 'package:admin_app/features/admin_assistant/local/store.dart';
import 'package:admin_app/features/admin_assistant/presentation/widgets/local_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('opening device settings does not allocate a model', (
    tester,
  ) async {
    if (Platform.isAndroid) {
      final snapshot = await AndroidBudget.read();
      expect(snapshot.storage, greaterThan(0));
      expect(snapshot.directory, isNotEmpty);
    }
    final ai = LocalAi.instance;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DeviceSettings())),
    );
    await tester.pumpAndSettle();
    expect(ai.busy, isFalse);
    expect(ai.state, isNot(Phase.loading));
    expect(ai.state, isNot(Phase.running));
  });
  testWidgets(
    'runs synthetic Admin requests with an already installed model',
    (tester) async {
      final ai = LocalAi()..mode = Mode.local;
      final f = await target(Model.small);
      final firstIntegrity = await verifyDetailed(f, Model.small);
      expect(
        firstIntegrity.valid,
        isTrue,
        reason: 'Seed a hash-verified model in private app storage before this test.',
      );
      expect(firstIntegrity.fullHash, isTrue);
      expect(firstIntegrity.bytesRead, Model.small.bytes);
      final cachedIntegrity = await verifyDetailed(f, Model.small);
      expect(cachedIntegrity.valid, isTrue);
      expect(cachedIntegrity.fullHash, isFalse);
      expect(cachedIntegrity.bytesRead, 0);
      final scratch = await Directory.systemTemp.createTemp('local-ai-digest-');
      try {
        final linkPath = '${scratch.path}/cancel-check.gguf';
        await Link(linkPath).create(f.path);
        final copy = File(linkPath);
        var checkpoints = 0;
        expect(
          await verify(copy, Model.small, cancelled: () => ++checkpoints >= 3),
          isFalse,
        );
        expect(checkpoints, 3);
      } finally {
        await scratch.delete(recursive: true);
      }
      final phases = <String>[];
      AndroidProcessSample? processBefore;
      final activeSamples = <AndroidProcessSample>[];
      var sampling = false;
      Timer? sampler;
      if (Platform.isAndroid) {
        processBefore = await AndroidProcessSample.read();
        sampler = Timer.periodic(const Duration(milliseconds: 750), (_) async {
          if (sampling) return;
          sampling = true;
          try {
            activeSamples.add(await AndroidProcessSample.read());
          } catch (_) {
            // A sample may be unavailable during process teardown.
          } finally {
            sampling = false;
          }
        });
      }
      final phaseWatch = Stopwatch()..start();
      final phaseSubscription = ai.stream.listen((phase) {
        final sample = '${phaseWatch.elapsedMilliseconds} ms $phase';
        phases.add(sample);
        debugPrint('Local AI $sample');
      });
      addTearDown(() async {
        sampler?.cancel();
        await phaseSubscription.cancel();
        await ai.close();
      });
      for (final (query, arabic) in [
        ('اعرض الطلبات', true),
        ('Show orders', false),
      ]) {
        LocalToolName? selected;
        final endToEnd = Stopwatch()..start();
        final response = await ai.run(query, arabic, (tool) async {
          selected = tool.tool;
          return const LocalToolResult(
            context: 'Verified order count: 17.',
            fallbackAnswer: 'There were 17 orders.',
          );
        });
        expect(selected, LocalToolName.orders);
        expect(response, contains('17'));
        expect(ai.state, Phase.idle);
        expect(ai.busy, isFalse);
        final metrics = ai.lastMetrics!;
        debugPrint(
          'Local AI end-to-end ${endToEnd.elapsedMilliseconds}ms; '
          'verify=${metrics.verification.inMilliseconds}ms '
          'fileRead=${metrics.fileRead.inMilliseconds}ms '
          'hash=${metrics.fullHash}; load=${metrics.modelLoadWall.inMilliseconds}ms '
          'nativeLoad=${metrics.modelLoadNative.inMilliseconds}ms '
          'prompt=${metrics.promptEvaluation.inMilliseconds}ms/${metrics.promptTokens} '
          'generation=${metrics.tokenGeneration.inMilliseconds}ms/${metrics.generatedTokens} '
          'tools=${metrics.toolExecution.inMilliseconds}ms/${metrics.toolCalls} '
          'dispose=${metrics.disposal.inMilliseconds}ms '
          'complete=${metrics.elapsed.inMilliseconds}ms',
        );
      }
      final running = ai.stream.firstWhere((state) => state == Phase.running);
      var dispatched = false;
      final pending = ai.run('Analyze inventory', false, (tool) async {
        dispatched = true;
        return LocalToolResult(
          context: 'Inventory metrics',
          fallbackAnswer: 'Inventory metrics are ready.',
        );
      });
      await running.timeout(const Duration(seconds: 30));
      final watch = Stopwatch()..start();
      ai.cancel();
      final cancelled = await pending;
      expect(cancelled, contains('Cancelled'));
      expect(dispatched, isFalse);
      expect(ai.busy, isFalse);
      final cancellationMetrics = ai.lastMetrics!;
      debugPrint(
        'Local AI native cancellation ${watch.elapsedMilliseconds}ms; '
        'load=${cancellationMetrics.modelLoadWall.inMilliseconds}ms '
        'dispose=${cancellationMetrics.disposal.inMilliseconds}ms '
        'complete=${cancellationMetrics.elapsed.inMilliseconds}ms',
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      if (Platform.isAndroid) {
        final processAfter = await AndroidProcessSample.read();
        expect(processBefore, isNotNull);
        expect(activeSamples, isNotEmpty);
        debugPrint(
          'Local AI process before $processBefore; '
          'active ${activeSamples.length} samples '
          'PSS=${activeSamples.map((sample) => sample.pssKb).reduce((a, b) => a > b ? a : b)}KB '
          'CPU=${activeSamples.first.cpuMs}..${activeSamples.last.cpuMs}ms; '
          'after $processAfter',
        );
      }
    },
    skip: !const bool.fromEnvironment('RUN_INSTALLED_MODEL'),
    timeout: const Timeout(Duration(minutes: 15)),
  );
}
