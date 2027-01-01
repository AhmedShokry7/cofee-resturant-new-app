import 'package:admin_app/features/hr/obligations/hr_obligations_page.dart';
import 'package:admin_app/features/hr/obligations/hr_obligations_repository.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_compact_layout_support.dart';

class _FakeRepository implements HrObligationsRepository {
  List<Map<String, dynamic>> rows = [
    {
      'id': 'o1',
      'staff_id': 's1',
      'staff_name': 'Worker A',
      'title': 'Iqama renewal',
      'obligation_kind': 'iqama',
      'cost_responsibility': 'employer',
      'due_on': '2027-02-01',
      'status': 'planned',
      'expected_amount': 650,
    },
  ];
  Map<String, dynamic>? saved;
  @override
  Future<List<Map<String, dynamic>>> load() async => rows;
  @override
  Future<List<Map<String, dynamic>>> loadStaff() async => [
    {'staff_id': 's1', 'full_name': 'Worker A'},
  ];
  @override
  Future<void> save(Map<String, dynamic> values) async {
    saved = values;
  }
}

class _EmptyObligationsRepository extends _FakeRepository {
  @override
  Future<List<Map<String, dynamic>>> load() async => const [];
}

class _FailingObligationsRepository extends _FakeRepository {
  @override
  Future<List<Map<String, dynamic>>> load() async =>
      throw StateError('offline');
}

void main() {
  testWidgets('obligations show a helpful first-use empty state', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(
            canManage: true,
            repository: _EmptyObligationsRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No obligations recorded'), findsOneWidget);
    expect(find.textContaining('Add residency'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('obligation empty state fits compact Arabic at 200%', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrObligationsPage(
          canManage: true,
          repository: _EmptyObligationsRepository(),
        ),
        theme: ThemeClass.dark(),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('لا توجد التزامات مسجلة'), findsOneWidget);
    expect(find.textContaining('أضف موعد الإقامة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('obligations explain a load failure and offer retry', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(
            canManage: false,
            repository: _FailingObligationsRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load obligations'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load obligations'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('obligations remain usable on a narrow RTL screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: HrObligationsPage(canManage: true, repository: repo),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Iqama renewal'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Iqama renewal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('obligations reflow at 200% in dark RTL', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrObligationsPage(canManage: true, repository: _FakeRepository()),
          theme: ThemeClass.dark(),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Iqama renewal'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
    }
  });
  testWidgets('obligations fit a wide English LTR window', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: HrObligationsPage(
            canManage: true,
            repository: _FakeRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Employee obligations'), findsOneWidget);
    expect(find.text('Add obligation'), findsOneWidget);
    expect(find.textContaining('Iqama renewal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('obligations meet contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrObligationsPage(canManage: true, repository: _FakeRepository()),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
    }
  });
  testWidgets('reader sees due amount without an edit action', (tester) async {
    final repo = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(canManage: false, repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Iqama renewal'), findsOneWidget);
    expect(find.textContaining('650'), findsWidgets);
    expect(find.text('Add obligation'), findsNothing);
    await tester.tap(find.textContaining('Iqama renewal'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('due date tells the manager when an unpaid obligation is due', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    final repo = _FakeRepository();
    final today = DateTime.now();
    String asDate(DateTime value) =>
        '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    repo.rows[0]['due_on'] = asDate(today.add(const Duration(days: 1)));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(canManage: false, repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Due tomorrow'), findsOneWidget);
    expect(tester.takeException(), isNull);

    repo.rows[0]['due_on'] = asDate(today.subtract(const Duration(days: 1)));
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 day overdue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic due urgency remains readable at 200% on a compact screen', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _FakeRepository();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    repo.rows[0]['due_on'] =
        '${tomorrow.year.toString().padLeft(4, '0')}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrObligationsPage(canManage: false, repository: repo),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('غدًا'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('مستحق غدًا'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    final inThreeDays = DateTime.now().add(const Duration(days: 3));
    repo.rows[0]['due_on'] =
        '${inThreeDays.year.toString().padLeft(4, '0')}-${inThreeDays.month.toString().padLeft(2, '0')}-${inThreeDays.day.toString().padLeft(2, '0')}';
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrObligationsPage(canManage: false, repository: repo),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Iqama renewal'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('خلال ٣ أيام'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manager records an obligation for an authorized employee', (
    tester,
  ) async {
    final repo = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(canManage: true, repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add obligation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Worker A').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Medical renewal',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Expected amount'),
      '1200',
    );
    expect(
      find.textContaining('For non-Saudi workers, Article 40 assigns'),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.saved?['p_staff_id'], 's1');
    expect(repo.saved?['p_expected_amount'], 1200);
    expect(repo.saved?['p_status'], 'planned');
    expect(repo.saved?['p_cost_responsibility'], 'employer');
  });

  testWidgets('Article 40 obligation types are recorded as employer costs', (
    tester,
  ) async {
    final repo = _FakeRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(canManage: true, repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add obligation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Worker A').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return ticket after employment').last);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('For non-Saudi workers, Article 40 assigns'),
      findsOneWidget,
    );
    expect(find.text('Cost responsibility'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Return ticket',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.saved?['p_kind'], 'return_ticket');
    expect(repo.saved?['p_cost_responsibility'], 'employer');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Article 40 dialog remains usable in compact Arabic at 200%', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrObligationsPage(canManage: true, repository: _FakeRepository()),
        theme: ThemeClass.dark(),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة التزام'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الموظف').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Worker A').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('المادة 40'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('plans a fresh renewal without copying prior payment amounts', (
    tester,
  ) async {
    final repo = _FakeRepository()
      ..rows = [
        {
          'id': 'paid-cycle',
          'staff_id': 's1',
          'staff_name': 'Worker A',
          'title': 'Iqama renewal',
          'obligation_kind': 'iqama',
          'due_on': '2027-01-20',
          'paid_on': '2027-01-31',
          'coverage_months': 1,
          'status': 'paid',
          'expected_amount': 650,
          'confirmed_amount': 700,
          'paid_amount': 700,
        },
      ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrObligationsPage(canManage: true, repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Plan next renewal'));
    await tester.pumpAndSettle();

    expect(find.text('2027-02-28'), findsOneWidget);
    expect(
      find.textContaining('previous cycle amount is not copied'),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repo.saved?['p_id'], isNull);
    expect(repo.saved?['p_staff_id'], 's1');
    expect(repo.saved?['p_due_on'], '2027-02-28');
    expect(repo.saved?['p_expected_amount'], isNull);
    expect(repo.saved?['p_paid_amount'], isNull);
    expect(repo.saved?['p_status'], 'planned');
    expect(repo.rows, hasLength(1));
  });

  testWidgets('obligations desktop visual baseline in English light theme', (
    tester,
  ) async {
    await loadHrVisualFonts(tester);
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: HrObligationsPage(
            canManage: true,
            repository: _FakeRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(HrObligationsPage),
      matchesGoldenFile('goldens/hr_obligations_desktop_en_light.png'),
    );
  });
}
