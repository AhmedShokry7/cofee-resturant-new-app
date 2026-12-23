import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/preview/preview_mode_scope.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';

void main() {
  setUp(SupabaseService.debugReset);
  tearDown(SupabaseService.debugReset);

  testWidgets('preview scope renders an authenticated destination', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PreviewModeScope(
          enabled: true,
          child: AuthGuard(child: Text('Protected preview destination')),
        ),
      ),
    );

    expect(find.text('Protected preview destination'), findsOneWidget);
    expect(find.byType(AuthRequiredView), findsNothing);
  });

  testWidgets('regular signed-out customer still sees the auth gate', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AuthGuard(child: Text('Protected customer destination')),
      ),
    );

    expect(find.text('Protected customer destination'), findsNothing);
    expect(find.byType(AuthRequiredView), findsOneWidget);
  });
}
