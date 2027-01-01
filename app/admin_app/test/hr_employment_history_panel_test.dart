import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_change.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_history_panel.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_history_repository.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';

void main() {
  testWidgets('shows an explicit empty employment history state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmploymentHistoryPanel(
            staffId: 'staff-1',
            repository: _Repository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(HrEmployeeStrings.historyEmpty), findsOneWidget);
  });

  testWidgets('shows effective date, actor and field changes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmploymentHistoryPanel(
            staffId: 'staff-1',
            repository: _Repository(
              rows: <HrEmploymentChange>[
                HrEmploymentChange(
                  id: 'change-1',
                  effectiveOn: DateTime(2025, 3, 4),
                  recordedAt: DateTime(2025, 3, 5, 10, 30),
                  eventType: 'employment_terms_saved',
                  beforeValues: const <String, Object?>{
                    'department': 'Cafe',
                    'job_title': 'Crew',
                  },
                  afterValues: const <String, Object?>{
                    'department': 'Operations',
                    'job_title': 'Lead',
                    'employment_type': 'full_time',
                    'employment_status': 'active',
                    'employee_number': 'E-15',
                  },
                  actorName: 'HR Manager',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('2025-03-04'), findsOneWidget);
    expect(find.textContaining('HR Manager'), findsOneWidget);
    expect(find.textContaining('Cafe → Operations'), findsOneWidget);
    expect(find.textContaining('Crew → Lead'), findsOneWidget);
  });

  testWidgets('offers retry after a history read fails', (tester) async {
    final repository = _Repository()..failNext = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmploymentHistoryPanel(
            staffId: 'staff-1',
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(HrEmployeeStrings.historyLoadFailed), findsOneWidget);
    await tester.tap(find.text(HrEmployeeStrings.retry));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
    expect(find.text(HrEmployeeStrings.historyEmpty), findsOneWidget);
  });

  testWidgets('history remains readable in compact RTL at 200%', (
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
          body: HrEmploymentHistoryPanel(
            staffId: 'staff-1',
            repository: _Repository(
              rows: <HrEmploymentChange>[
                HrEmploymentChange(
                  id: 'change-1',
                  effectiveOn: DateTime(2025, 3, 4),
                  recordedAt: DateTime(2025, 3, 5, 10, 30),
                  eventType: 'employment_terms_saved',
                  beforeValues: const <String, Object?>{
                    'department': 'Cafe',
                    'job_title': 'Crew',
                  },
                  afterValues: const <String, Object?>{
                    'department': 'Operations',
                    'job_title': 'Lead',
                    'employment_type': 'full_time',
                    'employment_status': 'active',
                    'employee_number': 'E-15',
                  },
                  actorName: 'HR Manager',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-03-04'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('employment history meets dark-theme accessibility guidance', (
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
          body: HrEmploymentHistoryPanel(
            staffId: 'staff-1',
            repository: _Repository(
              rows: <HrEmploymentChange>[
                HrEmploymentChange(
                  id: 'change-1',
                  effectiveOn: DateTime(2025, 3, 4),
                  recordedAt: DateTime(2025, 3, 5, 10, 30),
                  eventType: 'employment_terms_saved',
                  beforeValues: const <String, Object?>{
                    'department': 'Cafe',
                    'job_title': 'Crew',
                  },
                  afterValues: const <String, Object?>{
                    'department': 'Operations',
                    'job_title': 'Lead',
                    'employment_type': 'full_time',
                    'employment_status': 'active',
                    'employee_number': 'E-15',
                  },
                  actorName: 'HR Manager',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-03-04'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}

class _Repository implements HrEmploymentHistoryRepository {
  _Repository({this.rows = const <HrEmploymentChange>[]});

  final List<HrEmploymentChange> rows;
  bool failNext = false;
  int calls = 0;

  @override
  Future<List<HrEmploymentChange>> load(String staffId) async {
    calls++;
    if (failNext) {
      failNext = false;
      throw Exception('permission denied');
    }
    return rows;
  }
}
