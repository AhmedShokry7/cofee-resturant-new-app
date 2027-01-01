import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/locale/app_locale.dart';
import '../../../../core/locale/app_strings.dart';
import '../../../../core/search/admin_search_controller.dart';
import '../../../../core/theme/app_color.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/typography.dart';

import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';

import '../../../../core/utils/localized_digits.dart';
import '../../../../shared/widgets/admin_directory_panel.dart';
import '../../../../shared/widgets/admin_filter_button.dart';
import '../../../../shared/widgets/admin_inline_error.dart';
import '../../../../shared/widgets/admin_empty_state.dart';
import '../../../../shared/widgets/admin_labeled_value.dart';
import '../../../../shared/widgets/admin_metric_card.dart';
import '../../../../shared/widgets/admin_metric_grid.dart';
import '../../../../shared/widgets/admin_page_frame.dart';
import '../../../../shared/widgets/admin_page_header.dart';
import '../../../../shared/widgets/admin_status_badge.dart';
import '../../../../shared/widgets/admin_state_view.dart';
import '../../../../shared/widgets/admin_surface.dart';
import '../../../../shared/widgets/admin_toolbar.dart';
import '../../../../shared/widgets/app_icon.dart';
import 'hr_attendance_entry_dialog.dart';
import '../manager/hr_attendance_cubit.dart';

/// صفحة الحضور والانصراف: تعرض سجلات الدوام وطلبات التصحيح ضمن الصلاحيات
/// التي يوفرها الخادم.
class HrAttendancePage extends StatefulWidget {
  const HrAttendancePage({
    super.key,
    required this.searchController,
    required this.canReview,
    this.cubit,
    this.initialBranchId,
  });

  final AdminSearchController searchController;
  final bool canReview;
  final HrAttendanceCubit? cubit;
  final String? initialBranchId;

  @override
  State<HrAttendancePage> createState() => _HrAttendancePageState();
}

class _HrAttendancePageState extends State<HrAttendancePage> {
  late final HrAttendanceCubit _cubit;
  late final bool _ownsCubit;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrAttendanceCubit(canReview: widget.canReview);
    _search = widget.searchController.query.trim().toLowerCase();
    if (_ownsCubit) {
      _cubit.load(
        branchId: widget.initialBranchId,
        clearBranch: widget.initialBranchId == null,
      );
    }
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  @override
  void didUpdateWidget(HrAttendancePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  void _onSearch(String value) {
    if (mounted) setState(() => _search = value.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrAttendanceCubit, HrAttendanceState>(
      builder: (context, state) {
        if (state.status == HrAttendanceStatus.loading && !state.hasLoaded) {
          return const AdminLoadingView();
        }
        if (state.status == HrAttendanceStatus.failure && !state.hasLoaded) {
          return AdminFailureView(
            message: state.error ?? '',
            onRetry: _cubit.load,
          );
        }
        final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.8;
        final pageChildren = <Widget>[
          AdminPageHeader(
            title: S.hrAttendance,
            subtitle: S.hrAttendanceOverviewSubtitle,
            subtitleColor: Theme.of(context).brightness == Brightness.dark
                ? AppColor.darkTextSecondary
                : AppColor.greyColor,
            actions: [
              if (widget.canReview)
                AdminCreateButton(
                  label: S.hrAttendanceEntryTitle,
                  icon: AppIcons.calendarAdd01,
                  minHeight: 48,
                  busy: state.requestingAttendance,
                  tooltip: state.attendanceStaff.isEmpty
                      ? state.attendanceEntryFailure ==
                                'database_update_required'
                            ? S.hrAttendanceEntryServiceUnavailable
                            : state.attendanceEntryFailure != null
                            ? S.hrAttendanceEntryStaffLoadFailed
                            : S.hrAttendanceNoStaffAvailable
                      : null,
                  onPressed:
                      state.attendanceStaff.isEmpty ||
                          state.attendanceEntryFailure != null
                      ? null
                      : () => _addAttendance(state),
                ),
              AdminRefreshAction(
                busy: state.status == HrAttendanceStatus.loading,
                onRefresh: _cubit.load,
              ),
            ],
          ),
          if (state.error != null)
            AdminInlineError(
              message: state.error == 'hr_date_range_invalid'
                  ? S.hrDateRangeInvalid
                  : state.error!,
              onRetry: state.status == HrAttendanceStatus.failure
                  ? _cubit.load
                  : null,
            ),
          if (widget.canReview && state.attendanceEntryFailure != null)
            _AttendanceEntryServiceNotice(
              unavailable:
                  state.attendanceEntryFailure == 'database_update_required',
            ),
          const SizedBox(height: AppSpacing.md),
          if (largeText)
            SizedBox(
              height: (MediaQuery.sizeOf(context).height * .72).clamp(
                560.0,
                720.0,
              ),
              child: _AttendanceContent(
                state: state,
                cubit: _cubit,
                canReview: widget.canReview,
                search: _search,
                onPickDateRange: () => _pickDateRange(state),
                onBranchChanged: _cubit.setBranch,
                branchNameById: (id) => _branchNameById(state.branches, id),
              ),
            )
          else
            Expanded(
              child: _AttendanceContent(
                state: state,
                cubit: _cubit,
                canReview: widget.canReview,
                search: _search,
                onPickDateRange: () => _pickDateRange(state),
                onBranchChanged: _cubit.setBranch,
                branchNameById: (id) => _branchNameById(state.branches, id),
              ),
            ),
        ];
        final pageColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: pageChildren,
        );
        return AdminPageFrame(
          child: largeText
              ? SingleChildScrollView(child: pageColumn)
              : pageColumn,
        );
      },
    ),
  );

  Future<void> _pickDateRange(HrAttendanceState state) async {
    final today = DateTime.now();
    final start = state.from ?? today.subtract(const Duration(days: 6));
    final end = state.to ?? today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: DateTimeRange(start: start, end: end),
      helpText: S.hrAttendanceRange,
    );
    if (picked == null || !mounted) return;
    await _cubit.load(from: picked.start, to: picked.end);
  }

