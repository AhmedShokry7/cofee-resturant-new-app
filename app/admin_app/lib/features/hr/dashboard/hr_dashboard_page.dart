import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/locale/app_locale.dart';
import '../../../core/locale/app_strings.dart';
import '../../../core/theme/app_color.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/localized_digits.dart';
import '../../../shared/widgets/admin_directory_panel.dart';
import '../../../shared/widgets/admin_dialog_chrome.dart';
import '../../../shared/widgets/admin_empty_state.dart';
import '../../../shared/widgets/admin_filter_button.dart';
import '../../../shared/widgets/admin_icon_badge.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/admin_metric_card.dart';
import '../../../shared/widgets/admin_metric_grid.dart';
import '../../../shared/widgets/admin_page_frame.dart';
import '../../../shared/widgets/admin_page_header.dart';
import '../../../shared/widgets/admin_state_view.dart';
import '../../../shared/widgets/admin_status_badge.dart';
import '../../../shared/widgets/admin_surface.dart';
import '../../../shared/widgets/currency_icon.dart';
import 'hr_dashboard_cubit.dart';

class HrDashboardPage extends StatefulWidget {
  const HrDashboardPage({super.key, this.cubit});
  final HrDashboardCubit? cubit;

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
                actions: [
                  AdminFilterButton<String?>(
                    filter: state.branchId,
                    allLabel: S.hrAllBranches,
                    allValue: null,
                    options: <String?>[
                      for (final branch in state.branches)
                        branch['id']?.toString(),
                    ],
                    optionLabel: (id) => _branchNameById(state.branches, id),
                    onFilterChanged: _cubit.setBranch,
                    filterLabel: S.filterAction,
                    hasActiveFilter: state.branchId != null,
                    onClearFilter: () => _cubit.setBranch(null),
                  ),
                  AdminRefreshAction(
                    busy: state.status == HrDashboardStatus.loading,
                    onRefresh: _cubit.load,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(child: _DashboardContent(data: state.data)),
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
  const _Stat(this.label, this.key, this.icon);
  final String label;
  final String key;
  final IconData icon;
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final headcount = _map(data['headcount']);
    final attendance = _map(data['today_attendance']);
    final pending = _map(data['pending']);
    final finance = _map(data['finance']);
    final payroll = _map(data['payroll']);
    final run = _map(payroll['run']);
    final sections = <Widget>[
      if (headcount.isNotEmpty)
        _metricSection(
          context,
          title: S.hrPeopleOverview,
          icon: AppIcons.userMultiple,
          tone: _peopleTone,
          source: headcount,
          stats: [
            _Stat(S.hrTotalEmployees, 'total', AppIcons.userMultiple),
            _Stat(S.hrActiveEmployees, 'active', AppIcons.userCheck01),
            _Stat(S.hrProbationEmployees, 'probation', AppIcons.time01),
            _Stat(S.hrOnLeaveEmployees, 'on_leave', AppIcons.calendar01),
          ],
        ),
      if (attendance.isNotEmpty)
        _metricSection(
          context,
          title: S.hrAttendanceOverview,
          icon: AppIcons.alarmClock,
          tone: _attendanceTone,
          source: attendance,
          stats: [
            _Stat(S.hrScheduledToday, 'scheduled', AppIcons.calendarAdd01),
            _Stat(S.hrPresentToday, 'present', AppIcons.userCheck01),
            _Stat(S.hrOpenAttendance, 'open', AppIcons.alarmClock),
            _Stat(S.hrLateToday, 'late', AppIcons.time01),
          ],
        ),
      if (pending.isNotEmpty)
        _metricSection(
          context,
          title: S.hrPendingOverview,
          icon: AppIcons.alert,
          tone: _pendingTone,
          source: pending,
          stats: [
            _Stat(S.hrPendingLeave, 'leave_requests', AppIcons.calendar01),
            _Stat(
              S.hrPendingCorrections,
              'attendance_corrections',
              AppIcons.edit01,
            ),
            _Stat(S.hrPendingAdvances, 'advances', AppIcons.wallet01),
            _Stat(S.hrPendingAdjustments, 'adjustments', AppIcons.money01),
            _Stat(S.hrPendingDiscrepancies, 'discrepancies', AppIcons.alert),
          ],
        ),
      if (finance.isNotEmpty)
        _metricSection(
          context,
          title: S.hrFinanceOverview,
          icon: AppIcons.wallet01,
          tone: _financeTone,
          source: finance,
          stats: [
            _Stat(
              S.hrOutstandingAdvances,
              'advances_outstanding',
              AppIcons.wallet01,
            ),
            _Stat(S.hrOpenDiscrepancies, 'open_discrepancies', AppIcons.alert),
          ],
        ),
    ];
    if (sections.isEmpty && payroll.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.chartLineData01,
        message: S.hrDashboardNoMetrics,
      );
    }

    return ListView(
      children: [
        ...sections,
        if (payroll.isNotEmpty)
          _section(
            context,
            title: S.hrPayrollCurrentPeriod,
            icon: AppIcons.money01,
            tone: _peopleTone,
            body: _payrollPanel(context, payroll, run),
          ),
      ],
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
  }) => _section(
    context,
    title: title,
    icon: icon,
    tone: tone,
    body: AdminMetricGrid(
      children: [
        for (final stat in stats)
          if (source[stat.key] != null)
            _metric(context, title, stat, source, tone),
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
    _Tone tone,
  ) {
    final value = source[stat.key];
    if (value == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Stack(
      children: [
        AdminMetricCard(
          label: stat.label,
          value: localizeDigits(value.toString()),
          icon: stat.icon,
          iconBackground: adminFlagBackground(theme, tone.color, tone.surface),
          iconColor: adminFlagForeground(theme, tone.color),
        ),
        Positioned.fill(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                onTap: () => _showDetails(
                  context,
                  groupTitle,
                  stat.label,
                  localizeDigits(value.toString()),
                  [
                    for (final entry in source.entries)
                      if (entry.value != null)
                        MapEntry(
                          _metricLabel(entry.key),
                          localizeDigits(entry.value.toString()),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The current payroll run as a single tappable row.
  Widget _payrollPanel(
    BuildContext context,
    Map<String, dynamic> payroll,
    Map<String, dynamic> run,
  ) {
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
                          CurrencyIcon(size: AppSizes.px14, color: muted),
                        ],
                      ),
                    ],
                  ),
                ],
                const SizedBox(width: AppSpacing.sm),
                AppIcon(
                  AppIcons.arrowRight01,
                  size: AppSizes.px16,
                  color: muted,
                ),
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
    List<MapEntry<String, String>> details,
  ) {
    final theme = Theme.of(context);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(AppSpacing.lg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.px480),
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
                constraints: const BoxConstraints(maxHeight: AppSizes.px420),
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
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(S.close),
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
