import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';

const _output = 'test/screenshots/customer-ui-direction-preview-review.png';

void main() {
  testWidgets('capture brand-aligned customer flow concept', (tester) async {
    await _loadBrandFonts();
    tester.view.physicalSize = const Size(1620, 900);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: _PreviewBoard(),
        ),
      ),
    );
    // The board includes animated image decoding and scrollable showcases;
    // a fixed settling window prevents perpetual tickers from stalling the
    // visual capture while still allowing the first frame to complete.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final layoutErrors = <Object>[];
    Object? layoutError;
    while ((layoutError = tester.takeException()) != null) {
      layoutErrors.add(layoutError!);
    }
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('preview-board')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(_output).writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    tester.view.reset();
    expect(
      layoutErrors.length,
      0,
      reason: 'Rendered layout should not overflow.',
    );
  }, tags: 'preview_artifact');
}

Future<void> _loadBrandFonts() async {
  final family = FontLoader(AppFontFamily.primary)
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  await family.load();
  final icons = FontLoader('packages/hugeicons/HgiStrokeRounded')
    ..addFont(
      rootBundle.load(
        'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
      ),
    );
  await icons.load();
}

class _PreviewBoard extends StatelessWidget {
  const _PreviewBoard();

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: const Key('preview-board'),
    child: ColoredBox(
      color: const Color(0xffeef0ee),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 16, 32, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تطوير تجربة تطبيق العميل',
                        style: AppFonts.semiBold20(context),
                      ),
                      Text(
                        'معاينة اتجاه بصري — الأخضر والخط والهوية الحالية',
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.textSecondary),
                      ),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColor.cardSurface,
                    border: Border.all(color: AppColor.borderColor),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text(
                      'تصوّر للمراجعة · لم يُنفّذ',
                      style: AppFonts.medium12(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Expanded(
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  Expanded(child: _Phone(screen: _PreviewScreen.home)),
                  SizedBox(width: 14),
                  Expanded(child: _Phone(screen: _PreviewScreen.catalog)),
                  SizedBox(width: 14),
                  Expanded(child: _Phone(screen: _PreviewScreen.product)),
                  SizedBox(width: 14),
                  Expanded(child: _Phone(screen: _PreviewScreen.cart)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _PreviewScreen { home, catalog, product, cart }

class _Phone extends StatelessWidget {
  const _Phone({required this.screen});
  final _PreviewScreen screen;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xff171918),
      borderRadius: BorderRadius.circular(30),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22182020),
          blurRadius: 16,
          offset: Offset(0, 5),
        ),
      ],
    ),
    padding: const EdgeInsets.all(7),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: AppColor.background,
        child: Column(
          children: [
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  Text('9:41', style: AppFonts.medium10(context)),
                  const Spacer(),
                  const Icon(Icons.signal_cellular_alt, size: 13),
                  const SizedBox(width: 3),
                  const Icon(Icons.wifi, size: 13),
                  const SizedBox(width: 3),
                  const Icon(Icons.battery_full, size: 15),
                ],
              ),
            ),
            Expanded(child: _ScreenContent(screen: screen)),
          ],
        ),
      ),
    ),
  );
}

class _ScreenContent extends StatelessWidget {
  const _ScreenContent({required this.screen});
  final _PreviewScreen screen;

  @override
  Widget build(BuildContext context) => switch (screen) {
    _PreviewScreen.home => const _HomePreview(),
    _PreviewScreen.catalog => const _CatalogPreview(),
    _PreviewScreen.product => const _ProductPreview(),
    _PreviewScreen.cart => const _CartPreview(),
  };
}