  Future<void> _addAttendance(HrAttendanceState state) async {
    if (!widget.canReview || state.attendanceStaff.isEmpty) return;
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => HrAttendanceEntryDialog(
        employees: state.attendanceStaff,
        onSubmit: _cubit.requestAttendanceRecord,
      ),
    );
    if (created != true || !mounted) return;
    ScaffoldMessenger.of(context)
      ..dismissAppToasts()
      ..showAppToast(SnackBar(content: Text(S.hrAttendanceEntryRequested)));
  }

  String _branchName(Map<String, dynamic> branch) {
    final isArabic = AppLocale.instance.isArabic;
    final preferred = branch[isArabic ? 'name_ar' : 'name_en']?.toString();
    final fallback = branch[isArabic ? 'name_en' : 'name_ar']?.toString();
    return preferred?.isNotEmpty == true ? preferred! : fallback ?? '';
  }

  String _branchNameById(List<Map<String, dynamic>> branches, String? id) {
    for (final branch in branches) {
      if (branch['id']?.toString() == id) return _branchName(branch);
    }
    return S.hrAllBranches;
  }
}

class _AttendanceEntryServiceNotice extends StatelessWidget {
  const _AttendanceEntryServiceNotice({required this.unavailable});

  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.adminInfoSurface.withValues(alpha: .65),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColor.adminInfo.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(
            AppIcons.informationCircle,
            size: AppSizes.px18,
            color: AppColor.adminInfo,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              unavailable
                  ? S.hrAttendanceEntryServiceUnavailable
                  : S.hrAttendanceEntryStaffLoadFailed,
              style: theme.textTheme.bodySmall?.copyWith(
                color: adminBodyColor(theme),
                height: AppTextHeights.line1_5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceContent extends StatelessWidget {
  const _AttendanceContent({
    required this.state,
    required this.cubit,
    required this.canReview,
    required this.search,
    required this.onPickDateRange,
    required this.onBranchChanged,
    required this.branchNameById,
  });

  final HrAttendanceState state;
  final HrAttendanceCubit cubit;
  final bool canReview;
  final String search;
  final VoidCallback onPickDateRange;
  final ValueChanged<String?> onBranchChanged;
  final String Function(String?) branchNameById;

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      Tab(
        text:
            '${S.hrAttendanceSessions} (${localizeDigits('${state.sessions.length}')})',
      ),
      if (canReview)
        Tab(
          text:
              '${S.hrAttendanceCorrections} (${localizeDigits('${state.corrections.length}')})',
        ),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SessionFilters(
            state: state,
            onPickDateRange: onPickDateRange,
            onBranchChanged: onBranchChanged,
            branchNameById: branchNameById,
          ),
          const SizedBox(height: AppSpacing.md),
          TabBar(isScrollable: true, tabs: tabs),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: TabBarView(
              children: [
                _SessionTab(
                  state: state,
                  sessions: _filtered(state.sessions, search),
                  hasSearch: search.isNotEmpty,
                  canReview: canReview,
                ),
                if (canReview)
                  _CorrectionTab(
                    state: state,
                    corrections: _filtered(state.corrections, search),
                    cubit: cubit,
                    hasSearch: search.isNotEmpty,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionTab extends StatelessWidget {
  const _SessionTab({
    required this.state,
    required this.sessions,
    required this.hasSearch,
    required this.canReview,
  });

  final HrAttendanceState state;
  final List<Map<String, dynamic>> sessions;
  final bool hasSearch;
  final bool canReview;

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).width < 480 ||
        MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    if (compact) {
      if (state.status == HrAttendanceStatus.loading && state.hasLoaded) {
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: AppSizes.px24,
                    height: AppSizes.px24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(S.hrAttendanceLoading),
                ],
              ),
            ),
          ],
        );
      }
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          _AttendanceSummary(state: state, canReview: canReview),
          const SizedBox(height: AppSpacing.sm),
          _SessionList(
            sessions: sessions,
            hasSearch: hasSearch,
            shrinkWrap: true,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.status == HrAttendanceStatus.loading && state.hasLoaded)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: AppSizes.px24,
                    height: AppSizes.px24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(S.hrAttendanceLoading),
                ],
              ),
            ),
          )
        else ...[
          _AttendanceSummary(state: state, canReview: canReview),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: _SessionList(sessions: sessions, hasSearch: hasSearch),
          ),
        ],
      ],
    );
  }
}

