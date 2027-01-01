import 'package:admin_app/features/hr/costs/hr_cost_page.dart';
import 'package:admin_app/features/hr/costs/hr_cost_repository.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_compact_layout_support.dart';

class _FakeCosts implements HrCostRepository {
  @override
  Future<List<Map<String, dynamic>>> load(DateTime asOf) async => [
    {
      'staff_id': 's1',
      'staff_name': 'Worker A',
      'basic_salary': 2500,
      'allowances': 300,
      'housing_rent_share': 1200,
      'asset_monthly_depreciation': 100,
      'upcoming_renewals_monthly_reserve': 54.17,
      'monthly_planning_total': 4154.17,
      'complete': true,
    },
    {
      'staff_id': 's2',
      'staff_name': 'Worker B',
      'basic_salary': null,
      'allowances': null,
      'housing_rent_share': 0,
      'asset_monthly_depreciation': 0,
      'upcoming_renewals_monthly_reserve': 0,
      'monthly_planning_total': null,
      'complete': false,
    },
  ];
}

class _EmptyCosts implements HrCostRepository {
  @override
  Future<List<Map<String, dynamic>>> load(DateTime asOf) async => const [];
}

class _FailingCosts implements HrCostRepository {
  @override
  Future<List<Map<String, dynamic>>> load(DateTime asOf) async =>
      throw StateError('offline');
}

class _ForeignCurrencyCosts implements HrCostRepository {
  @override
  Future<List<Map<String, dynamic>>> load(DateTime asOf) async => [
    {
      'staff_id': 'usd-worker',
      'staff_name': 'USD Worker',
      'currency_code': 'USD',
      'basic_salary': 3000,
      'allowances': 0,
      'housing_rent_share': 600,
      'asset_monthly_depreciation': 0,
      'upcoming_renewals_monthly_reserve': 100,
      'monthly_planning_total': null,
      'complete': false,
    },
  ];
}

void main() {
  testWidgets('costs explain the empty state without implying zero cost', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrCostPage(repository: _EmptyCosts())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No cost data available'), findsOneWidget);
    expect(find.text('0.00 SAR'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cost empty state fits compact Arabic at 200%', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrCostPage(repository: _EmptyCosts()),
        theme: ThemeClass.dark(),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('لا توجد بيانات تكلفة متاحة'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('لا توجد بيانات تكلفة متاحة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('costs explain a load failure and offer retry', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrCostPage(repository: _FailingCosts())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load employee costs'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load employee costs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows cost components and missing salary', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrCostPage(repository: _FakeCosts())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Worker A'), findsOneWidget);
    expect(find.text('4,154.17 SAR'), findsOneWidget);
    expect(find.text('Assigned asset depreciation'), findsNWidgets(2));
    expect(find.textContaining('Salary is missing'), findsOneWidget);
  });

  testWidgets('foreign-currency salary is never labeled SAR', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrCostPage(repository: _ForeignCurrencyCosts())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3,000.00 USD'), findsOneWidget);
    expect(find.text('0.00 USD'), findsOneWidget);
    expect(find.text('3,000.00 SAR'), findsNothing);
    expect(find.text('600.00 SAR'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('foreign currency remains readable in compact Arabic RTL', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrCostPage(repository: _ForeignCurrencyCosts()),
        theme: ThemeClass.dark(),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('USD Worker'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('USD'), findsNWidgets(3));
    expect(find.textContaining('ر.س'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
  testWidgets('cost page fits compact RTL with enlarged text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HrCostPage(repository: _FakeCosts())),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Worker A'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Worker A'), findsOneWidget);
  });

  testWidgets('cost page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        hrCompactRtlTestApp(HrCostPage(repository: _FakeCosts())),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
    }
  });
  testWidgets('cost page reflows at 200% in dark RTL', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        hrCompactRtlTestApp(
          HrCostPage(repository: _FakeCosts()),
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
  testWidgets('cost page fits a wide English LTR window', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(body: HrCostPage(repository: _FakeCosts())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Employee costs'), findsOneWidget);
    expect(
      find.textContaining('combined totals are available only in SAR'),
      findsOneWidget,
    );
    expect(find.byTooltip('Choose cost date'), findsOneWidget);
    expect(find.text('Worker A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('costs desktop visual baseline in English light theme', (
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
        home: Scaffold(body: HrCostPage(repository: _FakeCosts())),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(HrCostPage),
      matchesGoldenFile('goldens/hr_costs_desktop_en_light.png'),
    );
  });
}
