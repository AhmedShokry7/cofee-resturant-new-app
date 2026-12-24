import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/shared/widgets/page_tabs.dart';
import 'package:new_coffee/core/theme/app_icons.dart';

void main() {
  for (final rtl in [false, true]) {
    for (final width in [320.0, 900.0]) {
      testWidgets('tap and swipe stay in sync at $width / rtl=$rtl', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: const Scaffold(
                body: SwipeTabs(
                  labels: ['One', 'Two', 'Three'],
                  children: [
                    Center(child: Text('first panel')),
                    Center(child: Text('second panel')),
                    EmptyState(icon: AppIcons.repeat, title: 'third panel'),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(TabBarView),
          Offset((rtl ? 1 : -1) * width * 0.8, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('second panel').hitTestable(), findsOneWidget);
        expect(tester.widget<PageTabs>(find.byType(PageTabs)).selectedIndex, 1);
        await tester.tap(find.text('Three'));
        await tester.pumpAndSettle();
        expect(find.text('third panel').hitTestable(), findsOneWidget);
        await tester.drag(
          find.byType(TabBarView),
          Offset((rtl ? -1 : 1) * width * 0.8, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('second panel').hitTestable(), findsOneWidget);
        expect(tester.widget<PageTabs>(find.byType(PageTabs)).selectedIndex, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('switching tabs keeps vertical scroll position', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeTabs(
            labels: const ['List', 'Empty'],
            children: [
              ListView.builder(
                controller: scroll,
                itemCount: 100,
                itemBuilder: (_, i) =>
                    SizedBox(height: 60, child: Text('Item $i')),
              ),
              const EmptyState(icon: AppIcons.repeat, title: 'Nothing here'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();
    final before = scroll.offset;
    await tester.tap(find.text('Empty'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(scroll.offset, closeTo(before, 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Arabic tabs allow large text without clipping', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SwipeTabs(
                labels: ['الباقات', 'المنتجات', 'السابقة'],
                children: [Text('A'), Text('B'), Text('C')],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('السابقة'));
    await tester.pumpAndSettle();
    expect(tester.widget<PageTabs>(find.byType(PageTabs)).selectedIndex, 2);
    expect(tester.takeException(), isNull);
  });
}