class _SessionFilters extends StatelessWidget {
  const _SessionFilters({
    required this.state,
    required this.onPickDateRange,
    required this.onBranchChanged,
    required this.branchNameById,
  });

  final HrAttendanceState state;
  final VoidCallback onPickDateRange;
  final ValueChanged<String?> onBranchChanged;
  final String Function(String?) branchNameById;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final from = state.from ?? today;
    final to = state.to ?? today;
    return AdminDirectoryPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            S.hrAttendanceFilters,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            S.hrAttendanceFiltersHelp,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColor.darkTextSecondary
                  : AppColor.greyColor,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                height: 48,
                child: AdminToolbarButton(
                  label:
                      '${S.hrAttendanceRange}: ${localizeDigits(_date(from))} – ${localizeDigits(_date(to))}',
                  icon: AppIcons.calendar01,
                  minHeight: 48,
                  onPressed: onPickDateRange,
                ),
              ),
              if (state.branches.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: AdminFilterButton<String?>(
                    minHeight: 48,
                    clearButtonSize: 48,
                    filter: state.branchId,
                    allLabel: S.hrAllBranches,
                    allValue: null,
                    options: <String?>[
                      for (final branch in state.branches)
                        branch['id']?.toString(),
                    ],
                    optionLabel: branchNameById,
                    onFilterChanged: onBranchChanged,
                    filterLabel: S.filterAction,
                    buttonLabel: branchNameById(state.branchId),
                    hasActiveFilter: state.branchId != null,
                    onClearFilter: () => onBranchChanged(null),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CorrectionTab extends StatelessWidget {
  const _CorrectionTab({
    required this.state,
    required this.corrections,
    required this.cubit,
    required this.hasSearch,
  });

  final HrAttendanceState state;
  final List<Map<String, dynamic>> corrections;
  final HrAttendanceCubit cubit;
  final bool hasSearch;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: AdminDirectoryPanel(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              const AppIcon(
                AppIcons.informationCircle,
                size: AppSizes.px18,
                color: AppColor.adminAccent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  S.hrCorrectionsScopeHint,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColor.adminMuted),
                ),
              ),
            ],
          ),
        ),
      ),
      Expanded(
        child: _CorrectionList(
          corrections: corrections,
          cubit: cubit,
          reviewingCorrectionId: state.reviewingCorrectionId,
          emptyMessage: hasSearch ? S.hrNoCorrectionHistory : S.hrNoCorrections,
        ),
      ),
    ],
  );
}

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({required this.state, required this.canReview});
  final HrAttendanceState state;
  final bool canReview;

  @override
  Widget build(BuildContext context) {
    final open = state.sessions.where(_sessionIsOpen).length;
    final missingClockOut = state.sessions
        .where(_sessionIsMissingClockOut)
        .length;
    final late = state.sessions
        .where((row) => _asInt(row['late_minutes']) > 0)
        .length;
    return AdminMetricGrid(
      children: [
        AdminMetricCard(
          label: S.hrOpenAttendance,
          value: localizeDigits('$open'),
          icon: AppIcons.alarmClock,
          iconBackground: AppColor.adminWarningSurface,
          iconColor: AppColor.adminWarning,
          compact: true,
        ),
        AdminMetricCard(
          label: S.hrMissingClockOut,
          value: localizeDigits('$missingClockOut'),
          icon: AppIcons.alert,
          iconBackground: AppColor.trendNegativeSurface,
          iconColor: AppColor.trendNegative,
          compact: true,
        ),
        AdminMetricCard(
          label: S.hrLateSessions,
          value: localizeDigits('$late'),
          icon: AppIcons.time01,
          iconBackground: AppColor.adminInfoSurface,
          iconColor: AppColor.adminInfo,
          compact: true,
        ),
        if (canReview)
          AdminMetricCard(
            label: S.hrPendingCorrections,
            value: localizeDigits('${state.corrections.length}'),
            icon: AppIcons.edit01,
            iconBackground: AppColor.trendPositiveSurface,
            iconColor: AppColor.trendPositive,
            compact: true,
          ),
      ],
    );
  }
}

