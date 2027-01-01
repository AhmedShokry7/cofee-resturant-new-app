import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_cubit.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_icon_badge.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_metric_grid.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

class HrDashboardPage extends StatefulWidget {
  const HrDashboardPage({
    super.key,
    this.cubit,
    this.onOpenDestination,
    this.canOpenDestination,
  });
  final HrDashboardCubit? cubit;
  final void Function(String destinationId, String? branchId)?
  onOpenDestination;
  final bool Function(String destinationId)? canOpenDestination;

  @override
  State<HrDashboardPage> createState() => _HrDashboardPageState();
}

class _HrDashboardPageState extends State<HrDashboardPage> {
  late final HrDashboardCubit _cubit;
  late final bool _ownsCubit;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrDashboardCubit();
    if (_ownsCubit) _cubit.load();
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrDashboardCubit, HrDashboardState>(
      builder: (context, state) {
        if (state.status == HrDashboardStatus.loading && state.data.isEmpty) {
          return const AdminLoadingView();
        }
        if (state.status == HrDashboardStatus.failure && state.data.isEmpty) {
          return AdminFailureView(
            message: state.error ?? '',
            onRetry: _cubit.load,
          );
        }
        return AdminPageFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminPageHeader(
                title: S.hrDashboard,
                subtitle: S.hrDashboardSubtitle,
                subtitleColor: Theme.of(context).brightness == Brightness.dark
                    ? AppColor.darkTextSecondary
                    : AppColor.greyColor,
                actions: [
                  if (state.branches.isNotEmpty)
                    SizedBox(
                      height: 48,
                      child: AdminFilterButton<String?>(
                        filter: state.branchId,
                        allLabel: S.hrAllBranches,
                        allValue: null,
                        options: <String?>[
                          for (final branch in state.branches)
                            branch['id']?.toString(),
                        ],
                        optionLabel: (id) =>
                            _branchNameById(state.branches, id),
                        onFilterChanged: _cubit.setBranch,
                        filterLabel: S.filterAction,
                        minHeight: 48,
                        hasActiveFilter: state.branchId != null,
                        onClearFilter: () => _cubit.setBranch(null),
                      ),
                    ),
                  AdminRefreshAction(
                    busy: state.status == HrDashboardStatus.loading,
                    onRefresh: _cubit.load,
                  ),
                ],
              ),
              if (state.status == HrDashboardStatus.failure &&
                  state.data.isNotEmpty)
                AdminInlineError(
                  message: state.error ?? S.actionFailedUnexpectedly,
                  onRetry: _cubit.load,
                ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: _DashboardContent(
                  data: state.data,
                  onOpenDestination: widget.onOpenDestination == null
                      ? null
                      : (destinationId) => widget.onOpenDestination!(
                          destinationId,
                          state.branchId,
                        ),
                  canOpenDestination: widget.canOpenDestination,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  String _branchName(Map<String, dynamic> branch) {
    final arabic = AppLocale.instance.isArabic;
    final name = branch[arabic ? 'name_ar' : 'name_en']?.toString();
    final fallback = branch[arabic ? 'name_en' : 'name_ar']?.toString();
    return name?.isNotEmpty == true ? name! : fallback ?? '';
  }

  String _branchNameById(List<Map<String, dynamic>> branches, String? id) {
    for (final branch in branches) {
      if (branch['id']?.toString() == id) return _branchName(branch);
    }
    return S.hrAllBranches;
  }
}

/// The accent colour of a dashboard section: its icon ink and the pale tint
/// behind the icon.
class _Tone {
  const _Tone(this.color, this.surface);
  final Color color;
  final Color surface;
}

const _peopleTone = _Tone(AppColor.adminAccent, AppColor.adminAccentSurface);
const _attendanceTone = _Tone(AppColor.adminInfo, AppColor.adminInfoSurface);
const _pendingTone = _Tone(AppColor.adminWarning, AppColor.adminWarningSurface);
const _financeTone = _Tone(
  AppColor.trendPositive,
  AppColor.trendPositiveSurface,
);

/// One count shown in a section: the label, the key in the API payload and
/// the icon that names it.
class _Stat {
  const _Stat(this.label, this.key, this.icon, this.destinationId);
  final String label;
  final String key;
  final IconData icon;
  final String destinationId;
}

class _ChartMetric {
  const _ChartMetric(this.label, this.value, this.color, this.destinationId);
  final String label;
  final int value;
  final Color color;
  final String destinationId;
}

int? _count(Object? value) {
  if (value == null) return null;
  final raw = value.toString();
  return int.tryParse(raw) ?? num.tryParse(raw)?.toInt();
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.onOpenDestination,
    required this.canOpenDestination,
  });
  final Map<String, dynamic> data;
  final ValueChanged<String>? onOpenDestination;
  final bool Function(String destinationId)? canOpenDestination;

  @override
  Widget build(BuildContext context) {
    final headcount = _map(data['headcount']);
    final attendance = _map(data['today_attendance']);
    final pending = _map(data['pending']);
    final finance = _map(data['finance']);
    final payroll = _map(data['payroll']);
    final run = _map(payroll['run']);
    final peopleStatuses = _chartMetrics(
      headcount,
      [
        _Stat(S.hrActiveEmployees, 'active', AppIcons.userCheck01, 'staff'),
        _Stat(S.hrProbationEmployees, 'probation', AppIcons.time01, 'staff'),
        _Stat(S.hrOnLeaveEmployees, 'on_leave', AppIcons.calendar01, 'staff'),
        _Stat(
          S.hrTerminatedEmployees,
          'terminated',
          AppIcons.userBlock01,
          'staff',
        ),
      ],
      colors: const [
        AppColor.trendPositive,
        AppColor.adminInfo,
        AppColor.adminWarning,
        AppColor.trendNegative,
      ],
    );
    final attendanceMetrics = _chartMetrics(
      attendance,
      [
        _Stat(
          S.hrScheduledToday,
          'scheduled',
          AppIcons.calendarAdd01,
          'hrAttendance',
        ),
        _Stat(
          S.hrPresentToday,
          'present',
          AppIcons.userCheck01,
          'hrAttendance',
        ),
        _Stat(S.hrOpenAttendance, 'open', AppIcons.alarmClock, 'hrAttendance'),
        _Stat(S.hrLateToday, 'late', AppIcons.time01, 'hrAttendance'),
        _Stat(
          S.hrOnLeaveEmployees,
          'on_leave',
          AppIcons.calendar01,
          'hrAttendance',
        ),
      ],
      colors: const [
        AppColor.adminInfo,
        AppColor.trendPositive,
        AppColor.adminAccent,
        AppColor.trendNegative,
        AppColor.adminWarning,
      ],
    );
    final pendingMetrics = _chartMetrics(
      pending,
      [
        _Stat(
          S.hrPendingLeave,
          'leave_requests',
          AppIcons.calendar01,
          'hrLeave',
        ),
        _Stat(
          S.hrPendingCorrections,
          'attendance_corrections',
          AppIcons.edit01,
          'hrAttendance',
        ),
        _Stat(S.hrPendingAdvances, 'advances', AppIcons.wallet01, 'hrFinance'),
        _Stat(
          S.hrPendingAdjustments,
          'adjustments',
          AppIcons.money01,
          'hrFinance',
        ),
        _Stat(
          S.hrPendingDiscrepancies,
          'discrepancies',
          AppIcons.alert,
          'hrFinance',
        ),
        _Stat(
          S.hrWeeklyRestReviewsPending,
          'weekly_rest_reviews',
          AppIcons.alert,
          'hrSchedules',
        ),
        _Stat(
          S.hrObligationsOverdue,
          'obligations_overdue',
          AppIcons.alert,
          'hrObligations',
        ),
        _Stat(
          S.hrObligationsDueSoon,
          'obligations_due_soon',
          AppIcons.calendar01,
          'hrObligations',
        ),
      ],
      colors: [
        ...List<Color>.filled(6, _pendingTone.color),
        AppColor.trendNegative,
        AppColor.adminWarning,
      ],
    );
    final financeStats = [
      _Stat(
        S.hrOutstandingAdvances,
        'advances_outstanding',
        AppIcons.wallet01,
        'hrFinance',
      ),
      _Stat(
        S.hrOpenDiscrepancies,
        'open_discrepancies',
        AppIcons.alert,
        'hrFinance',
      ),
    ];
    final hasPeopleData = headcount['total'] != null;
    final hasFinanceData = financeStats.any(
      (stat) => finance[stat.key] != null,
    );

    if (!hasPeopleData &&
        attendanceMetrics.isEmpty &&
        pendingMetrics.isEmpty &&
        !hasFinanceData &&
        payroll.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.chartLineData01,
        message: S.hrDashboardNoMetrics,
      );
    }

    return ListView(
      children: [
        if (hasPeopleData || attendanceMetrics.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final showSideBySide =
                  hasPeopleData &&
                  attendanceMetrics.isNotEmpty &&
                  constraints.maxWidth >= 900;
              final panelWidth = showSideBySide
                  ? (constraints.maxWidth - AppSpacing.lg) / 2
                  : constraints.maxWidth;
              final peopleRowCount =
                  showSideBySide &&
                      attendanceMetrics.length > peopleStatuses.length
                  ? attendanceMetrics.length
                  : peopleStatuses.length;
              return Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.lg,
                children: [
                  if (hasPeopleData)
                    SizedBox(
                      width: panelWidth,
                      child: _peopleChartCard(
                        context,
                        headcount,
                        peopleStatuses,
                        minimumRowCount: peopleRowCount,
                        onOpenDestination: onOpenDestination,
                        canOpenDestination: canOpenDestination,
                      ),
                    ),
                  if (attendanceMetrics.isNotEmpty)
                    SizedBox(
                      width: panelWidth,
                      child: _barChartCard(
                        context,
                        title: S.hrAttendanceOverview,
                        subtitle: S.hrAttendanceChartSubtitle,
                        icon: AppIcons.alarmClock,
                        tone: _attendanceTone,
                        metrics: attendanceMetrics,
                        onOpenDestination: onOpenDestination,
                        canOpenDestination: canOpenDestination,
                      ),
                    ),
                ],
              );
            },
          ),
        if (pendingMetrics.isNotEmpty) ...[
          if (hasPeopleData || attendanceMetrics.isNotEmpty)
            const SizedBox(height: AppSpacing.lg),
          _barChartCard(
            context,
            title: S.hrPendingOverview,
            subtitle: S.hrPendingChartSubtitle,
            icon: AppIcons.alert,
            tone: _pendingTone,
            metrics: pendingMetrics,
            onOpenDestination: onOpenDestination,
            canOpenDestination: canOpenDestination,
          ),
        ],
        if (hasFinanceData) ...[
          const SizedBox(height: AppSpacing.lg),
          _metricSection(
            context,
            title: S.hrFinanceOverview,
            icon: AppIcons.wallet01,
            tone: _financeTone,
            source: finance,
            stats: financeStats,
            onOpenDestination: onOpenDestination,
            canOpenDestination: canOpenDestination,
          ),
        ],
        if (payroll.isNotEmpty) const SizedBox(height: AppSpacing.lg),
        if (payroll.isNotEmpty)
          _section(
            context,
            title: S.hrPayrollCurrentPeriod,
            icon: AppIcons.money01,
            tone: _peopleTone,
            body: _payrollPanel(
              context,
              payroll,
              run,
              onOpenDestination: onOpenDestination,
              canOpenDestination: canOpenDestination,
            ),
          ),
      ],
    );
  }

  List<_ChartMetric> _chartMetrics(
    Map<String, dynamic> source,
    List<_Stat> stats, {
    required List<Color> colors,
  }) => [
    for (var i = 0; i < stats.length; i++)
      if (_count(source[stats[i].key]) != null)
        _ChartMetric(
          stats[i].label,
          _count(source[stats[i].key])!,
          colors[i],
          stats[i].destinationId,
        ),
  ];

  Widget _peopleChartCard(
    BuildContext context,
    Map<String, dynamic> source,
    List<_ChartMetric> statuses, {
    required int minimumRowCount,
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) {
    final theme = Theme.of(context);
    final total = _count(source['total']) ?? 0;
    final visibleStatuses = statuses
        .where((metric) => metric.value > 0)
        .toList();
    final sections = visibleStatuses.isEmpty
        ? [
            PieChartSectionData(
              value: 1,
              color: adminCardBorderColor(theme),
              radius: 20,
              showTitle: false,
            ),
          ]
        : [
            for (final metric in visibleStatuses)
              PieChartSectionData(
                value: metric.value.toDouble(),
                color: metric.color,
                radius: 20,
                showTitle: false,
              ),
          ];

    return AdminSectionCard(
      title: S.hrPeopleOverview,
      subtitle: S.hrPeopleStatusChartSubtitle,
      subtitleColor: adminIsDark(theme)
          ? AppColor.darkTextSecondary
          : AppColor.greyColor,
      leading: AdminIconBadge(
        icon: AppIcons.userMultiple,
        color: _peopleTone.color,
        surface: adminFlagBackground(
          theme,
          _peopleTone.color,
          _peopleTone.surface,
        ),
      ),
      child: SizedBox(
        height: math.max(156.0, minimumRowCount * 48.0),
        child: Row(
          children: [
            SizedBox(
              width: 136,
              height: 136,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sections: sections,
                      centerSpaceRadius: 42,
                      sectionsSpace: 2,
                      startDegreeOffset: -90,
                      pieTouchData: PieTouchData(enabled: false),
                    ),
                  ),
                  Semantics(
                    label:
                        '${S.hrTotalEmployees}: ${localizeDigits(total.toString())}',
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            localizeDigits(total.toString()),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: adminHeadingColor(theme),
                              fontWeight: AppFontWeights.bold,
                            ),
                          ),
                          SizedBox(
                            width: 80,
                            child: Text(
                              S.staffLabel,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: adminIsDark(theme)
                                    ? AppColor.darkTextSecondary
                                    : AppColor.greyColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final metric in statuses)
                    _chartLegendRow(
                      context,
                      metric,
                      onTap: () => _showDetails(
                        context,
                        S.hrPeopleOverview,
                        metric.label,
                        localizeDigits(metric.value.toString()),
                        [
                          MapEntry(
                            S.hrTotalEmployees,
                            localizeDigits(total.toString()),
                          ),
                          for (final status in statuses)
                            MapEntry(
                              status.label,
                              localizeDigits(status.value.toString()),
                            ),
                        ],
                        destinationId: metric.destinationId,
                        onOpenDestination: onOpenDestination,
                        canOpenDestination: canOpenDestination,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barChartCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required _Tone tone,
    required List<_ChartMetric> metrics,
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) {
    final theme = Theme.of(context);
    final maximum = metrics.fold<int>(
      0,
      (current, metric) => math.max(current, metric.value),
    );
    final scale = maximum == 0 ? 1.0 : maximum.toDouble();
    return AdminSectionCard(
      title: title,
      subtitle: subtitle,
      subtitleColor: adminIsDark(theme)
          ? AppColor.darkTextSecondary
          : AppColor.greyColor,
      leading: AdminIconBadge(
        icon: icon,
        color: tone.color,
        surface: adminFlagBackground(theme, tone.color, tone.surface),
      ),
      child: Column(
        children: [
          for (final metric in metrics)
            _horizontalBarRow(
              context,
              metric,
              scale,
              groupTitle: title,
              allMetrics: metrics,
              onOpenDestination: onOpenDestination,
              canOpenDestination: canOpenDestination,
            ),
        ],
      ),
    );
  }

  Widget _chartLegendRow(
    BuildContext context,
    _ChartMetric metric, {
    required VoidCallback onTap,
  }) {
    final localizedValue = localizeDigits(metric.value.toString());
    return Semantics(
      container: true,
      button: true,
      label: '${metric.label}: $localizedValue',
      onTap: onTap,
      child: InkWell(
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Container(
                  width: AppSizes.px8,
                  height: AppSizes.px8,
                  decoration: BoxDecoration(
                    color: metric.color,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: adminBodyColor(Theme.of(context))),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  localizedValue,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: adminHeadingColor(Theme.of(context)),
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _horizontalBarRow(
    BuildContext context,
    _ChartMetric metric,
    double maximum, {
    required String groupTitle,
    required List<_ChartMetric> allMetrics,
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) {
    final theme = Theme.of(context);
    final localizedValue = localizeDigits(metric.value.toString());
    void showDetails() => _showDetails(
      context,
      groupTitle,
      metric.label,
      localizedValue,
      [
        for (final entry in allMetrics)
          MapEntry(entry.label, localizeDigits(entry.value.toString())),
      ],
      destinationId: metric.destinationId,
      onOpenDestination: onOpenDestination,
      canOpenDestination: canOpenDestination,
    );
    return Semantics(
      container: true,
      button: true,
      label: '${metric.label}: $localizedValue',
      onTap: showDetails,
      child: InkWell(
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: showDetails,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    metric.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: adminBodyColor(theme),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: 5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: (metric.value / maximum).clamp(0.0, 1.0),
                      minHeight: AppSizes.px8,
                      backgroundColor: adminTintedSurfaceColor(theme),
                      valueColor: AlwaysStoppedAnimation<Color>(metric.color),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: 42,
                  child: Text(
                    localizedValue,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: adminHeadingColor(theme),
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A titled block: an icon badge and heading above its [body].
  Widget _section(
    BuildContext context, {
    required String title,
    required IconData icon,
    required _Tone tone,
    required Widget body,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AdminIconBadge(
                icon: icon,
                color: tone.color,
                surface: adminFlagBackground(theme, tone.color, tone.surface),
                size: AppSizes.px28,
                iconSize: AppSizes.px16,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: adminHeadingColor(theme),
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          body,
        ],
      ),
    );
  }

  Widget _metricSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required _Tone tone,
    required Map<String, dynamic> source,
    required List<_Stat> stats,
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) => _section(
    context,
    title: title,
    icon: icon,
    tone: tone,
    body: AdminMetricGrid(
      children: [
        for (final stat in stats)
          if (source[stat.key] != null)
            _metric(
              context,
              title,
              stat,
              source,
              tone,
              onOpenDestination: onOpenDestination,
              canOpenDestination: canOpenDestination,
            ),
      ],
    ),
  );

  /// One count card. It opens a dialog with the whole section's figures, so
  /// the card stays a glance and the dialog carries the detail.
  Widget _metric(
    BuildContext context,
    String groupTitle,
    _Stat stat,
    Map<String, dynamic> source,
    _Tone tone, {
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) {
    final value = source[stat.key];
    if (value == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final localizedValue = localizeDigits(value.toString());
    void showDetails() => _showDetails(
      context,
      groupTitle,
      stat.label,
      localizedValue,
      [
        for (final entry in source.entries)
          if (entry.value != null)
            MapEntry(
              _metricLabel(entry.key),
              localizeDigits(entry.value.toString()),
            ),
      ],
      destinationId: stat.destinationId,
      onOpenDestination: onOpenDestination,
      canOpenDestination: canOpenDestination,
    );

    return Semantics(
      container: true,
      button: true,
      label: '${stat.label}: $localizedValue',
      onTap: showDetails,
      child: Stack(
        children: [
          ExcludeSemantics(
            child: AdminMetricCard(
              label: stat.label,
              value: localizedValue,
              icon: stat.icon,
              iconBackground: adminFlagBackground(
                theme,
                tone.color,
                tone.surface,
              ),
              iconColor: adminFlagForeground(theme, tone.color),
            ),
          ),
          Positioned.fill(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  excludeFromSemantics: true,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: showDetails,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The current payroll run as a single tappable row.
  Widget _payrollPanel(
    BuildContext context,
    Map<String, dynamic> payroll,
    Map<String, dynamic> run, {
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final hasRun = run.isNotEmpty;
    final status = run['status']?.toString();
    final statementCount = run['statement_count']?.toString();
    final netTotal = num.tryParse(run['total_net']?.toString() ?? '');
    final period = localizeDigits(
      '${payroll['period_year'] ?? '—'}-${payroll['period_month'] ?? '—'}',
    );
    final statusLabel = status == null
        ? S.hrNoPayrollRun
        : _payrollStatus(status);
    return AdminDirectoryPanel(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          onTap: () => _showDetails(
            context,
            S.hrPayroll,
            S.hrPayrollCurrentPeriod,
            statusLabel,
            [
              MapEntry(S.hrPayrollPeriod, period),
              MapEntry(S.hrPayrollStatus, statusLabel),
              if (statementCount != null)
                MapEntry(S.hrPayrollStatements, localizeDigits(statementCount)),
              if (netTotal != null)
                MapEntry(
                  S.hrPayrollNetTotal,
                  localizeDigits(formatAmount(netTotal)),
                ),
            ],
            destinationId: 'hrPayroll',
            onOpenDestination: onOpenDestination,
            canOpenDestination: canOpenDestination,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                AdminIconBadge(
                  icon: AppIcons.money01,
                  color: _peopleTone.color,
                  surface: adminFlagBackground(
                    theme,
                    _peopleTone.color,
                    _peopleTone.surface,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        period,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: AppFontWeights.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        !hasRun || statementCount == null
                            ? statusLabel
                            : '${localizeDigits(statementCount)} ${S.hrPayrollStatements}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (status != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  AdminStatusBadge(
                    label: statusLabel,
                    color: _payrollStatusColor(status),
                  ),
                ],
                if (netTotal != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        S.hrPayrollNetTotal,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            localizeDigits(formatAmount(netTotal)),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: AppFontWeights.bold,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          CurrencyIcon(size: 14, color: muted),
                        ],
                      ),
                    ],
                  ),
                ],
                const SizedBox(width: AppSpacing.sm),
                AppIcon(AppIcons.arrowRight01, size: 16, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDetails(
    BuildContext context,
    String groupTitle,
    String title,
    String value,
    List<MapEntry<String, String>> details, {
    required String? destinationId,
    required ValueChanged<String>? onOpenDestination,
    required bool Function(String destinationId)? canOpenDestination,
  }) {
    final theme = Theme.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: adminDialogInsetPadding(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminDialogHeader(
                title: title,
                subtitle: groupTitle,
                onClose: () => Navigator.of(dialogContext).pop(),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: adminFlagBackground(
                            theme,
                            AppColor.adminAccent,
                            AppColor.adminAccentSurface,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: Text(title)),
                            Text(value, style: theme.textTheme.titleLarge),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final entry in details.where(
                        (entry) => entry.key != title,
                      ))
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.key,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: adminMutedColor(theme),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Text(
                                entry.value,
                                style: const TextStyle(
                                  fontWeight: AppFontWeights.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: adminIsDark(theme)
                          ? AppColor.darkBorder
                          : AppColor.adminRowBorder,
                    ),
                  ),
                ),
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    if (destinationId != null &&
                        onOpenDestination != null &&
                        (canOpenDestination?.call(destinationId) ?? true)) {
                      onOpenDestination(destinationId);
                    }
                  },
                  child: Text(
                    destinationId != null &&
                            onOpenDestination != null &&
                            (canOpenDestination?.call(destinationId) ?? true)
                        ? S.hrDashboardOpenRelated
                        : S.close,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _metricLabel(String key) => switch (key) {
    'total' => S.hrTotalEmployees,
    'active' => S.hrActiveEmployees,
    'probation' => S.hrProbationEmployees,
    'on_leave' => S.hrOnLeaveEmployees,
    'terminated' => S.hrTerminatedEmployees,
    'scheduled' => S.hrScheduledToday,
    'present' => S.hrPresentToday,
    'open' => S.hrOpenAttendance,
    'late' => S.hrLateToday,
    'leave_requests' => S.hrPendingLeave,
    'attendance_corrections' => S.hrPendingCorrections,
    'advances' => S.hrPendingAdvances,
    'adjustments' => S.hrPendingAdjustments,
    'discrepancies' => S.hrPendingDiscrepancies,
    'obligations_overdue' => S.hrObligationsOverdue,
    'obligations_due_soon' => S.hrObligationsDueSoon,
    'advances_outstanding' => S.hrOutstandingAdvances,
    'open_discrepancies' => S.hrOpenDiscrepancies,
    'open_discrepancy_amount' => S.hrOpenDiscrepancyAmount,
    _ => key,
  };

  String _payrollStatus(String value) {
    final arabic = AppLocale.instance.isArabic;
    return switch (value) {
      'draft' => arabic ? 'مسودة' : 'Draft',
      'calculated' => arabic ? 'محسوب' : 'Calculated',
      'approved' => arabic ? 'معتمد' : 'Approved',
      'paid' => arabic ? 'مدفوع' : 'Paid',
      'cancelled' => arabic ? 'ملغى' : 'Cancelled',
      _ => value,
    };
  }

  Color _payrollStatusColor(String value) => switch (value) {
    'paid' => AppColor.trendPositive,
    'approved' => AppColor.adminInfo,
    'calculated' => AppColor.adminAccent,
    'cancelled' => AppColor.trendNegative,
    _ => AppColor.adminMuted,
  };

  Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};
}
