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
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';

/// عينات ذهبية للمكوّنات المشتركة الحرجة — ببيانات معقّمة لا موظف حقيقي
/// فيها: «موظف تجريبي» و«Sample» فقط. لا يُعاد توليد خط الأساس لتغطية
/// تغيّر بصري غير مقصود؛ يُعاد فقط بعد قرار تصميمي مُعلن
/// (flutter test --update-goldens test/shared_components_golden_test.dart).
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

Widget _harness(Widget child, {Locale locale = const Locale('ar')}) =>
    mui.MaterialApp(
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
            alignment: AlignmentDirectional.topStart,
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
  }) async {
    tester.view.physicalSize = const Size(900, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(child, locale: locale));
    // ضختان بمده محددة: الدوّار لا يستقر أبدًا فلا يصلح pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('filter button, idle and active (ar)', (tester) async {
    await pump(
      tester,
      mui.Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminFilterButton<String>(
            filter: '',
            allLabel: 'الكل',
            allValue: '',
            options: const ['pending', 'approved'],
            optionLabel: (option) => option == 'pending' ? 'معلّق' : 'معتمد',
            onFilterChanged: (_) {},
            filterLabel: 'تصفية',
          ),
          const SizedBox(width: AppSpacing.sm),
          AdminFilterButton<String>(
            filter: 'pending',
            allLabel: 'الكل',
            allValue: '',
            options: const ['pending', 'approved'],
            optionLabel: (option) => option == 'pending' ? 'معلّق' : 'معتمد',
            onFilterChanged: (_) {},
            filterLabel: 'تصفية',
            hasActiveFilter: true,
            onClearFilter: () {},
          ),
        ],
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_filter_button.png'),
    );
  });

  testWidgets('refresh action, idle and busy (ar)', (tester) async {
    await pump(
      tester,
      mui.Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminRefreshAction(busy: false, onRefresh: () {}),
          const SizedBox(width: AppSpacing.sm),
          AdminRefreshAction(busy: true, onRefresh: () {}),
        ],
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_refresh_action.png'),
    );
  });

  testWidgets('metric cards, regular and compact one-line (ar)', (
    tester,
  ) async {
    await pump(
      tester,
      mui.Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: mui.CrossAxisAlignment.start,
        children: [
          mui.Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              mui.SizedBox(
                width: 260,
                child: AdminMetricCard(
                  label: 'إجمالي الرواتب',
                  value: '٠',
                  icon: AppIcons.coins01,
                  iconBackground: AppColor.adminAccentSurface,
                  iconColor: AppColor.adminAccent,
                  isMoney: true,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              mui.SizedBox(
                width: 220,
                child: AdminMetricCard(
                  label: 'حضور اليوم',
                  value: '١٤',
                  icon: AppIcons.checkmarkCircle01,
                  iconBackground: AppColor.trendPositiveSurface,
                  iconColor: AppColor.trendPositive,
                  compact: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_metric_cards.png'),
    );
  });

  testWidgets('status badges (ar)', (tester) async {
    await pump(
      tester,
      mui.Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminStatusBadge(label: 'معلّق', color: AppColor.adminWarning),
          const SizedBox(width: AppSpacing.sm),
          AdminStatusBadge(label: 'معتمد', color: AppColor.trendPositive),
          const SizedBox(width: AppSpacing.sm),
          AdminStatusBadge(label: 'مرفوض', color: AppColor.errorColor),
        ],
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_status_badges.png'),
    );
  });

  testWidgets('page header with filter, create and refresh actions (ar rtl)', (
    tester,
  ) async {
    await pump(
      tester,
      mui.SizedBox(
        width: 860,
        child: AdminPageHeader(
          title: 'الموارد البشرية · العينة',
          subtitle: 'ترويسة معيارية بإجراءاتها الثلاثة',
          actions: [
            AdminCreateButton(label: 'إضافة', onPressed: () {}),
            AdminFilterButton<String>(
              filter: '',
              allLabel: 'الكل',
              allValue: '',
              options: const ['pending'],
              optionLabel: (option) => option,
              onFilterChanged: (_) {},
              filterLabel: 'تصفية',
            ),
            AdminRefreshAction(busy: false, onRefresh: () {}),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_page_header_rtl.png'),
    );
  });

  testWidgets('page header with actions (en ltr)', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    await pump(
      tester,
      mui.SizedBox(
        width: 860,
        child: AdminPageHeader(
          title: 'Human resources · Sample',
          subtitle: 'Standard header with its three actions',
          actions: [
            AdminCreateButton(label: 'Add', onPressed: () {}),
            AdminFilterButton<String>(
              filter: '',
              allLabel: 'All',
              allValue: '',
              options: const ['pending'],
              optionLabel: (option) => option,
              onFilterChanged: (_) {},
              filterLabel: 'Filter',
            ),
            AdminRefreshAction(busy: false, onRefresh: () {}),
          ],
        ),
      ),
      locale: const Locale('en'),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_page_header_ltr.png'),
    );
  });

  testWidgets('header text scale stays readable at 1.3 (ar)', (tester) async {
    tester.view.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(
      tester,
      mui.SizedBox(
        width: 860,
        child: AdminPageHeader(
          title: 'الموارد البشرية · العينة',
          subtitle: 'ترويسة معيارية عند تكبير النص ١٫٣',
          actions: [
            AdminCreateButton(label: 'إضافة', onPressed: () {}),
            AdminRefreshAction(busy: false, onRefresh: () {}),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/shared_page_header_textscale.png'),
    );
  });

  test('goldens directory holds the baselines', () {
    expect(Directory('test/goldens').existsSync(), isTrue);
  });
}