List<Map<String, dynamic>> _filtered(
  List<Map<String, dynamic>> rows,
  String query,
) {
  if (query.isEmpty) return rows;
  return rows
      .where(
        (row) => row.values.any(
          (value) =>
              value != null && value.toString().toLowerCase().contains(query),
        ),
      )
      .toList(growable: false);
}

bool _sessionIsOpen(Map<String, dynamic> row) =>
    row['clock_out_local'] == null ||
    row['clock_out_local'].toString().trim().isEmpty;

bool _sessionIsMissingClockOut(Map<String, dynamic> row) =>
    row['is_missing_clock_out'] == true;

String _sessionStatusLabel(Map<String, dynamic> row) =>
    _sessionIsMissingClockOut(row)
    ? S.hrMissingClockOut
    : _sessionIsOpen(row)
    ? S.hrOpenAttendance
    : S.hrAttendanceClosed;

Color _sessionStatusColor(Map<String, dynamic> row) =>
    _sessionIsMissingClockOut(row)
    ? AppColor.trendNegative
    : _sessionIsOpen(row)
    ? AppColor.adminWarning
    : AppColor.trendPositive;

int _asInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

/// جدول جلسات الحضور: رأس ملوّن بسيط وصفوف بارتفاع ثابت كما في جدول
/// الطلبات، مع تمرير أفقي داخل اللوحة على الشاشات الضيقة والبطاقات تحتها.
class _SessionList extends StatelessWidget {
  const _SessionList({
    required this.sessions,
    required this.hasSearch,
    this.shrinkWrap = false,
  });
  final List<Map<String, dynamic>> sessions;
  final bool hasSearch;
  final bool shrinkWrap;

  static const double _tableWidth = 1060;

