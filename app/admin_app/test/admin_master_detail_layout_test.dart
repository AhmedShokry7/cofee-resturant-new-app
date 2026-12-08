import 'package:admin_app/shared/widgets/admin_master_detail_layout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget host(double width) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: width,
        child: const AdminMasterDetailLayout(
          listPane: SizedBox(key: ValueKey('list'), height: 80),
          detailPane: SizedBox(key: ValueKey('detail'), height: 80),
        ),
      ),
    ),
  );

  testWidgets('stacks list and detail on a narrow viewport', (tester) async {
    await tester.pumpWidget(host(360));
    final list = tester.getRect(find.byKey(const ValueKey('list')));
    final detail = tester.getRect(find.byKey(const ValueKey('detail')));

    expect(detail.top, greaterThan(list.bottom));
    expect(detail.width, list.width);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses side-by-side panes on a wide viewport', (tester) async {
    await tester.pumpWidget(host(1280));
    final list = tester.getRect(find.byKey(const ValueKey('list')));
    final detail = tester.getRect(find.byKey(const ValueKey('detail')));

    expect(detail.left, greaterThan(list.right));
    expect(detail.top, list.top);
    expect(tester.takeException(), isNull);
  });
}
