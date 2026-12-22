import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/shared/widgets/category_image_dialog.dart';

import 'support/toastification_test_setup.dart';

/// The removal the dialog is told to run, with a gate the test controls.
class _Removal {
  _Removal({this.fail = false});

  final bool fail;
  final Completer<void> started = Completer<void>();
  final Completer<void> finish = Completer<void>();

  Future<void> call() async {
    started.complete();
    await finish.future;
    if (fail) throw StateError('the row did not change');
  }
}

Future<_Removal> _openDelete(WidgetTester tester, _Removal removal) async {
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => CategoryImageDialog(
                  currentImageUrl:
                      'https://project.supabase.co/storage/v1/object/public/'
                      'product-images/products/category-c1/old.jpg',
                  onApply: (_) async {},
                  onRemove: removal.call,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();

  final delete = find.text(S.deleteImage);
  await tester.ensureVisible(delete);
  await tester.pumpAndSettle();
  await tester.tap(delete);
  return removal;
}

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  testWidgets('the dialog stays open while the removal runs', (tester) async {
    final removal = await _openDelete(tester, _Removal());

    await tester.pump();
    expect(removal.started.isCompleted, isTrue);
    expect(find.byType(CategoryImageDialog), findsOneWidget);

    removal.finish.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CategoryImageDialog), findsNothing);
  });

  testWidgets('a failed removal keeps the dialog open with a message', (
    tester,
  ) async {
    final removal = await _openDelete(tester, _Removal(fail: true));

    removal.finish.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(CategoryImageDialog), findsOneWidget);
    expect(find.text(S.imageActionFailed), findsOneWidget);
  });
}
