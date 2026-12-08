import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart'
    hide AdminErrorBanner;
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_error_banner.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_labeled_value.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_progress_bar.dart';
import 'package:admin_app/shared/widgets/admin_read_only_hint.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_segmented_control.dart';
import 'package:admin_app/shared/widgets/admin_selection_checkbox.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';
import 'package:admin_app/shared/widgets/admin_trend_chart.dart';
import 'package:admin_app/shared/widgets/custom_btn.dart';
import 'package:admin_app/shared/widgets/custom_text_form_field.dart';

/// كتالوج المكوّنات التطويري — أداة تطوير لا تدخل الإنتاج.
///
/// التشغيل: `flutter run -t lib/dev_gallery.dart` (ويندو/ويب).
/// الملف غير مُشار إليه من `main.dart` فلا يدخل حزمة الإطلاق إطلاقًا،
/// ولا يكرّر المكوّنات: يعرض المستخدَم المشترك نفسه من مكانه.
///
/// أشرطة العلوّ: ثيم فاتح/داكن، لغة عربي/إنجليزي، تكبير نص 1.0/1.3.
void main() => runApp(const DevGalleryApp());

class DevGalleryApp extends StatefulWidget {
  const DevGalleryApp({super.key});

  @override
  State<DevGalleryApp> createState() => _DevGalleryAppState();
}

class _DevGalleryAppState extends State<DevGalleryApp> {
  bool dark = false;
  bool arabic = true;
  bool bigText = false;
  bool reducedMotion = false;
  AppDensity density = AppDensity.standard;

