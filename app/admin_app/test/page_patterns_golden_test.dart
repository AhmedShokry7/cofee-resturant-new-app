import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_trend_chart.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_harness.dart';

/// عينات ذهبية لأنماط تركيب الصفحات المعتمدة (docs/design_system.md §5):
/// هيكل السجلات واللوحة والتفاصيل، كلٌّ منها بعرض ضيق وعريض كي تُرصد
/// الكسور الاستجابية بصريًا لا بالنص فقط.
void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));

  testWidgets('directory page pattern, narrow and wide (ar)', (tester) async {
    Widget pattern() => mui.SingleChildScrollView(
      child: mui.Column(
        crossAxisAlignment: mui.CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'نمط السجلات · عيّنة',
            subtitle: 'الترويسة تحمل التصفية والإضافة والتحديث',
            actions: [
              AdminCreateButton(label: 'إضافة', onPressed: () {}),
              AdminFilterButton<String>(
                filter: '',
                allLabel: 'الكل',
                allValue: '',
                options: const ['pending'],
                optionLabel: (o) => o,
                onFilterChanged: (_) {},
                filterLabel: 'تصفية',
              ),
              AdminRefreshAction(busy: false, onRefresh: () {}),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AdminMetricCard(
                  label: 'مقياس أول',
                  value: '١٤',
                  icon: AppIcons.checkmarkCircle01,
                  iconBackground: AppColor.trendPositiveSurface,
                  iconColor: AppColor.trendPositive,
                  compact: true,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AdminMetricCard(
                  label: 'مقياس ثانٍ',
                  value: '٠',
                  icon: AppIcons.cancel01,
                  iconBackground: AppColor.trendNegativeSurface,
                  iconColor: AppColor.trendNegative,
                  compact: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AdminDirectoryPanel(
            child: mui.Column(
              children: [
                for (final name in const [
                  'موظف تجريبي',
                  'عيّنة معقّمة',
                  'عيّنة ثانية',
                ])
                  mui.Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: mui.Row(
                      children: [
                        AdminStatusBadge(
                          label: 'معتمد',
                          color: AppColor.trendPositive,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(name)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    await pumpGolden(tester, mui.SizedBox(width: 620, child: pattern()));
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/pattern_directory_narrow.png'),
    );

    await pumpGolden(
      tester,
      mui.SizedBox(width: 1100, child: pattern()),
      width: 1200,
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/pattern_directory_wide.png'),
    );
  });

  testWidgets('dashboard page pattern with metrics and chart (ar)', (
    tester,
  ) async {
    Widget pattern() => mui.SingleChildScrollView(
      child: mui.Column(
        crossAxisAlignment: mui.CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: 'نمط اللوحة · عيّنة',
            subtitle: 'مقاييس ثم رسم ثم لوحتان',
            actions: [AdminRefreshAction(busy: false, onRefresh: () {})],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AdminMetricCard(
                  label: 'إجمالي',
                  value: '١,٢٣٤',
                  icon: AppIcons.coins01,
                  iconBackground: AppColor.adminAccentSurface,
                  iconColor: AppColor.adminAccent,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AdminMetricCard(
                  label: 'مكتمل',
                  value: '٥٦٧',
                  icon: AppIcons.checkmarkCircle01,
                  iconBackground: AppColor.trendPositiveSurface,
                  iconColor: AppColor.trendPositive,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: AppDimensions.trendChartHeight + 40,
            child: AdminTrendChart(
              points: const [
                AdminTrendPoint(label: '١', value: 4),
                AdminTrendPoint(label: '٢', value: 8),
                AdminTrendPoint(label: '٣', value: 5),
                AdminTrendPoint(label: '٤', value: 9),
              ],
            ),
          ),
        ],
      ),
    );

    await pumpGolden(tester, mui.SizedBox(width: 620, child: pattern()));
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/pattern_dashboard_narrow.png'),
    );

    await pumpGolden(
      tester,
      mui.SizedBox(width: 1100, child: pattern()),
      width: 1200,
    );
    await expectLater(
      find.byType(mui.MaterialApp),
      matchesGoldenFile('goldens/pattern_dashboard_wide.png'),
    );
  });
}