class _HomePreview extends StatelessWidget {
  const _HomePreview();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
        child: Row(
          children: [
            Icon(AppIcons.gift, color: AppColor.primaryColor, size: 22),
            const SizedBox(width: 7),
            Text(
              '٥ نقاط',
              style: AppFonts.medium12(context)
                  .copyWith(color: AppColor.primaryColor),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'مساء الخير',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.of(
                      context,
                      size: 11,
                    ).copyWith(color: AppColor.textSecondary),
                  ),
                  Text(
                    'ماذا تريد اليوم؟',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.semiBold18(context),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(AppIcons.notification, color: AppColor.primaryColor, size: 23),
          ],
        ),
      ),
      const _Search(text: 'ابحث عن قهوتك المفضّلة...'),
      const _ChipRow(labels: ['الكل', 'قهوة باردة', 'قهوة ساخنة', 'حلويات']),
      Container(
        height: 124,
        margin: const EdgeInsets.fromLTRB(13, 7, 13, 12),
        decoration: BoxDecoration(
          color: AppColor.primaryColor,
          borderRadius: BorderRadius.circular(AppRadius.r18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              left: -10,
              top: -5,
              bottom: -15,
              width: 155,
              child: Image.asset(
                'assets/images/product.png',
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              right: 14,
              top: 13,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'اختيار الباريستا',
                    style: AppFonts.of(
                      context,
                      size: 11,
                    ).copyWith(color: Colors.white70),
                  ),
                  Text(
                    'لحظتك تستحق\nقهوة مميزة',
                    style: AppFonts.semiBold18(context)
                        .copyWith(color: Colors.white, height: 1.3),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'اكتشف القائمة  ←',
                    style: AppFonts.of(
                      context,
                      size: 11,
                      weight: AppFontWeights.medium,
                    ).copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const _ProductStrip(title: 'الأكثر طلبًا'),
      const SizedBox(height: 7),
      const _ProductStrip(title: 'جرّب شيئًا جديدًا'),
      const Spacer(),
      const _BottomNav(active: 0),
    ],
  );
}

class _CatalogPreview extends StatelessWidget {
  const _CatalogPreview();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 9),
        child: Row(
          children: [
            Icon(AppIcons.search, color: AppColor.primaryColor),
            const Spacer(),
            Text('قائمتنا', style: AppFonts.semiBold20(context)),
          ],
        ),
      ),
      const _Search(text: 'ابحث عن مشروبك...'),
      const _ChipRow(labels: ['الكل', 'قهوة ساخنة', 'قهوة باردة']),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 9),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text('مختارات اليوم', style: AppFonts.semiBold18(context)),
        ),
      ),
      Expanded(
        child: GridView.count(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          crossAxisCount: 2,
          crossAxisSpacing: 9,
          mainAxisSpacing: 10,
          childAspectRatio: .69,
          children: const [
            _ProductCard(),
            _ProductCard(),
            _ProductCard(),
            _ProductCard(),
          ],
        ),
      ),
      const _BottomNav(active: 1),
    ],
  );
}

class _ProductPreview extends StatelessWidget {
  const _ProductPreview();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/product.png',
                fit: BoxFit.cover,
              ),
            ),
            const Positioned(
              top: 12,
              right: 12,
              child: _RoundAction(icon: AppIcons.backLine),
            ),
            const Positioned(
              top: 12,
              left: 12,
              child: _RoundAction(icon: AppIcons.favourite),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 90,
              child: ColoredBox(
                color: AppColor.cardSurface.withValues(alpha: .96),
              ),
            ),
            Positioned(
              right: 17,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'لاتيه كراميل مملح',
                    style: AppFonts.semiBold20(context),
                  ),
                  Text(
                    '☆ ٤٫٩  ·  ٨٦ تقييمًا',
                    style: AppFonts.medium12(context)
                        .copyWith(color: AppColor.primaryColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(17, 13, 17, 8),
          children: [
            Text(
              'إسبريسو متوازن مع الحليب ولمسة كراميل ناعمة، يُحضّر طازجًا حسب اختيارك.',
              style: AppFonts.of(
                context,
                size: 13,
              ).copyWith(color: AppColor.textSecondary, height: 1.5),
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 10),
            _OptionSection(
              title: 'درجة الحرارة',
              choices: const ['بارد', 'ساخن'],
            ),
            const SizedBox(height: 10),
            _OptionSection(
              title: 'حجم المشروب',
              choices: const ['صغير', 'وسط', 'كبير'],
            ),
            const SizedBox(height: 10),
            _OptionSection(
              title: 'إضافات',
              choices: const ['حليب شوفان', 'جرعة إسبريسو'],
            ),
          ],
        ),
      ),
      const _ActionFooter(price: '٢٢٫٠٠ ر.س', label: 'أضف إلى السلة'),
    ],
  );
}

