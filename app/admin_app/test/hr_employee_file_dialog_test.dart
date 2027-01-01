import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/hr/domain/entities/hr_employee_file.dart';
import 'package:admin_app/features/hr/domain/entities/hr_employment_draft.dart';
import 'package:admin_app/features/hr/domain/repositories/hr_employee_repository.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';
import 'package:admin_app/features/hr/presentation/widgets/hr_employee_file_dialog.dart';

import 'golden_harness.dart';

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('employee 360 tabs follow the session permission set', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showHrEmployeeFileDialog(
                context: context,
                staffId: 'staff-1',
                canWrite: false,
                canReadDocuments: false,
                canReadHistory: false,
                canReadOrganization: false,
                canReadAttendance: false,
                canReadLeave: false,
                canReadFinance: false,
                canReadCases: false,
                repository: _Repository(),
              ),
              child: const Text('Open profile'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
    expect(find.text(HrEmployeeStrings.overview), findsWidgets);
    expect(find.text(HrEmployeeStrings.employment), findsWidgets);
    expect(find.text(HrEmployeeStrings.employmentHistory), findsNothing);
    expect(find.text(HrEmployeeStrings.attendance), findsNothing);
    expect(find.text(HrEmployeeStrings.payAndFinance), findsNothing);
    expect(find.text(HrEmployeeStrings.documents), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('employee file dialog stays accessible in compact RTL at 200%', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        locale: const Locale('ar'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showHrEmployeeFileDialog(
                  context: context,
                  staffId: 'staff-1',
                  canWrite: false,
                  repository: _Repository(),
                ),
                child: Text(HrEmployeeStrings.fileAction),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text(HrEmployeeStrings.fileAction));
    await tester.pumpAndSettle();

    expect(find.text('موظف تجريبي'), findsWidgets);
    expect(find.text(HrEmployeeStrings.employmentHistory), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hr_employee_file_compact_ar_rtl_200.png'),
    );
    final jobTitle = find.text(HrEmployeeStrings.jobTitle);
    await tester.ensureVisible(jobTitle);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(jobTitle).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(Dialog)).bottom),
      reason: 'the final employee detail remains reachable by scrolling',
    );
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('employee file dialog meets dark-theme accessibility guidance', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.dark(),
        locale: const Locale('ar'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showHrEmployeeFileDialog(
                  context: context,
                  staffId: 'staff-1',
                  canWrite: false,
                  repository: _Repository(),
                ),
                child: Text(HrEmployeeStrings.fileAction),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text(HrEmployeeStrings.fileAction));
    await tester.pumpAndSettle();
    expect(find.text('موظف تجريبي'), findsWidgets);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}

class _Repository implements HrEmployeeRepository {
  @override
  Future<HrEmployeeFile> loadEmployee(String staffId) async =>
      const HrEmployeeFile(
        staffId: 'staff-1',
        userId: 'user-1',
        fullName: 'موظف تجريبي',
        email: 'employee@example.com',
        accountStatus: 'active',
        employment: HrEmploymentDraft(
          employeeNumber: 'E-100',
          department: 'المبيعات',
          jobTitle: 'موظف',
        ),
      );

  @override
  Future<HrEmploymentDraft> saveEmployment({
    required String staffId,
    required HrEmploymentDraft employment,
  }) async => employment;
}
