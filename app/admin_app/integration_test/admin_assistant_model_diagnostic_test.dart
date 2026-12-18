import 'dart:convert';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/admin_assistant/presentation/manager/admin_assistant_cubit.dart';
import 'package:admin_app/main.dart' as admin_app;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('live Arabic search must be model-planned', (tester) async {
    if (!const bool.fromEnvironment('RUN_LIVE_ADMIN_ASSISTANT_TEST')) {
      fail('Pass --dart-define=RUN_LIVE_ADMIN_ASSISTANT_TEST=true explicitly.');
    }

    final testFlutterErrorHandler = FlutterError.onError;
    await admin_app.main();
    FlutterError.onError = testFlutterErrorHandler;
    await _pumpUntil(
      tester,
      () => SupabaseService.isReady,
      const Duration(seconds: 45),
      'Supabase client did not initialize.',
    );
    await _pumpUntil(
      tester,
      () => SupabaseService.client.auth.currentSession != null,
      const Duration(minutes: 2),
      'This integration app has no authenticated session. Sign in through its '
      'normal Owner login once; no assistant request was sent.',
    );
    await _verifyOwnerAndBranchScope();

    final launcher = find.byKey(const ValueKey('assistant_launcher_image'));
    await _pumpUntil(
      tester,
      () => launcher.evaluate().isNotEmpty,
      const Duration(seconds: 45),
      'Admin assistant launcher did not render.',
    );
    await tester.tap(launcher);
    await tester.pump(const Duration(milliseconds: 300));
    final input = find.byKey(const ValueKey('admin_assistant_message_input'));
    await _pumpUntil(
      tester,
      () => input.evaluate().isNotEmpty,
      const Duration(seconds: 15),
      'Assistant composer did not open.',
    );
    final cubit = tester.element(input).read<AdminAssistantCubit>();
    final before = cubit.state.messages.length;
    await tester.enterText(input, 'ابحث عن امريكانو');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await _pumpUntil(
      tester,
      () => !cubit.state.isSending && cubit.state.messages.length >= before + 2,
      const Duration(seconds: 60),
      'Assistant did not finish the live Arabic search.',
    );

    final reply = cubit.state.messages.lastWhere((message) => !message.isUser);
    expect({
      for (final step in reply.taskProgress?.executions ?? const []) step.tool,
    }, contains('search_catalog'));
    expect(
      jsonEncode(
        reply.taskProgress?.results.map((result) => result.data).toList(),
      ),
      contains('Americano'),
    );
    expect(
      reply.taskProgress?.planningSources,
      anyOf(contains('native_tool_call'), contains('structured_model')),
      reason:
          'Live assistant planning was ${reply.taskProgress?.planningSources}; '
          'recovery reason was ${reply.taskProgress?.recoveryReason ?? 'none'}.',
    );
  });
}

Future<void> _verifyOwnerAndBranchScope() async {
  // Use the normal authenticated staff RPC. Keep the returned identity and
  // branch details out of test output; only assert the authorization shape.
  final raw = await SupabaseService.client.rpc('admin_get_my_staff_record');
  final record = raw is Map ? Map<String, dynamic>.from(raw) : null;
  expect(record, isNotNull, reason: 'Authenticated staff record is required.');
  expect(record!['status'], 'active');

  final roles = record['roles'];
  expect(
    roles is List &&
        roles.whereType<Map>().any((role) => role['role_code'] == 'owner'),
    isTrue,
    reason: 'The live model diagnostic requires an authenticated Owner.',
  );

  final hasAllBranches = record['can_manage_all_branches'] == true;
  final permissions = record['permissions'];
  final hasBranchScope =
      permissions is List &&
      permissions.whereType<Map>().any(
        (scope) =>
            scope['branch_id'] is String &&
            (scope['branch_id'] as String).isNotEmpty,
      );
  expect(
    hasAllBranches || hasBranchScope,
    isTrue,
    reason: 'The Owner session must have an authorized branch scope.',
  );
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition,
  Duration timeout,
  String failure,
) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(condition(), isTrue, reason: failure);
}
