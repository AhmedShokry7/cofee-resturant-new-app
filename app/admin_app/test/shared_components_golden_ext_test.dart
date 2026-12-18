import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart'
    hide AdminErrorBanner;
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_error_banner.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_read_only_hint.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';

/// توسّعة التغطية الذهبية: حالات الحواف التي تنكسر أولًا — الترويسة
/// الضيقة والعريضة، التسميات الطويلة، الأرقام الكبيرة والصفر، حالات
/// الخطأ والتعطيل، وقشرة الحوار في نافذة ضيقة. بيانات معقّمة كليًا.
Future<void> _loadFonts() async {
  final fontLoader = FontLoader('IBM Plex Sans Arabic')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  await fontLoader.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  await (FontLoader('packages/hugeicons/HgiStrokeRounded')..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      ))
      .load();
}

Widget _harness(
  Widget child, {
  Locale locale = const Locale('ar'),
  double width = 900,
}) => mui.MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: ThemeClass.light(),
  locale: locale,
  supportedLocales: const [Locale('ar'), Locale('en')],
  localizationsDelegates: mui.GlobalMaterialLocalizations.delegates,
  home: mui.Scaffold(
    backgroundColor: AppColor.adminSubtle,
    body: mui.Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: mui.Align(
        alignment: mui.AlignmentDirectional.topStart,
        child: child,
      ),
    ),
  ),
);

void main() {
  setUpAll(_loadFonts);
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Locale locale = const Locale('ar'),
    double width = 900,
  }) async {
    tester.view.physicalSize = Size(width, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(child, locale: locale, width: width));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('empty, error and read-only states (ar)', (tester) async {
    await pump(
      tester,
      mui.Column(
        mainAxisSize: mui.MainAxisSize.min,
        crossAxisAlignment: mui.CrossAxisAlignment.stretch,
        children: [
          const AdminEmptyState(
            icon: AppIcons.coins01,
            message: 'لا سجلات بعد · العيّنة',
          ),
          const SizedBox(height: AppSpacing.md),
          AdminInlineError(message: 'تعذّر تحميل البيانات', onRetry: () {}),
          const SizedBox(height: AppSpacing.md),
          const AdminErrorBanner(
            message: 'فشل نهائي برسالة تقنية',
            icon: AppIcons.cancel01,
          ),
          const SizedBox(height: AppSpacing.md),
          const AdminReadOnlyHint(message: 'قراءة فقط — لا صلاحية تعديل'),
        ],
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_states.png'),
    );
  });

  testWidgets('page header wraps cleanly at a narrow desktop width (ar)', (
    tester,
  ) async {
    await pump(
      tester,
      mui.SizedBox(
        width: 560,
        child: AdminPageHeader(
          title: 'الموارد البشرية · عيّنة',
          subtitle: 'ترويسة ضيقة بإجراءات كثيرة',
          actions: [
            AdminCreateButton(label: 'إضافة تسوية جديدة', onPressed: () {}),
            AdminFilterButton<String>(
              filter: 'pending',
              allLabel: 'الكل',
              allValue: '',
              options: const ['pending'],
              optionLabel: (o) => o,
              onFilterChanged: (_) {},
              filterLabel: 'تصفية',
              hasActiveFilter: true,
              onClearFilter: () {},
            ),
            AdminRefreshAction(busy: false, onRefresh: () {}),
          ],
        ),
      ),
      width: 640,
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_header_narrow.png'),
    );
  });

  testWidgets('page header at a large desktop width (ar)', (tester) async {
    await pump(
      tester,
      mui.SizedBox(
        width: 1200,
        child: AdminPageHeader(
          title: 'الموارد البشرية · عيّنة',
          subtitle: 'ترويسة عريضة — الإجراءات كلها على سطر العنوان',
          actions: [
            AdminCreateButton(label: 'إضافة', onPressed: () {}),
            AdminRefreshAction(busy: false, onRefresh: () {}),
          ],
        ),
      ),
      width: 1300,
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_header_large.png'),
    );
  });

  testWidgets('metric cards: long label, large value and zero (ar)', (
    tester,
  ) async {
    await pump(
      tester,
      mui.Column(
        mainAxisSize: mui.MainAxisSize.min,
        children: [
          mui.SizedBox(
            width: 300,
            child: AdminMetricCard(
              label: 'تسمية طويلة جدًا تمتد فوق سطر البطاقة المدمجة',
              value: '١٤',
              icon: AppIcons.calendar01,
              iconBackground: AppColor.adminAccentSurface,
              iconColor: AppColor.adminAccent,
              compact: true,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          mui.SizedBox(
            width: 300,
            child: AdminMetricCard(
              label: 'إجمالي الرواتب',
              value: '١٢٣,٤٥٦٫٧٨',
              icon: AppIcons.coins01,
              iconBackground: AppColor.adminAccentSurface,
              iconColor: AppColor.adminAccent,
              isMoney: true,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          mui.SizedBox(
            width: 300,
            child: AdminMetricCard(
              label: 'الصفر العربي يقاس المقروئية',
              value: '٠',
              icon: AppIcons.cancel01,
              iconBackground: AppColor.trendNegativeSurface,
              iconColor: AppColor.trendNegative,
            ),
          ),
        ],
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_metric_extremes.png'),
    );
  });

  testWidgets('dialog chrome stays composed in a narrow window (ar)', (
    tester,
  ) async {
    await pump(
      tester,
      mui.SizedBox(
        width: 420,
        child: mui.Column(
          mainAxisSize: mui.MainAxisSize.min,
          children: [
            AdminDialogHeader(title: 'عنوان حوار طويل نسبيًا', onClose: () {}),
            mui.Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'نص العينة داخل الحوار الضيق — المحتوى يلتفّ ولا يُقصّ.',
                style: TextStyle(
                  fontSize: AppFontSizes.size12,
                  color: AppColor.adminBody,
                ),
              ),
            ),
            AdminDialogFooter(
              saving: false,
              onCancel: () {},
              onSave: () {},
              saveKey: const Key('golden-save'),
              saveLabel: 'حفظ',
              savingLabel: 'جارٍ الحفظ…',
            ),
          ],
        ),
      ),
      width: 480,
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_dialog_narrow.png'),
    );
  });

  testWidgets('badges and active filter (en ltr)', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    await pump(
      tester,
      mui.Column(
        mainAxisSize: mui.MainAxisSize.min,
        crossAxisAlignment: mui.CrossAxisAlignment.start,
        children: [
          mui.Row(
            mainAxisSize: mui.MainAxisSize.min,
            children: [
              AdminStatusBadge(label: 'Pending', color: AppColor.adminWarning),
              const SizedBox(width: AppSpacing.sm),
              AdminStatusBadge(
                label: 'Approved',
                color: AppColor.trendPositive,
              ),
              const SizedBox(width: AppSpacing.sm),
              AdminStatusBadge(label: 'Rejected', color: AppColor.errorColor),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AdminFilterButton<String>(
            filter: 'approved',
            allLabel: 'All',
            allValue: '',
            options: const ['pending', 'approved'],
            optionLabel: (o) => o == 'pending' ? 'Pending' : 'Approved',
            onFilterChanged: (_) {},
            filterLabel: 'Filter',
            hasActiveFilter: true,
            onClearFilter: () {},
          ),
        ],
      ),
      locale: const Locale('en'),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_badges_filter_ltr.png'),
    );
  });

  test('goldens directory holds the baselines', () {
    expect(Directory('test/goldens').existsSync(), isTrue);
  });
}
