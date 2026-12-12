import 'dart:io';

import 'package:material_ui/material_ui.dart' show RouteSettings;
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/navigation/app_route_generator.dart';
import 'package:new_coffee/core/preview/preview_page_routes.dart';
import 'package:new_coffee/features/home/presentation/views/see_all_products_page.dart';
import 'package:new_coffee/main_preview.dart' show PreviewApp;

void main() {
  test('preview entrypoint compiles with typed preview route handling', () {
    expect(const PreviewApp(), isNotNull);
  });
  test('all-products preview route resolves with typed arguments', () {
    final route = AppRouteGenerator.onGenerateRoute(
      RouteSettings(
        name: SeeAllProductsPage.routeName,
        arguments: const SeeAllProductsArgs(
          title: 'All products',
          products: [],
        ),
      ),
    );
    expect(route, isNotNull);
    expect(
      AppRouteGenerator.onGenerateRoute(
        RouteSettings(name: SeeAllProductsPage.routeName),
      ),
      isNull,
    );
  });
  test('every fixed-route editor page is routable in preview', () {
    final source = File(
      'app/admin_app/lib/features/visual_editor/domain/visual_editor_models.dart',
    ).readAsStringSync();
    final start = source.indexOf('class EditorPages {');
    final end = source.indexOf('static EditorPage? findById', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));

    final editorPageIds = RegExp(r"pageId:\s*'([^']+)'")
        .allMatches(source.substring(start, end))
        .map((match) => match.group(1)!)
        .toSet();
    // Product details requires a real ProductModel argument; it is editable
    // but deliberately isn't opened by guessing a fake object in the preview.
    expect(editorPageIds.difference(previewPageRoutes.keys.toSet()), {
      'product_details',
    });
    expect(previewPageRoutes.keys.toSet().difference(editorPageIds), isEmpty);
    expect(previewPageRoutes['see_all_products'], SeeAllProductsPage.routeName);

    expect(
      previewPageRoutes.values.toSet(),
      everyElement(
        isIn({
          ...AppRoutes.routes.keys,
          '/splash',
          SeeAllProductsPage.routeName,
        }),
      ),
    );
  });
}
