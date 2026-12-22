import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/feedback/app_toastification.dart';

import 'support/toastification_test_setup.dart';

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  testWidgets('all customer toast types have a timed auto close', (
    tester,
  ) async {
    await tester.pumpWidget(
      ToastificationWrapper(child: MaterialApp(home: const SizedBox.shrink())),
    );
    AppToastification.disableAutoCloseForTests = false;

    final items = [
      AppToastification.success('Saved'),
      AppToastification.info('Information'),
      AppToastification.warning('Warning'),
      AppToastification.error('Could not save'),
      AppToastification.fromSnackBar(
        SnackBar(
          content: const Text('Undo'),
          persist: true,
          action: SnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      ),
    ];

    expect(items.map((item) => item.autoCloseDuration), [
      AppToastDurations.success,
      AppToastDurations.info,
      AppToastDurations.warning,
      AppToastDurations.error,
      AppToastDurations.action,
    ]);
    for (final item in items) {
      item.stop();
    }
  });
}