  @override
  Widget build(BuildContext context) {
    // الكتالوج أداة تطوير قائمة بذاتها، وتحويل اللغة هنا هو عمل debugSet
    // نفسه — فالتحذير مبرّر وموجّه بأدوات الاختبار.
    // ignore: invalid_use_of_visible_for_testing_member
    AppLocale.instance.debugSet(
      arabic ? AppLanguage.arabic : AppLanguage.english,
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark
          ? ThemeClass.dark(density: density)
          : ThemeClass.light(density: density),
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(bigText ? 1.3 : 1.0),
          disableAnimations: reducedMotion,
        ),
        child: child!,
      ),
      home: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          backgroundColor: dark ? AppColor.darkSurface : AppColor.adminSubtle,
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _controls(),
              const _Section('Typography · الخطوط'),
              _surface(Builder(builder: (context) => _typography(context))),
              const _Section('Colors · الألوان الدلالية'),
              _surface(_colors()),
              const _Section('Icons · الأيقونات (16–20px)'),
              _surface(_icons()),
              const _Section('Buttons · الأزرار'),
              _surface(_buttons()),
              const _Section('Form controls · الحقول والمبدّلات'),
              _surface(_forms()),
              const _Section(
                'Toolbar: search / filter / refresh · شريط الأدوات',
              ),
              _surface(_toolbar()),
              const _Section('Page header · ترويسة الصفحة'),
              _surface(_pageHeader()),
              const _Section('Metric cards · بطاقات المقاييس'),
              _surface(_metrics()),
              const _Section('Status badges · شارات الحالة'),
              _surface(_badges()),
              const _Section('Dialog chrome · قشرة الحوار'),
              _surface(_dialogChrome()),
              const _Section('States: loading / empty / error · الحالات'),
              _surface(_states()),
              const _Section('Enterprise table · جدول البيانات'),
              _surface(_table()),
              const _Section('Charts · الرسوم'),
              _surface(_charts()),
              const _Section('Motion · الحركة'),
              _surface(_motion()),
              const _Section('Page patterns · أنماط تركيب الصفحات'),
              _surface(_pagePatterns()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      AdminSegmentedControl(
        options: const ['فاتح', 'داكن'],
        selected: dark ? 'داكن' : 'فاتح',
        onChanged: (_) => setState(() => dark = !dark),
      ),
      AdminSegmentedControl(
        options: const ['عربي', 'EN'],
        selected: arabic ? 'عربي' : 'EN',
        onChanged: (_) => setState(() => arabic = !arabic),
      ),
      AdminSegmentedControl(
        options: const ['نص ١٫٠', 'نص ١٫٣'],
        selected: bigText ? 'نص ١٫٣' : 'نص ١٫٠',
        onChanged: (_) => setState(() => bigText = !bigText),
      ),
      AdminSegmentedControl(
        options: const ['مدمج', 'قياسي', 'مريح'],
        selected: _densityLabel(density),
        onChanged: (value) => setState(() {
          density = switch (value) {
            'مدمج' => AppDensity.compact,
            'مريح' => AppDensity.comfortable,
            _ => AppDensity.standard,
          };
        }),
      ),
      AdminSegmentedControl(
        options: const ['حركة', 'تقليل الحركة'],
        selected: reducedMotion ? 'تقليل الحركة' : 'حركة',
        onChanged: (_) => setState(() => reducedMotion = !reducedMotion),
      ),
    ],
  );

  String _densityLabel(AppDensity value) => switch (value) {
    AppDensity.compact => 'مدمج',
    AppDensity.standard => 'قياسي',
    AppDensity.comfortable => 'مريح',
  };

  Widget _surface(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: ShapeDecoration(
      color: dark ? AppColor.darkSurfaceContainer : AppColor.whiteColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(
          color: dark ? AppColor.darkBorder : AppColor.adminRowBorder,
        ),
      ),
    ),
    child: child,
  );

  Widget _typography(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final styles = <(String, TextStyle?)>[
      ('Display Large', textTheme.displayLarge),
      ('Display Medium', textTheme.displayMedium),
      ('Display Small', textTheme.displaySmall),
      ('Headline Large', textTheme.headlineLarge),
      ('Headline Medium', textTheme.headlineMedium),
      ('Headline Small', textTheme.headlineSmall),
      ('Title Large', textTheme.titleLarge),
      ('Title Medium', textTheme.titleMedium),
      ('Title Small', textTheme.titleSmall),
      ('Body Large', textTheme.bodyLarge),
      ('Body Medium', textTheme.bodyMedium),
      ('Body Small', textTheme.bodySmall),
      ('Label Large', textTheme.labelLarge),
      ('Label Medium', textTheme.labelMedium),
      ('Label Small', textTheme.labelSmall),
    ];
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: styles
          .map(
            (sample) => SizedBox(
              width: 190,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sample.$1, style: textTheme.labelSmall),
                  Text(
                    'عربي · Admin · ١٢٣',
                    style: sample.$2?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  TextStyle _style(double size) => TextStyle(
    fontSize: size,
    fontWeight: AppFontWeights.semiBold,
    color: dark ? AppColor.darkText : AppColor.adminHeading,
  );

  Widget _colors() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      _swatch('adminAccent', AppColor.adminAccent),
      _swatch('trendPositive', AppColor.trendPositive),
      _swatch('trendNegative', AppColor.trendNegative),
      _swatch('adminWarning', AppColor.adminWarning),
      _swatch('adminInfo', AppColor.adminInfo),
      _swatch('errorColor', AppColor.errorColor),
      _swatch('adminMuted', AppColor.adminMuted),
      _swatch('adminHeading', AppColor.adminHeading),
    ],
  );

  Widget _swatch(String name, Color color) => SizedBox(
    width: 150,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 36,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
        Text(name, style: _style(AppFontSizes.size10)),
      ],
    ),
  );

  Widget _icons() => Wrap(
    spacing: AppSpacing.lg,
    children: [
      for (final (name, icon) in <(String, IconData)>[
        ('filter', AppIcons.filter),
        ('refresh', AppIcons.refresh),
        ('search', AppIcons.search01),
        ('calendar', AppIcons.calendar01),
        ('tick', AppIcons.tick01),
        ('cancel', AppIcons.cancel01),
        ('coins', AppIcons.coins01),
        ('userGroup', AppIcons.userGroup),
      ])
        Column(
          children: [
            AppIcon(icon, size: AppSizes.px18, color: AppColor.adminAccent),
            Text(name, style: _style(AppFontSizes.size9_5)),
          ],
        ),
    ],
  );

  Widget _buttons() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      AdminCreateButton(label: 'إضافة', onPressed: () {}),
      CustomBtn(text: 'أساسي', onPressed: () {}),
      CustomBtn(text: 'ثانوي', onPressed: () {}, variant: BtnVariant.secondary),
      CustomBtn(
        text: 'مُحدَّد',
        onPressed: () {},
        variant: BtnVariant.outlined,
      ),
      CustomBtn(
        text: 'حُذف',
        onPressed: () {},
        variant: BtnVariant.destructive,
      ),
      const CustomBtn(text: 'معطّل', enabled: false),
      const CustomBtn(text: 'جارٍ…', isLoading: true),
      AdminToolbarButton(
        label: 'زر شريط',
        icon: AppIcons.filter,
        onPressed: () {},
      ),
      AdminToolbarButton(
        label: 'نشط',
        icon: AppIcons.tick01,
        onPressed: () {},
        active: true,
      ),
      const AdminReadOnlyHint(message: 'قراءة فقط — لا صلاحية تعديل'),
    ],
  );

  Widget _forms() => Column(
    children: [
      CustomTextFormField(
        controller: TextEditingController(),
        label: 'اسم الموظف',
        hint: 'موظف تجريبي',
      ),
      const SizedBox(height: AppSpacing.sm),
      CustomTextFormField(
        controller: TextEditingController(),
        label: 'مبلغ تجريبي (رقم)',
        hint: '٠',
        keyboardType: TextInputType.number,
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.sm,
        children: [
          AdminSelectionCheckBox(checked: true, onTap: () {}),
          AdminSelectionCheckBox(checked: false, onTap: () {}),
        ],
      ),
    ],
  );

  Widget _toolbar() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      SizedBox(
        width: 240,
        child: AdminSearchField(
          controller: TextEditingController(),
          onChanged: (_) {},
          hintText: 'ابحث…',
        ),
      ),
      AdminFilterButton<String>(
        filter: '',
        allLabel: 'الكل',
        allValue: '',
        options: const ['pending', 'approved'],
        optionLabel: (o) => o == 'pending' ? 'معلّق' : 'معتمد',
        onFilterChanged: (_) {},
        filterLabel: 'تصفية',
      ),
      AdminFilterButton<String>(
        filter: 'pending',
        allLabel: 'الكل',
        allValue: '',
        options: const ['pending', 'approved'],
        optionLabel: (o) => o == 'pending' ? 'معلّق' : 'معتمد',
        onFilterChanged: (_) {},
        filterLabel: 'تصفية',
        hasActiveFilter: true,
        onClearFilter: () {},
      ),
      AdminRefreshAction(busy: false, onRefresh: () {}),
      AdminRefreshAction(busy: true, onRefresh: () {}),
    ],
  );

  Widget _pageHeader() => AdminPageHeader(
    title: 'الموارد البشرية · عيّنة',
    subtitle: 'الترويسة المعيارية: عنوان، تصفية، إضافة، تحديث',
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
  );

  Widget _metrics() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      SizedBox(
        width: 260,
        child: AdminMetricCard(
          label: 'إجمالي الرواتب',
          value: '١١,٥٠٠',
          icon: AppIcons.coins01,
          iconBackground: AppColor.adminAccentSurface,
          iconColor: AppColor.adminAccent,
          isMoney: true,
        ),
      ),
      SizedBox(
        width: 260,
        child: AdminMetricCard(
          label: 'حضور اليوم',
          value: '١٤',
          icon: AppIcons.checkmarkCircle01,
          iconBackground: AppColor.trendPositiveSurface,
          iconColor: AppColor.trendPositive,
        ),
      ),
      SizedBox(
        width: 260,
        child: AdminMetricCard(
          label: 'غياب',
          value: '٠',
          icon: AppIcons.cancel01,
          iconBackground: AppColor.trendNegativeSurface,
          iconColor: AppColor.trendNegative,
        ),
      ),
      SizedBox(
        width: 260,
        child: AdminMetricCard(
          label: 'مدمجة بسطر واحد',
          value: '١٤',
          icon: AppIcons.calendar01,
          iconBackground: AppColor.adminAccentSurface,
          iconColor: AppColor.adminAccent,
          compact: true,
        ),
      ),
    ],
  );

  Widget _badges() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      AdminStatusBadge(label: 'معلّق', color: AppColor.adminWarning),
      AdminStatusBadge(label: 'معتمد', color: AppColor.trendPositive),
      AdminStatusBadge(label: 'مرفوض', color: AppColor.errorColor),
      AdminStatusBadge(label: 'مغلق', color: AppColor.adminMuted),
    ],
  );

  Widget _dialogChrome() => Column(
    children: [
      AdminDialogHeader(title: 'عنوان الحوار', onClose: () {}),
      Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: AdminLabeledValue(
          label: 'الموظف',
          child: Text(
            'موظف تجريبي',
            style: TextStyle(
              fontSize: AppFontSizes.size13,
              fontWeight: AppFontWeights.semiBold,
              color: dark ? AppColor.darkText : AppColor.adminBody,
            ),
          ),
        ),
      ),
      AdminDialogFooter(
        saving: false,
        onCancel: () {},
        onSave: () {},
        saveKey: const Key('gallery-save'),
        saveLabel: 'حفظ',
        savingLabel: 'جارٍ الحفظ…',
      ),
    ],
  );

  Widget _states() => Column(
    children: [
      const AdminEmptyState(icon: AppIcons.coins01, message: 'لا سجلات بعد'),
      const SizedBox(height: AppSpacing.sm),
      AdminInlineError(message: 'تعذّر تحميل البيانات', onRetry: () {}),
      const SizedBox(height: AppSpacing.sm),
      const AdminErrorBanner(
        message: 'فشل نهائي مع خطأ تقني مرفق',
        icon: AppIcons.cancel01,
      ),
      const SizedBox(height: AppSpacing.sm),
      AdminProgressBar(value: .4),
    ],
  );

  Widget _table() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      columns: const [
        DataColumn(label: Text('الطلب · Order')),
        DataColumn(label: Text('العميل · Customer')),
        DataColumn(label: Text('الحالة · Status')),
        DataColumn(label: Text('المجموع · Total'), numeric: true),
      ],
      rows: [
        DataRow(
          cells: [
            const DataCell(Text('NC-2048')),
            const DataCell(
              Text('محمود السالم · Mahmoud Al-Salem', maxLines: 2),
            ),
            DataCell(
              AdminStatusBadge(
                label: 'مدفوع · Paid',
                color: AppColor.trendPositive,
              ),
            ),
            const DataCell(Text('١٤٨٫٥٠ SAR')),
          ],
        ),
        const DataRow(
          cells: [
            DataCell(Text('NC-2047')),
            DataCell(Text('فرع حي النخيل · Al-Nakheel branch')),
            DataCell(Text('معلّق · Pending')),
            DataCell(Text('٧٢٫٠٠ SAR')),
          ],
        ),
      ],
    ),
  );

  Widget _charts() => SizedBox(
    height: AppDimensions.trendChartHeight + 40,
    child: AdminTrendChart(
      points: const [
        AdminTrendPoint(label: '١', value: 3),
        AdminTrendPoint(label: '٢', value: 7),
        AdminTrendPoint(label: '٣', value: 4),
        AdminTrendPoint(label: '٤', value: 9),
        AdminTrendPoint(label: '٥', value: 6),
      ],
    ),
  );

  Widget _motion() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'المدد: fast ١٦٠ms · normal ٢٠٠ms · smooth ٣٠٠ms · deliberate ٣٥٠ms',
        style: _style(AppFontSizes.size11),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'المنحنيات: emphasized = easeOutCubic · standard = easeOut — '
        'كلها عبر AppMotion لا Duration/Curves الحرفية.',
        style: _style(AppFontSizes.size11),
      ),
    ],
  );

  /// أنماط تركيب الصفحات المعتمدة — هيكل عظمي لكل نمط صفحة حتى لا
  /// يخترع كل ميزة ترتيبها الخاص. الأنماط موثّقة في
  /// docs/design_system.md §4، وهذا عرض حيّ لها.
  Widget _pagePatterns() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _patternLabel('نمط السجلات: ترويسة ← شريط أدوات ← مقاييس ← لوحة سجلات'),
      _patternDirectory(),
      const SizedBox(height: AppSpacing.lg),
      _patternLabel('نمط اللوحة: مقاييس ← رسم ← لوحتان جانبيتان'),
      _patternDashboard(),
      const SizedBox(height: AppSpacing.lg),
      _patternLabel('نمط التفاصيل: قائمة يسار ← لوحة تفاصيل يمين'),
      _patternMasterDetail(),
    ],
  );

  Widget _patternLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(text, style: _style(AppFontSizes.size11)),
  );

  Widget _patternDirectory() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: 'نمط السجلات',
        subtitle: 'الترويسة تحمل التصفية والإضافة والتحديث',
        actions: [
          AdminCreateButton(label: 'إضافة', onPressed: () {}),
          AdminRefreshAction(busy: false, onRefresh: () {}),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          Expanded(
            child: AdminMetricCard(
              label: 'مقياس',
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
              label: 'مقياس',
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
      AdminDirectoryPanel(child: _patternRows()),
    ],
  );

  Widget _patternRows() => Column(
    children: [
      for (final name in const ['موظف تجريبي', 'عيّنة معقّمة'])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              AdminStatusBadge(label: 'معتمد', color: AppColor.trendPositive),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(name, style: _style(AppFontSizes.size12))),
            ],
          ),
        ),
    ],
  );

  Widget _patternDashboard() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
  );

  Widget _patternMasterDetail() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(width: 260, child: AdminDirectoryPanel(child: _patternRows())),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        child: AdminDirectoryPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('لوحة التفاصيل', style: _style(AppFontSizes.size13)),
              const SizedBox(height: AppSpacing.sm),
              AdminLabeledValue(
                label: 'الحالة',
                child: AdminStatusBadge(
                  label: 'معلّق',
                  color: AppColor.adminWarning,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpacing.md),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: AppFontWeights.bold,
      ),
    ),
  );
}
