import 'package:admin_app/features/hr/housing/hr_housing_page.dart';
import 'package:admin_app/features/hr/housing/hr_housing_repository.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_compact_layout_support.dart';

class _FakeHousing implements HrHousingRepository {
  Map<String, dynamic>? siteSaved;
  Map<String, dynamic>? assignment;
  @override
  Future<List<Map<String, dynamic>>> load() async => [
    {
      'id': 'site-1',
      'branch_id': 'branch-1',
      'name': 'Workers residence',
      'address': 'Riyadh',
      'monthly_rent': 1200,
      'rent_due_day': 1,
      'lease_starts_on': '2026-01-01',
      'lease_ends_on': null,
      'capacity': 2,
      'occupants': [
        {
          'id': 'occ-1',
          'staff_id': 'staff-1',
          'full_name': 'Worker A',
          'starts_on': '2026-06-01',
        },
      ],
    },
  ];
  @override
  Future<List<Map<String, dynamic>>> branches() async => [
    {'branch_id': 'branch-1', 'name_ar': 'الفرع', 'name_en': 'Branch'},
  ];
  @override
  Future<List<Map<String, dynamic>>> staff() async => [
    {'staff_id': 'staff-2', 'full_name': 'Worker B', 'branch_id': 'branch-1'},
  ];
  @override
  Future<void> saveSite(Map<String, dynamic> values) async {
    siteSaved = values;
  }

  @override
  Future<void> assign(Map<String, dynamic> values) async {
    assignment = values;
  }

  @override
  Future<void> end(String id, DateTime date) async {}
}

class _EmptyHousing implements HrHousingRepository {
  @override
  Future<List<Map<String, dynamic>>> load() async => const [];
  @override
  Future<List<Map<String, dynamic>>> branches() async => const [];
  @override
  Future<List<Map<String, dynamic>>> staff() async => const [];
  @override
  Future<void> saveSite(Map<String, dynamic> values) async {}
  @override
  Future<void> assign(Map<String, dynamic> values) async {}
  @override
  Future<void> end(String id, DateTime date) async {}
}

class _FailingHousing extends _EmptyHousing {
  @override
  Future<List<Map<String, dynamic>>> load() async =>
      throw StateError('offline');
}

void main() {
  testWidgets('housing explains the empty state', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrHousingPage(canManage: true, repository: _EmptyHousing()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No housing sites recorded'), findsOneWidget);
    expect(find.text('Add housing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('housing empty state fits compact Arabic at 200%', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrHousingPage(canManage: true, repository: _EmptyHousing()),
        theme: ThemeClass.dark(),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('لا توجد عقارات مسجلة'), findsOneWidget);
    expect(find.text('إضافة سكن'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('housing explains a load failure and offers retry', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrHousingPage(canManage: false, repository: _FailingHousing()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load housing'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load housing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reader sees rent and occupancy without management actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrHousingPage(canManage: false, repository: _FakeHousing()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Workers residence'), findsOneWidget);
    expect(find.textContaining('1/2'), findsOneWidget);
    expect(find.text('Add housing'), findsNothing);
    expect(find.text('Assign employee'), findsNothing);
  });
  testWidgets('housing clarifies rent day and lease end', (tester) async {
    final repo = _FakeHousing();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrHousingPage(canManage: false, repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Rent due: Day 1 of each month'),
      findsOneWidget,
    );
    expect(find.textContaining('Lease ends: Open-ended'), findsOneWidget);
    expect(find.textContaining('Occupancy started:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('manager can assign a scoped employee', (tester) async {
    final repo = _FakeHousing();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrHousingPage(canManage: true, repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assign employee'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Worker B').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.assignment?['p_staff_id'], 'staff-2');
    expect(repo.assignment?['p_site_id'], 'site-1');
  });
  testWidgets('housing page fits compact RTL with enlarged text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: HrHousingPage(canManage: true, repository: _FakeHousing()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('housing page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrHousingPage(canManage: true, repository: _FakeHousing()),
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
  testWidgets('housing page reflows at 200% in dark RTL', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrHousingPage(canManage: true, repository: _FakeHousing()),
          theme: ThemeClass.dark(),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Worker A'),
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
  testWidgets('housing page fits a wide English LTR window', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: HrHousingPage(canManage: true, repository: _FakeHousing()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Employee housing'), findsOneWidget);
    expect(find.text('Add housing'), findsOneWidget);
    expect(find.text('Workers residence'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('housing desktop visual baseline in English light theme', (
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
          body: HrHousingPage(canManage: true, repository: _FakeHousing()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(HrHousingPage),
      matchesGoldenFile('goldens/hr_housing_desktop_en_light.png'),
    );
  });
}
