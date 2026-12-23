import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/hr/schedules/domain/hr_schedule.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_recurring_schedule_dialog.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedule_templates_dialog.dart';
import 'package:admin_app/features/hr/schedules/presentation/hr_schedules_cubit.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/utils/localized_digits.dart';

class HrSchedulesPage extends StatefulWidget {
  const HrSchedulesPage({
    super.key,
    required this.canManage,
    required this.canReadEmployees,
    this.cubit,
  });

  final bool canManage;
  final bool canReadEmployees;
  final HrSchedulesCubit? cubit;

  @override
  State<HrSchedulesPage> createState() => _HrSchedulesPageState();
}

class _HrSchedulesPageState extends State<HrSchedulesPage> {
  static const int _employeesPerPage = 8;
  late final HrSchedulesCubit _cubit;
  late final bool _ownsCubit;
  final _employeeSearchController = TextEditingController();
  final Set<String> _expandedGroupKeys = <String>{};
  final Set<String> _showAllShiftRows = <String>{};
  late DateTime _from;
  late DateTime _to;
  String? _statusFilter;
  int _employeePage = 0;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrSchedulesCubit();
    final today = DateUtils.dateOnly(DateTime.now());
    _from = today;
    _to = today.add(const Duration(days: 13));
    _load();
  }

  Future<void> _load({String? branchId}) => _cubit.load(
    from: _from,
    to: _to,
    canReadEmployees: widget.canReadEmployees,
    branchId: branchId,
  );

  @override
  void dispose() {
    _employeeSearchController.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrSchedulesCubit, HrSchedulesState>(
      builder: (context, state) {
        if (state.status == HrSchedulesStatus.initial ||
            (state.status == HrSchedulesStatus.loading &&
                state.branches.isEmpty &&
                state.schedules.isEmpty)) {
          return const AdminLoadingView();
        }
        if (state.status == HrSchedulesStatus.failure &&
            state.schedules.isEmpty) {
          return AdminFailureView(message: state.error, onRetry: _load);
        }
        final visibleSchedules = _visibleSchedules(state.schedules);
        final searchedSchedules = _searchSchedules(visibleSchedules, state);
        return AdminPageFrame(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxWidth < 480 ||
                  MediaQuery.textScalerOf(context).scale(1) >= 1.3;
              final resultCount = S.hrScheduleEmployeeResultCount(
                _employeeGroups(searchedSchedules).length,
              );
              final searchAndCount = compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdminSearchField(
                          controller: _employeeSearchController,
                          hintText: S.hrScheduleEmployeeSearchHint,
                          onChanged: (_) => setState(() => _employeePage = 0),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            resultCount,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: adminMutedColor(Theme.of(context)),
                              fontSize: AppFontSizes.size11,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: AdminSearchField(
                            controller: _employeeSearchController,
                            hintText: S.hrScheduleEmployeeSearchHint,
                            onChanged: (_) => setState(() => _employeePage = 0),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Text(
                          resultCount,
                          style: TextStyle(
                            color: adminMutedColor(Theme.of(context)),
                            fontSize: AppFontSizes.size11,
                          ),
                        ),
                      ],
                    );
              final pageHeader = AdminPageHeader(
                title: S.hrSchedules,
                subtitle: S.hrSchedulesSubtitle,
                actions: [
                  _dateFilter(context, S.hrFromDate, _from, (date) {
                    setState(() => _from = date);
                    _load(branchId: state.branchId);
                  }),
                  _dateFilter(context, S.hrToDate, _to, (date) {
                    setState(() => _to = date);
                    _load(branchId: state.branchId);
                  }),
                  AdminFilterButton<String?>(
                    filter: state.branchId,
                    allLabel: S.hrAllBranches,
                    allValue: null,
                    options: <String?>[
                      for (final branch in state.branches) branch.id,
                    ],
                    optionLabel: (id) => _branchLabel(state.branches, id),
                    onFilterChanged: (value) => _load(branchId: value),
                    filterLabel: S.filterAction,
                    hasActiveFilter: state.branchId != null,
                    onClearFilter: () => _load(branchId: null),
                  ),
                  AdminRefreshAction(
                    busy: state.status == HrSchedulesStatus.loading,
                    onRefresh: () => _load(branchId: state.branchId),
                  ),
                  if (widget.canManage && widget.canReadEmployees)
                    AdminToolbarButton(
                      label: S.hrSchedulePatterns,
                      icon: AppIcons.clock01,
                      onPressed: () => _manageTemplates(context, state),
                    ),
                  if (widget.canManage && widget.canReadEmployees)
                    AdminToolbarButton(
                      label: S.hrCreateOneOffShift,
                      icon: AppIcons.add01,
                      onPressed: () => _openEditor(context, state),
                    ),
                  if (widget.canManage && widget.canReadEmployees)
                    AdminCreateButton(
                      label: S.hrAssignSchedulePattern,
                      onPressed: () => _openRecurringSchedule(context, state),
                    ),
                ],
              );
              final beforeDirectory = <Widget>[
                pageHeader,
                if (widget.canManage && !widget.canReadEmployees)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: _AccessNote(
                      message: S.hrScheduleEmployeePickerRequired,
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                if (state.error != null)
                  AdminInlineError(message: state.error!),
                const SizedBox(height: AppSpacing.sm),
                _summary(state.schedules),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _scheduleFilter(null, S.hrAllSchedules),
                    _scheduleFilter('published', S.hrSchedulePublished),
                    _scheduleFilter('draft', S.hrScheduleDraft),
                    _scheduleFilter('cancelled', S.hrScheduleCancelled),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                searchAndCount,
                const SizedBox(height: AppSpacing.md),
              ];
              final directory = searchedSchedules.isEmpty
                  ? AdminEmptyState(
                      icon: AppIcons.calendar01,
                      message: state.schedules.isEmpty
                          ? S.hrScheduleNoRows
                          : visibleSchedules.isEmpty
                          ? S.hrScheduleNoFilterRows
                          : S.hrScheduleNoEmployeeSearchResults,
                    )
                  : _employeeScheduleList(searchedSchedules, compact: compact);
              return compact
                  ? ListView(
                      padding: EdgeInsets.zero,
                      children: [...beforeDirectory, directory],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...beforeDirectory,
                        Expanded(child: directory),
                      ],
                    );
            },
          ),
        );
      },
    ),
  );

  /// أدوات التصفية تجاور العنوان في الترويسة: نطاق التاريخ واختيار
  /// الفرع بأزرار شريط الأدوات الموحّدة.
  Widget _dateFilter(
    BuildContext context,
    String label,
    DateTime date,
    ValueChanged<DateTime> changed,
  ) => AdminToolbarButton(
    label: '$label: ${_day(date)}',
    icon: AppIcons.calendar01,
    onPressed: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (picked != null) changed(DateUtils.dateOnly(picked));
    },
  );

  String _branchLabel(List<HrScheduleBranch> branches, String? id) {
    final branch = branches.where((value) => value.id == id).firstOrNull;
    if (branch == null) return S.hrAllBranches;
    return AppLocale.instance.isArabic
        ? (branch.nameAr.isEmpty ? branch.nameEn : branch.nameAr)
        : (branch.nameEn.isEmpty ? branch.nameAr : branch.nameEn);
  }

  List<HrSchedule> _visibleSchedules(List<HrSchedule> schedules) =>
      _statusFilter == null
      ? schedules
      : schedules
            .where((schedule) => schedule.status == _statusFilter)
            .toList();

  Widget _scheduleFilter(String? status, String label) => FilterChip(
    label: Text(label),
    selected: _statusFilter == status,
    onSelected: (_) => setState(() => _statusFilter = status),
  );

  Widget _summary(List<HrSchedule> schedules) {
    final published = schedules
        .where((row) => row.status == 'published')
        .length;
    final drafts = schedules.where((row) => row.status == 'draft').length;
    final cancelled = schedules
        .where((row) => row.status == 'cancelled')
        .length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth >= 760
            ? (constraints.maxWidth - AppSpacing.md * 3) / 4
            : (constraints.maxWidth - AppSpacing.sm) / 2;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _ScheduleMetric(
              width: cardWidth,
              value: schedules.length,
              label: S.hrScheduleMetricTotal,
              color: AppColor.primaryColor,
            ),
            _ScheduleMetric(
              width: cardWidth,
              value: published,
              label: S.hrSchedulePublished,
              color: AppColor.trendPositive,
            ),
            _ScheduleMetric(
              width: cardWidth,
              value: drafts,
              label: S.hrScheduleDraft,
              color: AppColor.adminWarning,
            ),
            _ScheduleMetric(
              width: cardWidth,
              value: cancelled,
              label: S.hrScheduleCancelled,
              color: AppColor.trendNegative,
            ),
          ],
        );
      },
    );
  }

  List<HrSchedule> _searchSchedules(
    List<HrSchedule> schedules,
    HrSchedulesState state,
  ) {
    final query = _employeeSearchController.text.trim().toLowerCase();
    if (query.isEmpty) return schedules;
    return schedules
        .where((schedule) {
          final branch = _branchLabel(state.branches, schedule.branchId);
          return schedule.staffName.toLowerCase().contains(query) ||
              branch.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  List<MapEntry<String, List<HrSchedule>>> _employeeGroups(
    List<HrSchedule> schedules,
  ) {
    final grouped = <String, List<HrSchedule>>{};
    for (final schedule in schedules) {
      // Keep one compact group per employee even when their shifts span branches.
      final key = schedule.staffId;
      grouped.putIfAbsent(key, () => <HrSchedule>[]).add(schedule);
    }
    final entries = grouped.entries.toList(growable: false);
    for (final entry in entries) {
      entry.value.sort((a, b) => a.start.compareTo(b.start));
    }
    entries.sort((a, b) {
      return a.value.first.staffName.toLowerCase().compareTo(
        b.value.first.staffName.toLowerCase(),
      );
    });
    return entries;
  }

  Widget _employeeScheduleList(
    List<HrSchedule> schedules, {
    bool compact = false,
  }) {
    final groups = _employeeGroups(schedules);
    final pageCount =
        (groups.length + _employeesPerPage - 1) ~/ _employeesPerPage;
    final pageIndex = pageCount == 0
        ? 0
        : _employeePage.clamp(0, pageCount - 1).toInt();
    final pageGroups = groups
        .skip(pageIndex * _employeesPerPage)
        .take(_employeesPerPage)
        .toList(growable: false);
    final pageControls = <Widget>[
      TextButton(
        onPressed: pageIndex == 0
            ? null
            : () => setState(() => _employeePage = pageIndex - 1),
        child: Text(S.hrSchedulePreviousPage),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Text(
          S.hrSchedulePageLabel(pageIndex + 1, pageCount),
          style: TextStyle(
            color: adminMutedColor(Theme.of(context)),
            fontSize: AppFontSizes.size11,
          ),
        ),
      ),
      TextButton(
        onPressed: pageIndex + 1 >= pageCount
            ? null
            : () => setState(() => _employeePage = pageIndex + 1),
        child: Text(S.hrScheduleNextPage),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact)
          for (var index = 0; index < pageGroups.length; index++) ...[
            if (index > 0) const SizedBox(height: AppSpacing.sm),
            _employeeGroupCard(pageGroups[index]),
          ]
        else
          Expanded(
            child: ListView.separated(
              itemCount: pageGroups.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) =>
                  _employeeGroupCard(pageGroups[index]),
            ),
          ),
        if (pageCount > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          compact
              ? Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: pageControls,
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: pageControls,
                ),
        ],
      ],
    );
  }

  Widget _employeeGroupCard(MapEntry<String, List<HrSchedule>> group) {
    final shifts = group.value;
    final showAllShifts = _showAllShiftRows.contains(group.key);
    final visibleShifts = showAllShifts
        ? shifts
        : shifts.take(7).toList(growable: false);
    final first = shifts.first;
    final expanded = _expandedGroupKeys.contains(group.key);
    final branchNames =
        shifts
            .map((shift) => _branchLabel(_cubit.state.branches, shift.branchId))
            .toSet()
            .toList(growable: false)
          ..sort();
    final branchesLabel = branchNames.length == 1 ? S.hrBranch : S.hrBranches;
    final published = shifts.where((row) => row.status == 'published').length;
    final drafts = shifts.where((row) => row.status == 'draft').length;
    final cancelled = shifts.where((row) => row.status == 'cancelled').length;
    return AdminDirectoryPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: AppColor.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              onTap: () => setState(() {
                if (expanded) {
                  _expandedGroupKeys.remove(group.key);
                } else {
                  _expandedGroupKeys.add(group.key);
                }
              }),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColor.secondaryColor,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: const AppIcon(
                        AppIcons.user,
                        size: 19,
                        color: AppColor.primaryColor,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  first.staffName,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        fontWeight: AppFontWeights.semiBold,
                                      ),
                                ),
                              ),
                              Text(
                                S.hrScheduleEmployeeShiftCount(shifts.length),
                                style: TextStyle(
                                  color: adminMutedColor(Theme.of(context)),
                                  fontSize: AppFontSizes.size11,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '$branchesLabel: ${branchNames.join('، ')}',
                            style: TextStyle(
                              color: adminBodyColor(Theme.of(context)),
                              fontSize: AppFontSizes.size12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${S.hrScheduleRange}: ${_schedulePeriod(shifts.first.start, shifts.last.start)}',
                            style: TextStyle(
                              color: adminMutedColor(Theme.of(context)),
                              fontSize: AppFontSizes.size11,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              if (published > 0)
                                _statusCountBadge('published', published),
                              if (drafts > 0)
                                _statusCountBadge('draft', drafts),
                              if (cancelled > 0)
                                _statusCountBadge('cancelled', cancelled),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppIcon(
                      expanded ? AppIcons.arrowUp01 : AppIcons.arrowDown01,
                      size: 17,
                      color: adminMutedColor(Theme.of(context)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Column(
                children: [
                  for (
                    var index = 0;
                    index < visibleShifts.length;
                    index++
                  ) ...[
                    if (index > 0) const Divider(height: AppSpacing.md),
                    _employeeShiftRow(
                      visibleShifts[index],
                      showBranch: branchNames.length > 1,
                    ),
                  ],
                  if (shifts.length > visibleShifts.length) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => setState(() {
                          if (showAllShifts) {
                            _showAllShiftRows.remove(group.key);
                          } else {
                            _showAllShiftRows.add(group.key);
                          }
                        }),
                        child: Text(
                          showAllShifts
                              ? S.hrScheduleShowFewerShifts
                              : S.hrScheduleShowRemainingShifts(
                                  shifts.length - visibleShifts.length,
                                ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusCountBadge(String status, int count) => AdminStatusBadge(
    label: '${_statusLabel(status)}: ${localizeDigits('$count')}',
    color: _statusColor(status),
  );

  Widget _employeeShiftRow(
    HrSchedule schedule, {
    required bool showBranch,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _dateLabel(schedule.start),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            AdminStatusBadge(
              label: _statusLabel(schedule.status),
              color: _statusColor(schedule.status),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '${S.hrShiftStart}: ${_time(schedule.start)}  ·  ${S.hrShiftEnd}: ${_time(schedule.end)}  ·  ${S.hrBreakMinutes}: ${localizeDigits('${schedule.breakMinutes}')}',
          style: TextStyle(
            color: adminBodyColor(Theme.of(context)),
            fontSize: AppFontSizes.size12,
          ),
        ),
        if (schedule.approvedLeaveConflict) ...[
          const SizedBox(height: AppSpacing.xs),
          AdminStatusBadge(
            label: S.hrScheduleLeaveConflict,
            color: AppColor.adminWarning,
          ),
        ],
        if (showBranch) ...[
          const SizedBox(height: 2),
          Text(
            '${S.hrBranch}: ${_branchLabel(_cubit.state.branches, schedule.branchId)}',
            style: TextStyle(
              color: adminMutedColor(Theme.of(context)),
              fontSize: AppFontSizes.size11,
            ),
          ),
        ],
        if (schedule.note.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            schedule.note,
            style: TextStyle(
              color: adminMutedColor(Theme.of(context)),
              fontSize: AppFontSizes.size11,
            ),
          ),
        ],
        if (widget.canManage)
          Wrap(
            spacing: AppSpacing.xs,
            alignment: WrapAlignment.end,
            children: [
              if (widget.canReadEmployees && schedule.status != 'cancelled')
                TextButton.icon(
                  onPressed: () => _openEditor(context, _cubit.state, schedule),
                  icon: const AppIcon(AppIcons.edit01, size: 16),
                  label: Text(S.edit),
                ),
              if (schedule.status == 'draft')
                TextButton(
                  onPressed: () => _changeStatus(schedule, 'published'),
                  child: Text(S.hrPublishSchedule),
                ),
              if (schedule.status == 'published')
                TextButton(
                  onPressed: () => _changeStatus(schedule, 'cancelled'),
                  child: Text(S.hrCancelSchedule),
                ),
            ],
          ),
      ],
    ),
  );

  Future<void> _changeStatus(HrSchedule schedule, String status) async {
    await _cubit.setStatus(
      id: schedule.id,
      status: status,
      from: _from,
      to: _to,
      canReadEmployees: widget.canReadEmployees,
    );
  }

  Color _statusColor(String status) => switch (status) {
    'published' => AppColor.trendPositive,
    'cancelled' => AppColor.trendNegative,
    _ => AppColor.adminWarning,
  };

  Future<void> _openEditor(
    BuildContext context,
    HrSchedulesState state, [
    HrSchedule? schedule,
  ]) async {
    if (!widget.canManage || !widget.canReadEmployees) return;
    if (_showSchedulePrerequisiteMessage(state)) return;
    if (_to.isBefore(_from) || _to.difference(_from).inDays > 62) {
      _showMessage(S.hrScheduleInvalidRange);
      return;
    }
    final data = await showDialog<_HrScheduleDraft>(
      context: context,
      builder: (context) => _HrScheduleDialog(
        branches: state.branches,
        employees: state.employees,
        schedule: schedule,
      ),
    );
    if (data == null || !mounted) return;
    await _cubit.save(
      staffId: data.staffId,
      branchId: data.branchId,
      start: data.start,
      end: data.end,
      breakMinutes: data.breakMinutes,
      status: data.status,
      note: data.note,
      id: schedule?.id,
      from: _from,
      to: _to,
      canReadEmployees: widget.canReadEmployees,
    );
  }

  Future<void> _openRecurringSchedule(
    BuildContext context,
    HrSchedulesState state,
  ) async {
    if (!widget.canManage || !widget.canReadEmployees) return;
    if (_showSchedulePrerequisiteMessage(state)) return;
    var currentState = state;
    final branchId = _suggestedAssignmentBranchId(currentState);
    final hasTemplateForBranch = currentState.templates.any(
      (template) => template.branchId == null || template.branchId == branchId,
    );
    if (!hasTemplateForBranch) {
      await _manageTemplates(context, currentState);
      if (!context.mounted) return;
      currentState = _cubit.state;
      final refreshedBranchId = _suggestedAssignmentBranchId(currentState);
      if (!currentState.templates.any(
        (template) =>
            template.branchId == null || template.branchId == refreshedBranchId,
      )) {
        _showMessage(S.hrNoSchedulePatternsForBranch);
        return;
      }
    }
    final draft = await showHrRecurringScheduleDialog(
      context: context,
      branches: currentState.branches,
      employees: currentState.employees,
      templates: currentState.templates,
      initialBranchId: _suggestedAssignmentBranchId(currentState),
      initialFrom: _from,
      initialTo: _to,
    );
    if (draft == null || !mounted) return;
    setState(() {
      _from = draft.from;
      _to = draft.to;
    });
    final created = await _cubit.assignShiftTemplate(
      templateId: draft.templateId,
      staffIds: draft.staffIds,
      branchId: draft.branchId,
      from: draft.from,
      to: draft.to,
      status: draft.status,
      note: draft.note,
      canReadEmployees: widget.canReadEmployees,
    );
    if (!mounted) return;
    _showMessage(
      created == null
          ? _cubit.state.error ?? S.hrScheduleBulkFailed
          : S.hrScheduleBulkSaved(created),
    );
  }

  String? _suggestedAssignmentBranchId(HrSchedulesState state) {
    if (state.branchId != null) return state.branchId;
    for (final template in state.templates) {
      final templateBranchId = template.branchId;
      if (templateBranchId != null &&
          state.branches.any((branch) => branch.id == templateBranchId)) {
        return templateBranchId;
      }
    }
    return state.branches.firstOrNull?.id;
  }

  Future<void> _manageTemplates(
    BuildContext context,
    HrSchedulesState state,
  ) async {
    if (!widget.canManage || !widget.canReadEmployees) return;
    if (state.branches.isEmpty) {
      _showMessage(S.hrNoActiveBranchesForSchedule);
      return;
    }
    await showHrScheduleTemplatesDialog(
      context: context,
      branches: state.branches,
      templates: state.templates,
      onSave: (draft) async {
        final saved = await _cubit.saveShiftTemplate(
          id: draft.id,
          name: draft.name,
          branchId: draft.branchId,
          weekdays: draft.weekdays,
          startTime: draft.startTime,
          endTime: draft.endTime,
          breakMinutes: draft.breakMinutes,
        );
        return saved ? _cubit.state.templates : null;
      },
      onArchive: (id) async {
        final archived = await _cubit.archiveShiftTemplate(id);
        return archived ? _cubit.state.templates : null;
      },
    );
  }

  bool _showSchedulePrerequisiteMessage(HrSchedulesState state) {
    if (state.branches.isEmpty) {
      _showMessage(S.hrNoActiveBranchesForSchedule);
      return true;
    }
    if (state.employees.isEmpty) {
      _showMessage(S.hrNoSchedulableEmployees);
      return true;
    }
    return false;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(message)));
  }

  String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  String _dateLabel(DateTime date) => localizeDigits(
    MaterialLocalizations.of(context).formatMediumDate(date.toLocal()),
  );
  String _schedulePeriod(DateTime start, DateTime end) {
    final first = _dateLabel(start);
    final last = _dateLabel(end);
    return first == last ? first : '$first — $last';
  }

  String _time(DateTime date) =>
      '${date.toLocal().hour.toString().padLeft(2, '0')}:${date.toLocal().minute.toString().padLeft(2, '0')}';
  String _statusLabel(String status) => switch (status) {
    'published' => S.hrSchedulePublished,
    'cancelled' => S.hrScheduleCancelled,
    _ => S.hrScheduleDraft,
  };
}

class _ScheduleMetric extends StatelessWidget {
  const _ScheduleMetric({
    required this.width,
    required this.value,
    required this.label,
    required this.color,
  });

  final double width;
  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: AdminDirectoryPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizeDigits('$value'),
                  style: TextStyle(
                    color: adminHeadingColor(Theme.of(context)),
                    fontSize: AppFontSizes.size16,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10,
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

class _AccessNote extends StatelessWidget {
  const _AccessNote({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: AppColor.adminAccentSurface,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Text(message),
  );
}

class _HrScheduleDraft {
  const _HrScheduleDraft({
    required this.staffId,
    required this.branchId,
    required this.start,
    required this.end,
    required this.breakMinutes,
    required this.status,
    required this.note,
  });
  final String staffId;
  final String branchId;
  final DateTime start;
  final DateTime end;
  final int breakMinutes;
  final String status;
  final String note;
}

class _HrScheduleDialog extends StatefulWidget {
  const _HrScheduleDialog({
    required this.branches,
    required this.employees,
    this.schedule,
  });
  final List<HrScheduleBranch> branches;
  final List<HrScheduleEmployee> employees;
  final HrSchedule? schedule;
  @override
  State<_HrScheduleDialog> createState() => _HrScheduleDialogState();
}

class _HrScheduleDialogState extends State<_HrScheduleDialog> {
  final _formKey = GlobalKey<FormState>();
  late String? _staffId = widget.schedule?.staffId;
  late String? _branchId = widget.schedule?.branchId;
  late DateTime _start = widget.schedule?.start.toLocal() ?? DateTime.now();
  late DateTime _end =
      widget.schedule?.end.toLocal() ??
      DateTime.now().add(const Duration(hours: 8));
  late String _status = widget.schedule?.status == 'published'
      ? 'published'
      : 'draft';
  late final TextEditingController _breakController = TextEditingController(
    text: '${widget.schedule?.breakMinutes ?? 0}',
  );
  late final TextEditingController _noteController = TextEditingController(
    text: widget.schedule?.note ?? '',
  );

  @override
  void dispose() {
    _breakController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.schedule == null ? S.hrCreateOneOffShift : S.hrEditSchedule,
    ),
    content: SizedBox(
      width: 540,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 620),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: adminTintedSurfaceColor(Theme.of(context)),
                    border: Border.all(
                      color: adminCardBorderColor(Theme.of(context)),
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Text(
                    S.hrOneOffShiftHelp,
                    style: TextStyle(
                      color: adminHeadingColor(Theme.of(context)),
                      fontSize: AppFontSizes.size12,
                      height: AppTextHeights.line1_5,
                    ),
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _staffId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: S.staffLabel),
                  items: [
                    for (final employee in widget.employees)
                      DropdownMenuItem(
                        value: employee.id,
                        child: Text(employee.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _staffId = value),
                  validator: (value) => value == null ? S.requiredField : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _branchId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: S.branchLabel),
                  items: [
                    for (final branch in widget.branches)
                      DropdownMenuItem(
                        value: branch.id,
                        child: Text(
                          AppLocale.instance.isArabic
                              ? (branch.nameAr.isEmpty
                                    ? branch.nameEn
                                    : branch.nameAr)
                              : (branch.nameEn.isEmpty
                                    ? branch.nameAr
                                    : branch.nameEn),
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _branchId = value),
                  validator: (value) => value == null ? S.requiredField : null,
                ),
                const SizedBox(height: AppSpacing.md),
                _dateTimeRow(
                  S.hrShiftStart,
                  _start,
                  (value) => setState(() => _start = value),
                ),
                _dateTimeRow(
                  S.hrShiftEnd,
                  _end,
                  (value) => setState(() => _end = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _breakController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: S.hrBreakMinutes,
                        ),
                        validator: (value) {
                          final minutes = int.tryParse(value ?? '');
                          return minutes == null || minutes < 0 || minutes > 240
                              ? S.requiredField
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: InputDecoration(labelText: S.status),
                        items: [
                          DropdownMenuItem(
                            value: 'draft',
                            child: Text(S.hrScheduleDraft),
                          ),
                          DropdownMenuItem(
                            value: 'published',
                            child: Text(S.hrSchedulePublished),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _status = value ?? 'draft'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _noteController,
                  maxLength: 500,
                  decoration: InputDecoration(labelText: S.hrScheduleNote),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(S.save)),
    ],
  );

  Widget _dateTimeRow(
    String label,
    DateTime value,
    ValueChanged<DateTime> changed,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Container(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.md,
        end: AppSpacing.xs,
        top: AppSpacing.xs,
        bottom: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(Theme.of(context)),
        border: Border.all(color: adminCardBorderColor(Theme.of(context))),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  localizeDigits(
                    '${MaterialLocalizations.of(context).formatMediumDate(value)}  ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(value))}',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: label,
            icon: const AppIcon(AppIcons.calendar01, size: 18),
            onPressed: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: value,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (date == null || !mounted) return;
              final time = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.fromDateTime(value),
              );
              if (time == null) return;
              changed(
                DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                ),
              );
            },
          ),
        ],
      ),
    ),
  );

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final end = _end;
    if (!end.isAfter(_start) || end.difference(_start).inHours > 24) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrScheduleInvalidRange)));
      return;
    }
    Navigator.pop(
      context,
      _HrScheduleDraft(
        staffId: _staffId!,
        branchId: _branchId!,
        start: _start,
        end: _end,
        breakMinutes: int.parse(_breakController.text),
        status: _status,
        note: _noteController.text.trim(),
      ),
    );
  }
}