class _CartPreview extends StatelessWidget {
  const _CartPreview();
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 4),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text('سلّتك', style: AppFonts.semiBold20(context)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text(
            'راجع طلبك قبل المتابعة',
            style: AppFonts.regular12(context)
                .copyWith(color: AppColor.textSecondary),
          ),
        ),
      ),
      const _CartLine(
        name: 'لاتيه كراميل مملح',
        size: 'وسط · بارد',
        price: '٢٢٫٠٠',
      ),
      const _CartLine(
        name: 'لاتيه إسباني مثلج',
        size: 'كبير · بارد',
        price: '١٨٫٠٠',
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(15, 13, 15, 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            border: Border.all(color: AppColor.borderColor),
            borderRadius: BorderRadius.circular(AppRadius.r12),
          ),
          child: Row(
            children: [
              Text(
                'إضافة',
                style: AppFonts.medium12(context)
                    .copyWith(color: AppColor.primaryColor),
              ),
              const Spacer(),
              Text(
                'لديك رمز خصم؟',
                style: AppFonts.regular12(context)
                    .copyWith(color: AppColor.textSecondary),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(15),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColor.surfaceColor,
            border: Border.all(color: AppColor.borderColor),
            borderRadius: BorderRadius.circular(AppRadius.r16),
          ),
          child: Column(
            children: [
              const _SummaryRow(label: 'المجموع الفرعي', value: '٤٠٫٠٠ ر.س'),
              const _SummaryRow(label: 'التوصيل', value: 'يُحسب لاحقًا'),
              const Divider(height: 16),
              _SummaryRow(label: 'الإجمالي', value: '٤٠٫٠٠ ر.س', bold: true),
            ],
          ),
        ),
      ),
      const Spacer(),
      const _ActionFooter(label: 'متابعة إلى الدفع'),
    ],
  );
}

class _Search extends StatelessWidget {
  const _Search({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    height: 42,
    decoration: BoxDecoration(
      color: AppColor.lightGreyColor,
      borderRadius: BorderRadius.circular(AppRadius.r12),
    ),
    child: Row(
      children: [
        Icon(AppIcons.search, size: 19, color: AppColor.greyColor),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.regular12(context)
                .copyWith(color: AppColor.textSecondary),
          ),
        ),
      ],
    ),
  );
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.labels});
  final List<String> labels;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: labels.length,
      separatorBuilder: (_, _) => const SizedBox(width: 7),
      itemBuilder: (context, i) => DecoratedBox(
        decoration: BoxDecoration(
          color: i == 0 ? AppColor.primaryColor : AppColor.lightGreyColor,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          child: Text(
            labels[i],
            style: AppFonts.of(context, size: 11, weight: AppFontWeights.medium)
                .copyWith(
                  color: i == 0 ? AppColor.whiteColor : AppColor.textSecondary,
                ),
          ),
        ),
      ),
    ),
  );
}

class _ProductStrip extends StatelessWidget {
  const _ProductStrip({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(15, 2, 15, 8),
        child: Row(
          children: [
            Text(
              'عرض الكل',
              style: AppFonts.of(
                context,
                size: 11,
                weight: AppFontWeights.medium,
              ).copyWith(color: AppColor.primaryColor),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.of(
                  context,
                  size: 15,
                  weight: AppFontWeights.semiBold,
                ),
              ),
            ),
          ],
        ),
      ),
      SizedBox(
        height: 166,
        child: ListView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          children: const [
            _ProductCard(compact: true),
            SizedBox(width: 9),
            _ProductCard(compact: true),
          ],
        ),
      ),
    ],
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: compact ? 150 : null,
    child: Container(
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        border: Border.all(color: AppColor.borderColor),
        borderRadius: BorderRadius.circular(AppRadius.r14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Image.asset('assets/images/product.png', fit: BoxFit.cover),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'لاتيه كراميل مملح',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.semiBold12(context),
                ),
                Text(
                  'مشروبات مميزة · ☆ ٤٫٩',
                  style: AppFonts.regular10(context)
                      .copyWith(color: AppColor.textSecondary),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const _AddCircle(),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        '٢٢٫٠٠ ر.س',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.semiBold12(context)
                            .copyWith(color: AppColor.primaryColor),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _AddCircle extends StatelessWidget {
  const _AddCircle();
  @override
  Widget build(BuildContext context) => Container(
    width: 29,
    height: 29,
    decoration: BoxDecoration(
      color: AppColor.primaryColor,
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.add, color: AppColor.whiteColor, size: 19),
  );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.active});
  final int active;
  @override
  Widget build(BuildContext context) {
    const labels = ['الرئيسية', 'التصنيفات', 'السلة', 'المفضلة', 'حسابي'];
    const icons = [
      AppIcons.home,
      AppIcons.grid,
      AppIcons.cart,
      AppIcons.favourite,
      AppIcons.settings,
    ];
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        border: Border(top: BorderSide(color: AppColor.borderColor)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icons[i],
                    size: 19,
                    color: i == active
                        ? AppColor.primaryColor
                        : AppColor.greyColor,
                  ),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: AppFonts.regular10(context).copyWith(
                      color: i == active
                          ? AppColor.primaryColor
                          : AppColor.greyColor,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OptionSection extends StatelessWidget {
  const _OptionSection({required this.title, required this.choices});
  final String title;
  final List<String> choices;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(title, style: AppFonts.semiBold14(context)),
      const SizedBox(height: 7),
      Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          for (var i = 0; i < choices.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: i == 0 ? AppColor.primarySoft : AppColor.cardSurface,
                border: Border.all(
                  color: i == 0 ? AppColor.primaryColor : AppColor.borderColor,
                ),
                borderRadius: BorderRadius.circular(AppRadius.r10),
              ),
              child: Text(
                choices[i],
                style:
                    AppFonts.of(
                      context,
                      size: 11,
                      weight: AppFontWeights.medium,
                    ).copyWith(
                      color: i == 0
                          ? AppColor.primaryColor
                          : AppColor.textSecondary,
                    ),
              ),
            ),
        ],
      ),
    ],
  );
}

