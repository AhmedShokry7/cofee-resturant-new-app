import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/hr/schedules/domain/hr_schedule.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedule_templates_dialog.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  Future<void> openEditor(
    WidgetTester tester, {
    required int endMinute,
    required int breakMinutes,
    required void Function(HrShiftTemplateDraft draft) onSave,
  }) async {
    final template = HrShiftTemplate(
      id: 'template-1',
      name: 'Long day',
      startMinute: 480,
      endMinute: endMinute,
      breakMinutes: breakMinutes,
      weekdays: const [1, 2, 3, 4, 5],
      branchId: 'branch-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showHrScheduleTemplatesDialog(
                context: context,
                branches: const [HrScheduleBranch('branch-1', 'Main', 'Main')],
                templates: [template],
                onSave: (draft) async {
                  onSave(draft);
                  return [template];
                },
                onArchive: (_) async => [template],
              ),
              child: const Text('Open templates'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open templates'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(S.edit));
    await tester.pumpAndSettle();
  }

  testWidgets('template editor accepts exactly twelve hours', (tester) async {
    HrShiftTemplateDraft? saved;
    await openEditor(
      tester,
      endMinute: 20 * 60,
      breakMinutes: 60,
      onSave: (draft) => saved = draft,
    );

    await tester.tap(find.text(S.save).last);
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.endTime.difference(saved!.startTime).inMinutes, 720);
    expect(tester.takeException(), isNull);
  });

  testWidgets('template editor rejects twelve hours and one minute', (
    tester,
  ) async {
    var saved = false;
    await openEditor(
      tester,
      endMinute: 20 * 60 + 1,
      breakMinutes: 60,
      onSave: (_) => saved = true,
    );

    await tester.tap(find.text(S.save).last);
    await tester.pumpAndSettle();

    expect(saved, isFalse);
    expect(find.text(S.hrScheduleBreakRule), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
