import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/catalog/admin_catalog_snapshot.dart';
import 'package:admin_app/core/catalog/catalog_data.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_category.dart';
import 'package:admin_app/core/models/admin_product.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_data_dialog.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_records.dart';

/// قراءة الكتالوج التي تملأ قائمتي الهدف: الرفض فيها حالةٌ تختلف عن «لا
/// منتجات»، والحوار كان يسوّي الاثنين في قائمةٍ فارغة.
class _CatalogFake implements CatalogData {
  _CatalogFake({
    this.refuse = false,
    this.products = const [],
    this.categories = const [],
  });

  final bool refuse;
  final List<AdminProduct> products;
  final List<AdminCategory> categories;
  int loads = 0;

  @override
  Future<AdminCatalogSnapshot> loadCatalog({
    String? branchId,
    int? limit,
    int offset = 0,
    String? search,
  }) {
    loads++;
    if (refuse) return Future<AdminCatalogSnapshot>.error(StateError('401'));
    return Future.value(
      AdminCatalogSnapshot(products: products, categories: categories),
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

  testWidgets('رفض الكتالوج يقول ذلك ولا يُعرض كقائمة خالية', (tester) async {
    final catalog = _CatalogFake(refuse: true);
    await _pumpDialog(tester, catalog);

    expect(find.text(S.couldNotLoadProducts), findsOneWidget);
    expect(find.widgetWithText(TextButton, S.retry), findsOneWidget);
    expect(catalog.loads, 1);

    await tester.tap(find.widgetWithText(TextButton, S.retry));
    await tester.pumpAndSettle();

    // إعادة المحاولة قراءةٌ جديدة، لا رسالةٌ تُعاد طباعتها.
    expect(catalog.loads, 2);
  });

  testWidgets('فراغٌ بعد قراءةٍ ناجحة لا يُسمّى فشلًا', (tester) async {
    await _pumpDialog(tester, _CatalogFake());

    expect(find.text(S.noProductsFound), findsOneWidget);
    expect(find.textContaining(S.couldNotLoadProducts), findsNothing);
    expect(find.widgetWithText(TextButton, S.retry), findsNothing);
  });

  testWidgets('قائمة منتجات محتوى البانر لا تُحجب بمرشح تصنيف منفصل', (
    tester,
  ) async {
    final catalog = _CatalogFake(
      products: const [
        AdminProduct(
          id: 'coffee',
          nameAr: 'قهوة',
          nameEn: 'Coffee',
          sku: 'COF-1',
          slug: 'coffee',
          basePrice: 35,
          categoryId: 'category-a',
          categoryNameAr: 'ساخن',
          categoryNameEn: 'Hot',
        ),
      ],
      categories: const [
        AdminCategory(id: 'category-a', nameAr: 'ساخن', nameEn: 'Hot'),
      ],
    );
    await _pumpDialog(tester, catalog);

    expect(find.text('Coffee'), findsWidgets);
    expect(find.text('Product category'), findsNothing);
    expect(find.text('Hot'), findsWidgets);
  });

  testWidgets('شبكة البانرات تعرض ست بطاقات في الصف الواسع', (tester) async {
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
      6,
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
