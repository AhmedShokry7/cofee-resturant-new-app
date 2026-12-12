import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/shared/widgets/db_image_network.dart';

void main() {
  testWidgets(
    'web images share one factory and keep per-view URL and fit parameters',
    (tester) async {
      final imageWidgets = List<Widget>.generate(
        2,
        (index) => SizedBox(
          width: 80,
          height: 80,
          child: DbNetworkImageImpl(
            url:
                'data:image/svg+xml,%3Csvg xmlns="http://www.w3.org/2000/svg" '
                'viewBox="0 0 1 1"%3E%3C/svg%3E#$index',
            fit: index.isEven ? BoxFit.cover : BoxFit.contain,
            alignment: Alignment.center,
            iconSize: 24,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Wrap(children: imageWidgets)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final views = tester
          .widgetList<HtmlElementView>(find.byType(HtmlElementView))
          .toList();
      expect(views, hasLength(2));
      expect(views.map((view) => view.viewType).toSet(), {'db-network-image'});
      expect(
        views.map((view) => (view.creationParams! as Map)['url']).toSet(),
        hasLength(2),
      );
      expect(views.first.creationParams, containsPair('objectFit', 'cover'));
      expect(views[1].creationParams, containsPair('objectFit', 'contain'));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(find.byType(HtmlElementView), findsNothing);
    },
    skip: !kIsWeb,
  );
}
