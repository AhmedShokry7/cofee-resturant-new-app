import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/catalog/admin_catalog_snapshot.dart';
import 'package:admin_app/core/catalog/catalog_data.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_data_dialog.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_records.dart';

class _CatalogFake implements CatalogData {
  @override
  Future<AdminCatalogSnapshot> loadCatalog({
    String? branchId,
    int? limit,
    int offset = 0,
    String? search,
  }) {
    return Future.value(
      const AdminCatalogSnapshot(products: [], categories: []),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

const AdminBanner _banner = AdminBanner(
  id: 'b1',
  titleAr: 'عرض الشتاء',
  titleEn: 'Winter offer',
  imageUrl: 'https://example.com/b.png',
  targetType: 'product',
  sortOrder: 3,
);

Future<void> _pumpDialog(WidgetTester tester, CatalogData catalog) async {
  tester.view.physicalSize = const Size(1200, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: BannerDataDialog(
          initialBanner: _banner,
          catalog: catalog,
          onSave: (_) async {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('نموذج البانر لا يعرض قسم اختيار محتوى المنتجات والتصنيفات', (
    tester,
  ) async {
    await _pumpDialog(tester, _CatalogFake());

    expect(find.text('Banner page content'), findsNothing);
    expect(find.text('محتوى صفحة البانر'), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.text('Include whole categories (optional)'), findsNothing);
    expect(find.text('تصنيفات كاملة (اختياري)'), findsNothing);
  });

  testWidgets('معاينة الصورة تحافظ على هدف لمس يسهل الوصول إليه', (
    tester,
  ) async {
    await _pumpDialog(tester, _CatalogFake());

    expect(tester.getSize(find.byType(ClipRRect).first).height, 220);
    final imageButtons = tester.widgetList<IconButton>(find.byType(IconButton));
    expect(imageButtons, hasLength(1));
    expect(tester.getSize(find.byType(IconButton).first), const Size(48, 48));
  });

  testWidgets('شبكة البانرات تعرض أربع بطاقات في الصف الواسع', (tester) async {
    tester.view.physicalSize = const Size(1800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1700,
            height: 800,
            child: BannerRecords(
              banners: List<AdminBanner>.generate(
                6,
                (index) => AdminBanner(
                  id: 'b$index',
                  titleAr: 'بانر $index',
                  titleEn: 'Banner $index',
                  imageUrl: '',
                  targetType: 'none',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Banner 0'), findsOneWidget);
    expect(find.text('Banner 5'), findsOneWidget);
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect(
      (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      4,
    );
  });

  testWidgets('بطاقة البانر تطبع الهدف والترتيب بالعربية', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 240,
            child: BannerRecords(banners: const <AdminBanner>[_banner]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('نوع الهدف: منتج'), findsOneWidget);
    expect(find.textContaining('ترتيب العرض: ٣'), findsOneWidget);
    expect(find.textContaining('Type:'), findsNothing);
  });
}
