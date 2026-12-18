import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  Future<void> pumpButton(
    WidgetTester tester, {
    required String filter,
    required ValueChanged<String> onFilterChanged,
    bool hasActiveFilter = false,
    VoidCallback? onClearFilter,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AdminFilterButton<String>(
              filter: filter,
              allLabel: 'All',
              allValue: '',
              options: const ['pending', 'approved'],
              optionLabel: (option) => switch (option) {
                'pending' => 'Pending',
                'approved' => 'Approved',
                _ => option,
              },
              onFilterChanged: onFilterChanged,
              filterLabel: 'Filter records',
              hasActiveFilter: hasActiveFilter,
              onClearFilter: onClearFilter,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the shared filter surface with its icon', (
    tester,
  ) async {
    await pumpButton(tester, filter: '', onFilterChanged: (_) {});
    expect(find.text('Filter'), findsOneWidget);
    expect(find.byType(AdminToolbarSurface), findsOneWidget);
    expect(find.byIcon(AppIcons.filter), findsOneWidget);
  });

  testWidgets('shows no clear button while the filter is inactive', (
    tester,
  ) async {
    await pumpButton(tester, filter: '', onFilterChanged: (_) {});
    expect(find.byTooltip('Clear filters'), findsNothing);
  });

  testWidgets('clear button appears only while a filter is active', (
    tester,
  ) async {
    var cleared = false;
    await pumpButton(
      tester,
      filter: 'pending',
      onFilterChanged: (_) {},
      hasActiveFilter: true,
      onClearFilter: () => cleared = true,
    );
    final clear = find.byTooltip('Clear filters');
    expect(clear, findsOneWidget);
    await tester.tap(clear);
    expect(cleared, isTrue);
  });

  testWidgets('menu lists the all option first then every option with a tick '
      'on the selected one', (tester) async {
    await pumpButton(tester, filter: 'pending', onFilterChanged: (_) {});
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();

    expect(find.text('All'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    // العلامة تحت الخيار المعتمد وحده: القائمة تعرض ثلاثة صفوف، واحد منها
    // يحمل علامة الاختيار.
    expect(
      find.byIcon(AppIcons.tick01),
      findsOneWidget,
      reason: 'the tick marks only the selected option',
    );
  });

  testWidgets('selecting an option reports it to the page', (tester) async {
    String? selected;
    await pumpButton(
      tester,
      filter: '',
      onFilterChanged: (value) => selected = value,
    );
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approved'));
    await tester.pumpAndSettle();

    expect(selected, 'approved');
  });

  testWidgets('selecting the all option reports the all value', (tester) async {
    String? selected = 'pending';
    await pumpButton(
      tester,
      filter: 'pending',
      onFilterChanged: (value) => selected = value,
      hasActiveFilter: true,
      onClearFilter: () {},
    );
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();

    expect(selected, '');
  });
}
