import 'package:admin_app/core/auth/admin_permission_scope.dart';
import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/features/ai_knowledge/presentation/widgets/live_ai_diagnostics_workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('live diagnostics are disabled without explicit admin access', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LiveAiDiagnosticsWorkspace(canManage: false, session: null),
          ),
        ),
      ),
    );

    final runButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('run_live_ai_diagnostic')),
    );
    expect(runButton.onPressed, isNull);
    expect(
      find.byKey(const ValueKey('live_ai_diagnostic_query')),
      findsOneWidget,
    );
  });

  testWidgets(
    'database evaluation keeps its session token in an obscured input',
    (tester) async {
      const session = AdminSession(
        staffId: 'staff-1',
        fullName: 'Test Admin',
        email: 'admin@example.test',
        status: 'active',
        roles: [],
        permissionScopes: [
          AdminPermissionScope(permissions: ['settings.write']),
        ],
        canManageAllBranches: true,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LiveAiDiagnosticsWorkspace(
                canManage: true,
                session: session,
              ),
            ),
          ),
        ),
      );

      await tester.tap(
        find.byKey(const ValueKey('live_ai_database_evaluation_mode')),
      );
      await tester.pump();
      final tokenField = tester.widget<TextField>(
        find.byKey(const ValueKey('live_ai_evaluation_session_token')),
      );
      expect(tokenField.obscureText, isTrue);
      expect(tokenField.autocorrect, isFalse);
      expect(tokenField.enableSuggestions, isFalse);
    },
  );
}
