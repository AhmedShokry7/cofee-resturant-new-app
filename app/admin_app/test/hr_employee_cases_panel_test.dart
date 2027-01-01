import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/hr/employee_cases/hr_employee_case.dart';
import 'package:admin_app/features/hr/employee_cases/hr_employee_case_repository.dart';
import 'package:admin_app/features/hr/employee_cases/hr_employee_cases_cubit.dart';
import 'package:admin_app/features/hr/employee_cases/hr_employee_cases_panel.dart';

class _FakeEmployeeCaseRepository implements HrEmployeeCaseRepository {
  HrEmployeeCaseHistory history = const HrEmployeeCaseHistory(
    requestedBy: 'staff-maker',
    records: [],
  );
  int createCalls = 0;
  int resolveCalls = 0;
  String? createdType;
  String? resolutionOutcome;

  @override
  Future<HrEmployeeCaseHistory> load(String staffId) async => history;

  @override
  Future<void> create({
    required String staffId,
    required String recordType,
    required DateTime recordedOn,
    required String title,
    required String details,
    String? sourceReference,
  }) async {
    createCalls++;
    createdType = recordType;
  }

  @override
  Future<void> resolve({
    required String recordId,
    required String outcome,
    required String resolutionNote,
  }) async {
    resolveCalls++;
    resolutionOutcome = outcome;
    history = HrEmployeeCaseHistory(
      requestedBy: 'staff-checker',
      records: [_case(status: outcome, createdBy: 'staff-maker')],
    );
  }
}

HrEmployeeCaseRecord _case({
  String status = 'open',
  String createdBy = 'staff-maker',
}) => HrEmployeeCaseRecord(
  id: 'case-1',
  staffId: 'employee-1',
  recordType: 'disciplinary',
  recordedOn: DateTime(2026, 12, 21),
  title: 'Attendance review',
  details: 'Verified schedule and attendance facts.',
  sourceReference: 'Company policy A-2',
  status: status,
  resolutionNote: status == 'open' ? '' : 'Reviewed with supporting evidence.',
  createdBy: createdBy,
  createdByName: 'Record maker',
  closedBy: status == 'open' ? null : 'staff-checker',
  closedByName: status == 'open' ? null : 'Record checker',
  closedAt: status == 'open' ? null : DateTime(2026, 12, 22),
);

void main() {
  testWidgets('read-only user sees records but cannot add or close them', (
    tester,
  ) async {
    final repository = _FakeEmployeeCaseRepository()
      ..history = HrEmployeeCaseHistory(
        requestedBy: 'staff-reader',
        records: [_case()],
      );
    final cubit = HrEmployeeCasesCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeCasesPanel(
            staffId: 'employee-1',
            canWrite: false,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('hrEmployeeCase-case-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('hrEmployeeCaseCreate')), findsNothing);
    expect(
      find.byKey(const ValueKey('hrEmployeeCaseResolve-case-1')),
      findsNothing,
    );
  });

  testWidgets('maker cannot close a record they created', (tester) async {
    final repository = _FakeEmployeeCaseRepository()
      ..history = HrEmployeeCaseHistory(
        requestedBy: 'staff-maker',
        records: [_case()],
      );
    final cubit = HrEmployeeCasesCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeCasesPanel(
            staffId: 'employee-1',
            canWrite: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('A different authorized user must close this record.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('hrEmployeeCaseResolve-case-1')),
      findsNothing,
    );
  });

  testWidgets('independent reviewer records and refreshes a decision', (
    tester,
  ) async {
    final repository = _FakeEmployeeCaseRepository()
      ..history = HrEmployeeCaseHistory(
        requestedBy: 'staff-checker',
        records: [_case()],
      );
    final cubit = HrEmployeeCasesCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeCasesPanel(
            staffId: 'employee-1',
            canWrite: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final resolve = find.byKey(const ValueKey('hrEmployeeCaseResolve-case-1'));
    await tester.ensureVisible(resolve);
    await tester.pumpAndSettle();
    await tester.tap(resolve);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('hrEmployeeCaseResolutionNote')),
      'Reviewed with supporting evidence.',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('hrEmployeeCaseConfirmResolution')),
    );
    await tester.pumpAndSettle();

    expect(repository.resolveCalls, 1);
    expect(repository.resolutionOutcome, 'resolved');
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.textContaining('Record checker'), findsOneWidget);
  });

  testWidgets('creates a factual performance record through the repository', (
    tester,
  ) async {
    final repository = _FakeEmployeeCaseRepository();
    final cubit = HrEmployeeCasesCubit(repository: repository);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeCasesPanel(
            staffId: 'employee-1',
            canWrite: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('hrEmployeeCaseTitle')),
      'Quarterly review',
    );
    await tester.enterText(
      find.byKey(const ValueKey('hrEmployeeCaseDetails')),
      'Recorded milestones and review evidence.',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('hrEmployeeCaseCreate')));
    await tester.pumpAndSettle();

    expect(repository.createCalls, 1);
    expect(repository.createdType, 'performance');
  });

  testWidgets('employee case form remains accessible in compact RTL at 200%', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    final cubit = HrEmployeeCasesCubit(
      repository: _FakeEmployeeCaseRepository(),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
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
        home: Scaffold(
          body: HrEmployeeCasesPanel(
            staffId: 'employee-1',
            canWrite: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('hrEmployeeCaseTitle')), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('employee cases meet dark-theme accessibility guidance', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    final cubit = HrEmployeeCasesCubit(
      repository: _FakeEmployeeCaseRepository(),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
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
        home: Scaffold(
          body: HrEmployeeCasesPanel(
            staffId: 'employee-1',
            canWrite: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('hrEmployeeCaseTitle')), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