  @override
  Widget build(BuildContext context) => sessions.isEmpty
      ? AdminEmptyState(
          icon: AppIcons.calendar01,
          message: hasSearch ? S.hrNoAttendanceMatches : S.hrNoAttendance,
        )
      : LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 760
              ? ListView.separated(
                  itemCount: sessions.length,
                  shrinkWrap: shrinkWrap,
                  physics: shrinkWrap
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) =>
                      _SessionCard(row: sessions[index]),
                )
              : _table(context, constraints.maxWidth),
        );

  Widget _table(BuildContext context, double availableWidth) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tableWidth = availableWidth > _tableWidth
        ? availableWidth
        : _tableWidth;
    return AdminDirectoryPanel(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: tableWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SessionTableHeader(),
              for (final row in sessions)
                _SessionRow(
                  row: row,
                  borderColor: dark
                      ? AppColor.darkBorder
                      : AppColor.adminRowBorder,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionTableHeader extends StatelessWidget {
  const _SessionTableHeader();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: dark ? AppColor.darkSurfaceContainer : AppColor.adminTableHeader,
        border: Border(
          bottom: BorderSide(
            color: dark ? AppColor.darkBorder : AppColor.adminTableBorder,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(flex: 3, child: _cell(context, S.hrEmployeeName, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrBranch, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrAttendanceDate, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrClockIn, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrClockOut, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrWorkedHours, dark)),
          Expanded(
            flex: 2,
            child: _cell(context, S.hrActualBreakSegmentsTitle, dark),
          ),
          Expanded(flex: 2, child: _cell(context, S.hrLateMinutes, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrEarlyMinutes, dark)),
          Expanded(flex: 2, child: _cell(context, S.status, dark)),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, String label, bool dark) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
      fontSize: AppFontSizes.size10,
      fontWeight: AppFontWeights.medium,
      height: AppTextHeights.line1_5,
    ),
  );
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.row, required this.borderColor});

  final Map<String, dynamic> row;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    final subtle = dark ? AppColor.darkTextSecondary : AppColor.adminSubtle;
    final lateMinutes = _asInt(row['late_minutes']);
    final earlyMinutes = _asInt(row['early_minutes']);
    final breakSegments = _attendanceBreakSegments(row);
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: _text(
              context,
              row['staff_name']?.toString() ?? '—',
              color: dark ? AppColor.darkText : AppColor.adminHeading,
              bold: true,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(context, _branchName(row), color: subtle),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              _displayValue(row['date_local']),
              color: subtle,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              _displayValue(row['clock_in_local']),
              color: body,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              _displayValue(row['clock_out_local']),
              color: body,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              _minutes(row['worked_minutes']),
              color: body,
              bold: true,
            ),
          ),
          Expanded(
            flex: 2,
            child: breakSegments.isEmpty
                ? _text(context, '—', color: subtle)
                : Tooltip(
                    key: ValueKey('hr-break-summary-${row['id']}'),
                    message: [
                      for (final segment in breakSegments)
                        '${S.hrSelfBreakSegment(segment.segmentNo, segment.start, segment.end)} · '
                            '${segment.workerFree == true
                                ? S.hrActualBreakFreedomYes
                                : segment.workerFree == false
                                ? S.hrActualBreakFreedomNo
                                : S.hrActualBreakFreedomUnknown}',
                    ].join('\n'),
                    child: _text(
                      context,
                      S.hrActualBreakCount(breakSegments.length),
                      color:
                          breakSegments.any(
                            (segment) => segment.workerFree != true,
                          )
                          ? AppColor.adminWarning
                          : body,
                    ),
                  ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              localizeDigits('${row['late_minutes'] ?? 0}'),
              color: lateMinutes > 0 ? AppColor.trendNegative : subtle,
              bold: lateMinutes > 0,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              localizeDigits('${row['early_minutes'] ?? 0}'),
              color: earlyMinutes > 0 ? AppColor.adminInfo : subtle,
              bold: earlyMinutes > 0,
            ),
          ),
          Expanded(
            flex: 2,
            child: AdminStatusBadge(
              label: _sessionStatusLabel(row),
              color: _sessionStatusColor(row),
            ),
          ),
        ],
      ),
    );
  }

  Widget _text(
    BuildContext context,
    String value, {
    required Color color,
    bool bold = false,
  }) => Text(
    value,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: color,
      fontSize: AppFontSizes.size12,
      fontWeight: bold ? AppFontWeights.semiBold : AppFontWeights.regular,
      height: AppTextHeights.line1_5,
    ),
  );
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final lateMinutes = _asInt(row['late_minutes']);
    final earlyMinutes = _asInt(row['early_minutes']);
    return AdminDirectoryPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['staff_name']?.toString() ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '${_branchName(row)} · ${_displayValue(row['date_local'])}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColor.adminMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AdminStatusBadge(
                label: _sessionStatusLabel(row),
                color: _sessionStatusColor(row),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.sm,
            children: [
              AdminLabeledValue(
                label: S.hrClockIn,
                child: Text(_displayValue(row['clock_in_local'])),
              ),
              AdminLabeledValue(
                label: S.hrClockOut,
                child: Text(_displayValue(row['clock_out_local'])),
              ),
              AdminLabeledValue(
                label: S.hrWorkedHours,
                child: Text(_minutes(row['worked_minutes'])),
              ),
              AdminLabeledValue(
                label: S.hrLateMinutes,
                child: Text(
                  localizeDigits('${row['late_minutes'] ?? 0}'),
                  style: lateMinutes > 0
                      ? const TextStyle(
                          color: AppColor.trendNegative,
                          fontWeight: AppFontWeights.bold,
                        )
                      : null,
                ),
              ),
              AdminLabeledValue(
                label: S.hrEarlyMinutes,
                child: Text(
                  localizeDigits('${row['early_minutes'] ?? 0}'),
                  style: earlyMinutes > 0
                      ? const TextStyle(
                          color: AppColor.adminInfo,
                          fontWeight: AppFontWeights.bold,
                        )
                      : null,
                ),
              ),
            ],
          ),
          if (_attendanceBreakSegments(row).isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              S.hrActualBreakSegmentsTitle,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final segment in _attendanceBreakSegments(row)) ...[
              Text(
                S.hrSelfBreakSegment(
                  segment.segmentNo,
                  segment.start,
                  segment.end,
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                segment.workerFree == true
                    ? S.hrActualBreakFreedomYes
                    : segment.workerFree == false
                    ? S.hrActualBreakFreedomNo
                    : S.hrActualBreakFreedomUnknown,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: segment.workerFree == false
                      ? AppColor.errorColor
                      : AppColor.adminMuted,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _CorrectionList extends StatelessWidget {
  const _CorrectionList({
    required this.corrections,
    required this.cubit,
    required this.reviewingCorrectionId,
    required this.emptyMessage,
  });
  final List<Map<String, dynamic>> corrections;
  final HrAttendanceCubit cubit;
  final String? reviewingCorrectionId;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => corrections.isEmpty
      ? AdminEmptyState(icon: AppIcons.checkmarkCircle01, message: emptyMessage)
      : ListView.separated(
          itemCount: corrections.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) => _CorrectionCard(
            row: corrections[index],
            cubit: cubit,
            reviewing: reviewingCorrectionId != null,
            isReviewing:
                reviewingCorrectionId == corrections[index]['id']?.toString(),
          ),
        );
}

class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard({
    required this.row,
    required this.cubit,
    required this.reviewing,
    required this.isReviewing,
  });
  final Map<String, dynamic> row;
  final HrAttendanceCubit cubit;
  final bool reviewing;
  final bool isReviewing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final requestedBy = row['requested_by_name']?.toString().trim();
    return AdminDirectoryPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['staff_name']?.toString() ?? '—',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Text(
                          '${_branchName(row)} · ${_displayValue(row['created_at_local'])}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColor.adminMuted,
                          ),
                        ),
                        if (requestedBy?.isNotEmpty == true)
                          Text(
                            '${S.hrCorrectionRequestedBy}: $requestedBy',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColor.adminMuted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (row['session_id'] == null)
                    AdminStatusBadge(
                      label: S.hrAttendanceNewRecord,
                      color: AppColor.adminInfo,
                    ),
                  AdminStatusBadge(
                    label: S.hrPendingStatus,
                    color: AppColor.adminWarning,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AdminLabeledValue(
            label: S.hrCorrectionReason,
            child: Text(row['reason']?.toString() ?? '—'),
          ),
          const SizedBox(height: AppSpacing.md),
          _CorrectionTimeComparison(row: row),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              spacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: reviewing ? null : () => _review(context, false),
                  icon: const AppIcon(AppIcons.cancel01, size: 16),
                  label: Text(S.hrReject),
                ),
                FilledButton.icon(
                  onPressed: reviewing ? null : () => _review(context, true),
                  icon: isReviewing
                      ? SizedBox(
                          width: AppSizes.px16,
                          height: AppSizes.px16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onPrimary,
                          ),
                        )
                      : const AppIcon(AppIcons.checkmarkCircle01, size: 16),
                  label: Text(isReviewing ? S.hrReviewing : S.hrApprove),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _review(BuildContext context, bool approve) async {
    final note = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? S.hrApprove : S.hrReject),
        content: adminDialogFormContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                S.hrCorrectionReviewPrompt(
                  row['staff_name']?.toString() ?? '—',
                  approve,
                  newRecord: row['session_id'] == null,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: note,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(labelText: S.hrReviewNote),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: approve
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: AppColor.errorColor,
                    foregroundColor: AppColor.whiteColor,
                  ),
            child: Text(approve ? S.hrApprove : S.hrReject),
          ),
        ],
      ),
    );
    final reviewNote = note.text;
    note.dispose();
    if (confirmed != true || !context.mounted) return;
    final reviewed = await cubit.review(
      correctionId: row['id'].toString(),
      approve: approve,
      note: reviewNote,
    );
    if (!reviewed || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..dismissAppToasts()
      ..showAppToast(SnackBar(content: Text(S.hrCorrectionReviewed)));
  }
}

