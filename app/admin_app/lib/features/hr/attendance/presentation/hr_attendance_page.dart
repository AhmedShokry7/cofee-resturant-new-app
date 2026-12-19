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
import '../../../../shared/widgets/admin_toolbar.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../manager/hr_attendance_cubit.dart';

/// صفحة الحضور والانصراف: شريط فلاتر مركّز، بطاقات ملخّص بنظام القياس
/// المشترك، ثم تبويبان — جلسات الحضور في جدول بنمط صفحات الأدمن، وتصحيحات
/// الحضور في بطاقات مراجعة. السلوك والحالات كلها من [HrAttendanceCubit]،
/// والصفحة تعرضها فقط.
class HrAttendancePage extends StatefulWidget {
  const HrAttendancePage({
    super.key,
    required this.searchController,
    required this.canReview,
    this.cubit,
  });

  final AdminSearchController searchController;
  final bool canReview;
  final HrAttendanceCubit? cubit;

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
    if (_ownsCubit) _cubit.load();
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
        if (state.status == HrAttendanceStatus.loading &&
            state.sessions.isEmpty) {
          return const AdminLoadingView();
        }
        if (state.status == HrAttendanceStatus.failure &&
            state.sessions.isEmpty) {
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
                title: S.hrAttendance,
                subtitle: S.hrAttendanceOverviewSubtitle,
                actions: [
                  _dateFilter(
                    S.hrFromDate,
                    state.from!,
                    (value) => _cubit.load(from: value),
                  ),
                  _dateFilter(
                    S.hrToDate,
                    state.to!,
                    (value) => _cubit.load(to: value),
                  ),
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
                ),
              const SizedBox(height: AppSpacing.md),
              _AttendanceSummary(state: state, canReview: widget.canReview),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: _AttendanceContent(
                  state: state,
                  cubit: _cubit,
                  canReview: widget.canReview,
                  search: _search,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  /// أدوات التصفية تجاور العنوان: نطاق التاريخ واختيار الفرع بأزرار
  /// شريط الأدوات الموحّدة.
  Widget _dateFilter(
    String label,
    DateTime value,
    ValueChanged<DateTime> changed,
  ) => AdminToolbarButton(
    label: '$label: ${_date(value)}',
    icon: AppIcons.calendar01,
    onPressed: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: value,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (picked != null) changed(picked);
    },
  );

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

class _AttendanceContent extends StatelessWidget {
  const _AttendanceContent({
    required this.state,
    required this.cubit,
    required this.canReview,
    required this.search,
  });

  final HrAttendanceState state;
  final HrAttendanceCubit cubit;
  final bool canReview;
  final String search;

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      Tab(text: '${S.hrAttendanceSessions} (${state.sessions.length})'),
      if (canReview)
        Tab(text: '${S.hrAttendanceCorrections} (${state.corrections.length})'),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(isScrollable: true, tabs: tabs),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: TabBarView(
              children: [
                _SessionList(sessions: _filtered(state.sessions, search)),
                if (canReview)
                  _CorrectionList(
                    corrections: _filtered(state.corrections, search),
                    cubit: cubit,
                    reviewing: state.reviewing,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceSummary extends StatelessWidget {
  const _AttendanceSummary({required this.state, required this.canReview});
  final HrAttendanceState state;
  final bool canReview;

  @override
  Widget build(BuildContext context) {
    final open = state.sessions.where(_sessionIsOpen).length;
    final late = state.sessions
        .where((row) => _asInt(row['late_minutes']) > 0)
        .length;
    return AdminMetricGrid(
      children: [
        AdminMetricCard(
          label: S.hrAttendanceSessions,
          value: localizeDigits('${state.sessions.length}'),
          icon: AppIcons.calendar01,
          iconBackground: AppColor.adminAccentSurface,
          iconColor: AppColor.adminAccent,
          compact: true,
        ),
        AdminMetricCard(
          label: S.hrOpenAttendance,
          value: localizeDigits('$open'),
          icon: AppIcons.alarmClock,
          iconBackground: AppColor.adminWarningSurface,
          iconColor: AppColor.adminWarning,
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

int _asInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

/// جدول جلسات الحضور: رأس ملوّن بسيط وصفوف بارتفاع ثابت كما في جدول
/// الطلبات، مع تمرير أفقي داخل اللوحة على الشاشات الضيقة والبطاقات تحتها.
class _SessionList extends StatelessWidget {
  const _SessionList({required this.sessions});
  final List<Map<String, dynamic>> sessions;

  static const double _tableWidth = 1060;

  @override
  Widget build(BuildContext context) => sessions.isEmpty
      ? AdminEmptyState(icon: AppIcons.calendar01, message: S.hrNoAttendance)
      : LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 760
              ? ListView.separated(
                  itemCount: sessions.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) =>
                      _SessionCard(row: sessions[index]),
                )
              : _table(context),
        );

  Widget _table(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AdminDirectoryPanel(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: _tableWidth,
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
          Expanded(flex: 2, child: _cell(context, S.hrFromDate, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrClockIn, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrClockOut, dark)),
          Expanded(flex: 2, child: _cell(context, S.hrWorkedHours, dark)),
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
    final open = _sessionIsOpen(row);
    final lateMinutes = _asInt(row['late_minutes']);
    final earlyMinutes = _asInt(row['early_minutes']);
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row['staff_name']?.toString() ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: dark ? AppColor.darkText : AppColor.adminHeading,
                    fontSize: AppFontSizes.size12,
                    fontWeight: AppFontWeights.semiBold,
                    height: AppTextHeights.line1_5,
                  ),
                ),
                Text(
                  _branchName(row),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: subtle,
                    fontSize: AppFontSizes.size9_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              row['date_local']?.toString() ?? '—',
              color: subtle,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              row['clock_in_local']?.toString() ?? '—',
              color: body,
            ),
          ),
          Expanded(
            flex: 2,
            child: _text(
              context,
              row['clock_out_local']?.toString() ?? '—',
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
              label: open ? S.hrOpenAttendance : S.hrAttendanceClosed,
              color: open ? AppColor.adminWarning : AppColor.trendPositive,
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
    final open = _sessionIsOpen(row);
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
                      '${_branchName(row)} · ${row['date_local'] ?? ''}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColor.adminMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AdminStatusBadge(
                label: open ? S.hrOpenAttendance : S.hrAttendanceClosed,
                color: open ? AppColor.adminWarning : AppColor.trendPositive,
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
                child: Text(row['clock_in_local']?.toString() ?? '—'),
              ),
              AdminLabeledValue(
                label: S.hrClockOut,
                child: Text(row['clock_out_local']?.toString() ?? '—'),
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
        ],
      ),
    );
  }
}

class _CorrectionList extends StatelessWidget {
  const _CorrectionList({
    required this.corrections,
    required this.cubit,
    required this.reviewing,
  });
  final List<Map<String, dynamic>> corrections;
  final HrAttendanceCubit cubit;
  final bool reviewing;

  @override
  Widget build(BuildContext context) => corrections.isEmpty
      ? AdminEmptyState(
          icon: AppIcons.checkmarkCircle01,
          message: S.hrNoCorrections,
        )
      : ListView.separated(
          itemCount: corrections.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) => _CorrectionCard(
            row: corrections[index],
            cubit: cubit,
            reviewing: reviewing,
          ),
        );
}

class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard({
    required this.row,
    required this.cubit,
    required this.reviewing,
  });
  final Map<String, dynamic> row;
  final HrAttendanceCubit cubit;
  final bool reviewing;

  @override
  Widget build(BuildContext context) => AdminDirectoryPanel(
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
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '${_branchName(row)} · ${row['created_at_local'] ?? ''}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColor.adminMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AdminStatusBadge(
              label: S.hrPendingCorrections,
              color: AppColor.adminWarning,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AdminLabeledValue(
          label: S.hrCorrectionReason,
          child: Text(row['reason']?.toString() ?? '—'),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          children: [
            AdminLabeledValue(
              label: S.hrClockIn,
              child: Text(
                '${row['proposed_clock_in_local'] ?? row['current_clock_in_local'] ?? '—'}',
              ),
            ),
            AdminLabeledValue(
              label: S.hrClockOut,
              child: Text(
                '${row['proposed_clock_out_local'] ?? row['current_clock_out_local'] ?? '—'}',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Wrap(
            spacing: AppSpacing.xs,
            children: [
              TextButton.icon(
                onPressed: reviewing ? null : () => _review(context, false),
                icon: const AppIcon(AppIcons.cancel01, size: 16),
                label: Text(S.hrReject),
              ),
              FilledButton.icon(
                onPressed: reviewing ? null : () => _review(context, true),
                icon: const AppIcon(AppIcons.checkmarkCircle01, size: 16),
                label: Text(S.hrApprove),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _review(BuildContext context, bool approve) async {
    final note = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? S.hrApprove : S.hrReject),
        content: adminDialogFormContent(
          child: TextField(
            controller: note,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(labelText: S.hrReviewNote),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(approve ? S.hrApprove : S.hrReject),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await cubit.review(
        correctionId: row['id'].toString(),
        approve: approve,
        note: note.text,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(S.hrCorrectionReviewed)));
      }
    }
    note.dispose();
  }
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String _minutes(Object? raw) {
  final minutes = int.tryParse(raw?.toString() ?? '') ?? 0;
  return '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';
}

String _branchName(Map<String, dynamic> row) {
  final arabic = AppLocale.instance.isArabic;
  final name = row[arabic ? 'branch_name_ar' : 'branch_name_en']?.toString();
  final fallback = row[arabic ? 'branch_name_en' : 'branch_name_ar']
      ?.toString();
  return name?.isNotEmpty == true ? name! : fallback ?? '—';
}