class _CartLine extends StatelessWidget {
  const _CartLine({
    required this.name,
    required this.size,
    required this.price,
  });
  final String name, size, price;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColor.borderColor)),
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.r10),
          child: Image.asset(
            'assets/images/product.png',
            width: 63,
            height: 63,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.semiBold12(context),
              ),
              Text(
                size,
                style: AppFonts.regular10(context)
                    .copyWith(color: AppColor.textSecondary),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('−'),
                  SizedBox(width: 10),
                  Text('١'),
                  SizedBox(width: 10),
                  Icon(
                    Icons.add_circle_outline,
                    size: 17,
                    color: AppColor.primaryColor,
                  ),
                ],
              ),
            ],
          ),
        ),
        Text(
          '$price ر.س',
          style: AppFonts.of(
            context,
            size: 11,
            weight: AppFontWeights.semiBold,
          ).copyWith(color: AppColor.primaryColor),
        ),
      ],
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });
  final String label, value;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(
          label,
          style:
              (bold
                      ? AppFonts.of(
                          context,
                          size: 13,
                          weight: AppFontWeights.semiBold,
                        )
                      : AppFonts.of(context, size: 11))
                  .copyWith(
                    color: bold ? AppColor.textPrimary : AppColor.textSecondary,
                  ),
        ),
        const Spacer(),
        Text(
          value,
          style:
              (bold
                      ? AppFonts.of(
                          context,
                          size: 13,
                          weight: AppFontWeights.semiBold,
                        )
                      : AppFonts.of(
                          context,
                          size: 11,
                          weight: AppFontWeights.medium,
                        ))
                  .copyWith(
                    color: bold ? AppColor.textPrimary : AppColor.textSecondary,
                  ),
        ),
      ],
    ),
  );
}

class _ActionFooter extends StatelessWidget {
  const _ActionFooter({this.price, required this.label});
  final String? price;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 13),
    decoration: BoxDecoration(
      color: AppColor.cardSurface,
      border: Border(top: BorderSide(color: AppColor.borderColor)),
    ),
    child: Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: () {},
            child: Text(
              label,
              style: AppFonts.of(
                context,
                size: 13,
                weight: AppFontWeights.semiBold,
              ),
            ),
          ),
        ),
        if (price != null) ...[
          const SizedBox(width: 10),
          Text(
            price!,
            style: AppFonts.semiBold14(context)
                .copyWith(color: AppColor.primaryColor),
          ),
        ],
      ],
    ),
  );
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon});
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: AppColor.cardSurface,
      shape: BoxShape.circle,
      border: Border.all(color: AppColor.borderColor),
    ),
    child: Icon(icon, size: 18, color: AppColor.textPrimary),
  );
}