class _CorrectionTimeComparison extends StatelessWidget {
  const _CorrectionTimeComparison({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasSession = row['session_id'] != null;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        border: Border.all(color: adminCardBorderColor(theme)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(flex: 2, child: SizedBox.shrink()),
              Expanded(
                flex: 3,
                child: Text(
                  S.hrCurrentValue,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: adminMutedColor(theme),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                flex: 3,
                child: Text(
                  S.hrProposedValue,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: adminMutedColor(theme),
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: AppSizes.px20),
          _CorrectionTimeRow(
            label: S.hrClockIn,
            current: _correctionCurrentValue(
              row['current_clock_in_local'],
              hasSession: hasSession,
            ),
            proposed: _correctionProposedValue(
              row['proposed_clock_in_local'],
              hasSession: hasSession,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _CorrectionTimeRow(
            label: S.hrClockOut,
            current: _correctionCurrentValue(
              row['current_clock_out_local'],
              hasSession: hasSession,
            ),
            proposed: _correctionProposedValue(
              row['proposed_clock_out_local'],
              hasSession: hasSession,
            ),
          ),
        ],
      ),
    );
  }
}

class _CorrectionTimeRow extends StatelessWidget {
  const _CorrectionTimeRow({
    required this.label,
    required this.current,
    required this.proposed,
  });

  final String label;
  final String current;
  final String proposed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: adminMutedColor(theme),
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            current,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 3,
          child: Text(
            proposed,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: adminHeadingColor(theme),
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
        ),
      ],
    );
  }
}

