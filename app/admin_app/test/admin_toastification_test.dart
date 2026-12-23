import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';

import 'package:admin_app/core/feedback/admin_toastification.dart';

import 'support/toastification_test_setup.dart';

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  testWidgets('all Admin toast types have a timed auto close', (tester) async {
    await tester.pumpWidget(
      ToastificationWrapper(child: MaterialApp(home: const SizedBox.shrink())),
    );
    AdminToastification.disableAutoCloseForTests = false;

    final items = [
      AdminToastification.success('Saved'),
      AdminToastification.info('Information'),
      AdminToastification.warning('Warning'),
      AdminToastification.error('Could not save'),
      AdminToastification.fromSnackBar(
        SnackBar(
          content: const Text('Undo'),
          persist: true,
          action: SnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      ),
    ];

    expect(items.map((item) => item.autoCloseDuration), [
      AdminToastDurations.success,
      AdminToastDurations.info,
      AdminToastDurations.warning,
      AdminToastDurations.error,
      AdminToastDurations.action,
    ]);
    for (final item in items) {
      item.stop();
    }
  });

  testWidgets(
    'ScaffoldMessenger toast uses its route overlay without wrapper',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => ScaffoldMessenger.of(context).showAppToast(
                  const SnackBar(content: Text('Saved through route overlay')),
                ),
                child: const Text('Show toast'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show toast'));
      await tester.pump();

      expect(find.text('Saved through route overlay'), findsOneWidget);
    },
  );
}
