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
}