String _correctionCurrentValue(Object? value, {required bool hasSession}) {
  final text = value?.toString().trim();
  if (text?.isNotEmpty == true) return localizeDigits(text!);
  return hasSession ? S.hrNotRecorded : S.hrNoExistingSession;
}

String _correctionProposedValue(Object? value, {required bool hasSession}) {
  final text = value?.toString().trim();
  if (text?.isNotEmpty == true) return localizeDigits(text!);
  return hasSession ? S.hrCorrectionUnchanged : S.hrNotProvided;
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String _displayValue(Object? raw) {
  final text = raw?.toString().trim();
  return text?.isNotEmpty == true ? localizeDigits(text!) : '—';
}

String _minutes(Object? raw) {
  final minutes = int.tryParse(raw?.toString() ?? '') ?? 0;
  return localizeDigits(
    '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}',
  );
}

List<_AttendanceBreakSegment> _attendanceBreakSegments(
  Map<String, dynamic> row,
) {
  final raw = row['actual_break_segments'] ?? row['break_segments'];
  if (raw is! List) return const [];
  return [
    for (final value in raw.whereType<Map>())
      _AttendanceBreakSegment(
        segmentNo: int.tryParse('${value['segment_no'] ?? 0}') ?? 0,
        start: _attendanceTime(value['started_at_local']?.toString()),
        end: value['ended_at_local'] == null
            ? S.hrSelfBreakOpen
            : _attendanceTime(value['ended_at_local']?.toString()),
        workerFree: value['worker_free_attested'] is bool
            ? value['worker_free_attested'] as bool
            : null,
      ),
  ];
}

String _attendanceTime(String? value) {
  final text = value?.trim() ?? '';
  if (text.length < 5) return _displayValue(text);
  return localizeDigits(text.substring(text.length - 5));
}

class _AttendanceBreakSegment {
  const _AttendanceBreakSegment({
    required this.segmentNo,
    required this.start,
    required this.end,
    required this.workerFree,
  });

  final int segmentNo;
  final String start;
  final String end;
  final bool? workerFree;
}

String _branchName(Map<String, dynamic> row) {
  final arabic = AppLocale.instance.isArabic;
  final name = row[arabic ? 'branch_name_ar' : 'branch_name_en']?.toString();
  final fallback = row[arabic ? 'branch_name_en' : 'branch_name_ar']
      ?.toString();
  return name?.isNotEmpty == true ? name! : fallback ?? '—';
}
