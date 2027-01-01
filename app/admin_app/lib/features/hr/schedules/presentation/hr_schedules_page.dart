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
import 'package:admin_app/features/hr/schedules/presentation/hr_overtime_assignment_dialog.dart';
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

  Future<void> _load({String? branchId}) async {
    await _cubit.load(
      from: _from,
      to: _to,
      canReadEmployees: widget.canReadEmployees,
      canManage: widget.canManage,
      branchId: branchId,
    );
  }

  Future<void> _reviewWeeklyRest(HrWeeklyRestViolation violation) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _WeeklyRestReviewDialog(),
    );
    if (note == null || !mounted) return;
    try {
      await _cubit.reviewWeeklyRest(
        staffId: violation.staffId,
        weekStart: violation.weekStart,
        note: note,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(S.hrWeeklyRestReviewSaveFailed)));
      }
    }
  }

  Future<void> _recordWeeklyRestSubstitution(HrSchedulesState state) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _WeeklyRestSubstitutionDialog(
        employees: state.employees,
        branches: state.branches,
        initialBranchId: state.branchId,
        loadDocuments: _cubit.loadWeeklyRestNoticeDocuments,
        save: (input) => _cubit.recordWeeklyRestSubstitution(
          staffId: input.staffId,
          branchId: input.branchId,
          alternativeWeekday: input.alternativeWeekday,
          effectiveFrom: input.effectiveFrom,
          notifiedOn: input.notifiedOn,
          noticeReference: input.noticeReference,
          noticeDocumentId: input.noticeDocumentId,
        ),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(S.hrWeeklyRestSubstitutionSaved)));
    }
  }

  Future<void> _issueOvertimeAssignment(HrSchedulesState state) async {
    if (state.employees.isEmpty || state.branches.isEmpty) return;
    final draft = await showDialog<HrOvertimeAssignmentDraft>(
      context: context,
      builder: (_) => HrOvertimeAssignmentDialog(
        employees: state.employees,
        branches: state.branches,
        initialBranchId: state.branchId,
      ),
    );
    if (draft == null || !mounted) return;
    try {
      await _cubit.issueOvertimeAssignment(
        staffId: draft.staffId,
        branchId: draft.branchId,
        workDate: draft.workDate,
        plannedHours: draft.hours,
        reason: draft.reason,
      );
      if (mounted) _showMessage(S.hrOvertimeAssignmentSaved);
    } catch (_) {
      if (mounted) _showMessage(S.hrOvertimeAssignmentSaveFailed);
    }
  }

  String _article105Text(String ar, String en) =>
      AppLocale.instance.isArabic ? ar : en;

  String _article106CaseLabel(String value) => switch (value) {
    'annual_operations' => _article105Text(
      'الجرد والميزانية والإقفال والمواسم للبيع',
      'Inventory, budgeting, closing and sale preparation',
    ),
    'prevent_accident_or_loss' => _article105Text(
      'منع حادث أو إصلاحه أو منع خسارة',
      'Preventing or repairing an accident or loss',
    ),
    'unusual_workload' => _article105Text(
      'ضغط عمل غير عادي',
      'Unusual workload',
    ),
    'seasonal_event' => _article105Text(
      'مناسبة أو موسم بقرار وزاري',
      'Seasonal event under ministerial decision',
    ),
    _ => value,
  };

  Future<void> _recordArticle105(HrSchedulesState state) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _Article105ApprovalDialog(
        employees: state.employees,
        branches: state.branches,
        initialBranchId: state.branchId,
        loadDocuments: _cubit.loadArticle105Documents,
        save: (input) => _cubit.recordArticle105Approval(
          staffId: input.staffId,
          branchId: input.branchId,
          from: input.from,
          until: input.until,
          arrivalAtNearestCity: input.arrivalAtNearestCity,
          returnedToNearestCity: input.returnedToNearestCity,
          locality: input.locality,
          agreementDocumentId: input.agreementDocumentId,
          ministryDocumentId: input.ministryDocumentId,
          ministryReference: input.ministryReference,
          accumulatedWeeks: input.accumulatedWeeks,
        ),
      ),
    );
    if (saved == true && mounted) {
      _showMessage(
        _article105Text(
          'تم تسجيل مستندات المادة 105',
          'Article 105 evidence recorded',
        ),
      );
    }
  }

  Future<void> _recordArticle106(HrSchedulesState state) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _Article106Dialog(
        employees: state.employees,
        branches: state.branches,
        initialBranchId: state.branchId,
        loadDocuments: _cubit.loadArticle106Documents,
        save: (input) => _cubit.recordArticle106Evidence(
          staffId: input.staffId,
          branchId: input.branchId,
          caseType: input.caseType,
          from: input.from,
          until: input.until,
          days: input.days,
          documentId: input.documentId,
          reference: input.reference,
          reason: input.reason,
        ),
      ),
    );
    if (saved == true && mounted) {
      _showMessage(
        _article105Text(
          'تم تسجيل أدلة المادة 106',
          'Article 106 evidence recorded',
        ),
      );
    }
  }

  Future<void> _endWeeklyRestSubstitution(
    HrWeeklyRestSubstitutionNotice notice,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initialDate = notice.effectiveFrom.isAfter(today)
        ? notice.effectiveFrom
        : today;
    final effectiveUntil = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: notice.effectiveFrom,
      lastDate: DateTime(2100),
    );
    if (effectiveUntil == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.hrWeeklyRestSubstitutionEndAction),
        content: Text(S.hrWeeklyRestSubstitutionEndConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.hrWeeklyRestSubstitutionEndAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _cubit.endWeeklyRestSubstitution(
        noticeId: notice.id,
        effectiveUntil: DateUtils.dateOnly(effectiveUntil),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.hrWeeklyRestSubstitutionEnded)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.hrWeeklyRestSubstitutionSaveFailed)),
        );
      }
    }
  }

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
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final note = _AccessNote(message: S.hrWeeklyRestRule);
                      if (!widget.canManage || !widget.canReadEmployees) {
                        return note;
                      }
                      final action = PopupMenuButton<String>(
                        tooltip: S.hrWeeklyRestSubstitutionAction,
                        icon: const AppIcon(AppIcons.calendarAdd01),
                        onSelected: (value) {
                          switch (value) {
                            case '104':
                              _recordWeeklyRestSubstitution(state);
                            case '105':
                              _recordArticle105(state);
                            case '106':
                              _recordArticle106(state);
                            case '29':
                              _issueOvertimeAssignment(state);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: '104',
                            child: Text(S.hrWeeklyRestSubstitutionAction),
                          ),
                          PopupMenuItem(
                            value: '105',
                            child: Text(
                              _article105Text(
                                'تسجيل موافقة المادة 105',
                                'Record Article 105 approval',
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: '106',
                            child: Text(
                              _article105Text(
                                'تسجيل حالة المادة 106',
                                'Record Article 106 case',
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: '29',
                            child: Text(S.hrOvertimeAssignmentAction),
                          ),
                        ],
                      );
                      if (constraints.maxWidth >= 620) {
                        return Row(
                          children: [
                            Expanded(child: note),
                            action,
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          note,
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: action,
                          ),
                        ],
                      );
                    },
                  ),
                ),
                if (state.staffAlerts.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      S.hrWeeklyRestAlertsTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final alert in state.staffAlerts)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              AppLocale.instance.isArabic
                                  ? alert.titleAr
                                  : alert.titleEn,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              AppLocale.instance.isArabic
                                  ? alert.bodyAr
                                  : alert.bodyEn,
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton.icon(
                                onPressed: () =>
                                    _cubit.markStaffAlertRead(alert.id),
                                icon: const Icon(Icons.done),
                                label: Text(S.hrStaffAlertMarkRead),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (state.weeklyRestViolations.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      S.hrWeeklyRestViolationTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final violation in state.weeklyRestViolations)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AdminInlineError(
                              message: S.hrWeeklyRestViolationMessage(
                                violation.staffName,
                                _weeklyRestDate(violation.weekStart),
                              ),
                            ),
                            if (violation.isReviewed)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.sm,
                                ),
                                child: Text(
                                  S.hrWeeklyRestReviewStatus(
                                    violation.reviewedByName ?? '',
                                    violation.reviewNote ?? '',
                                  ),
                                ),
                              )
                            else if (widget.canManage)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton.icon(
                                  onPressed: () => _reviewWeeklyRest(violation),
                                  icon: const Icon(Icons.fact_check_outlined),
                                  label: Text(S.hrWeeklyRestReviewAction),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (state.weeklyRestSubstitutions.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      S.hrWeeklyRestSubstitutionsTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final notice in state.weeklyRestSubstitutions)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${notice.staffName} · ${S.hrWeeklyRestSubstitutionWeekday(notice.alternativeWeekday)}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${S.hrWeeklyRestSubstitutionEffectiveFrom}: ${_dateLabel(notice.effectiveFrom)}${notice.effectiveUntil == null ? '' : ' — ${_dateLabel(notice.effectiveUntil!)}'} · ${S.hrWeeklyRestSubstitutionNotifiedOn}: ${_dateLabel(notice.labourOfficeNotifiedOn)}',
                            ),
                            Text(
                              '${S.hrWeeklyRestSubstitutionReference}: ${notice.labourOfficeReference}',
                            ),
                            if (widget.canManage &&
                                notice.effectiveUntil == null)
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _endWeeklyRestSubstitution(notice),
                                  icon: const Icon(Icons.event_busy_outlined),
                                  label: Text(
                                    S.hrWeeklyRestSubstitutionEndAction,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (state.article105Approvals.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      _article105Text(
                        'موافقات تجميع الراحة الأسبوعية',
                        'Weekly rest accumulation approvals',
                      ),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final approval in state.article105Approvals)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${approval.staffName} · ${approval.locality}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${_dateLabel(approval.from)} — ${_dateLabel(approval.until)} · ${approval.accumulatedWeeks} ${_article105Text('أسابيع راحة مجمعة', 'accumulated rest weeks')}',
                            ),
                            Text(
                              '${_article105Text('الوصول لأقرب مدينة تتوفر بها وسائل نقل', 'Arrival at nearest city with transport')}: ${MaterialLocalizations.of(context).formatMediumDate(approval.arrivalAtNearestCity)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(approval.arrivalAtNearestCity))}',
                            ),
                            Text(
                              '${_article105Text('العودة إلى المدينة', 'Return to the city')}: ${MaterialLocalizations.of(context).formatMediumDate(approval.returnedToNearestCity)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(approval.returnedToNearestCity))}',
                            ),
                            Text(
                              '${_article105Text('مرجع موافقة الوزارة', 'Ministry approval reference')}: ${approval.ministryReference}',
                            ),
                            Text(
                              _article105Text(
                                'هذا سجل أدلة؛ لا يغيّر تحقق الجدول تلقائيًا. راجع موافقة الوزارة وشروط الحالة قبل تطبيقها.',
                                'Evidence record only. It does not automatically change schedule validation. Confirm the Ministry approval and case conditions before applying it.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (state.article106Evidence.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      _article105Text(
                        'حالات المادة 106 المسجلة',
                        'Recorded Article 106 cases',
                      ),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final item in state.article106Evidence)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${item.staffName} · ${_article106CaseLabel(item.caseType)}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              '${_dateLabel(item.from)} — ${_dateLabel(item.until)} · ${item.days} ${_article105Text('يومًا', 'days')} · ${item.reference}',
                            ),
                            Text(item.reason),
                            Text(
                              _article105Text(
                                'سقف المادة: 10 ساعات يوميًا و60 أسبوعيًا. لا يلغي شرط الراحة الأسبوعية المتصلة ولا يغيّر تحقق الجدول.',
                                'Article cap: 10 hours/day and 60/week. The continuous weekly-rest requirement remains, and schedule validation is unchanged.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                if (state.actualBreakViolations.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: Text(
                      S.hrActualBreakAuditTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final violation in state.actualBreakViolations)
                    AdminInlineError(
                      message: S.hrActualBreakAuditMessage(
                        violation.staffName,
                        _weeklyRestDate(violation.workDate),
                        S.hrActualBreakReason(violation.reasonCode),
                      ),
                    ),
                ],
                if (state.actualWorkHoursAudit.configured)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Card(
                      child: ExpansionTile(
                        title: Text(S.hrActualWorkHoursAuditTitle),
                        subtitle: Text(
                          S.hrActualWorkHoursAuditSummary(
                            state.actualWorkHoursAudit.overages.length,
                          ),
                        ),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.md,
                        ),
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(S.hrActualWorkHoursScopeNote),
                          ),
                          for (final item
                              in state.actualWorkHoursAudit.overages)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xs,
                              ),
                              child: AdminInlineError(
                                message: S.hrActualWorkHoursOverage(
                                  item.staffName,
                                  _weeklyRestDate(item.periodStart),
                                  item.recordedMinutes,
                                  item.limitMinutes,
                                  item.basis,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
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

  String _weeklyRestDate(DateTime value) {
    final date =
        '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
    return localizeDigits(date);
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
        if (schedule.breakSegments.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            S.hrScheduleBreakPlan([
              for (final segment in schedule.breakSegments)
                S.hrScheduleBreakAt(
                  _time(
                    schedule.start.add(
                      Duration(minutes: segment.offsetMinutes),
                    ),
                  ),
                  segment.durationMinutes,
                ),
            ]),
            style: TextStyle(
              color: adminMutedColor(Theme.of(context)),
              fontSize: AppFontSizes.size11,
            ),
          ),
        ],
        if (schedule.approvedLeaveConflict) ...[
          const SizedBox(height: AppSpacing.xs),
          AdminStatusBadge(
            label: S.hrScheduleLeaveConflict,
            color: AppColor.adminWarning,
          ),
        ],
        if (schedule.ramadanLimitApplies) ...[
          const SizedBox(height: AppSpacing.xs),
          AdminStatusBadge(
            label: schedule.ramadanWorkHourStandard == 'weekly'
                ? S.hrRamadanWeeklyStandard
                : S.hrRamadanDailyStandard,
            color: AppColor.adminAccent,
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
      applyRamadanLimit: data.applyRamadanLimit,
      ramadanWorkHourStandard: data.ramadanWorkHourStandard,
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
      applyRamadanLimit: draft.applyRamadanLimit,
      ramadanWorkHourStandard: draft.ramadanWorkHourStandard,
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

class _WeeklyRestSubstitutionInput {
  const _WeeklyRestSubstitutionInput({
    required this.staffId,
    required this.branchId,
    required this.alternativeWeekday,
    required this.effectiveFrom,
    required this.notifiedOn,
    required this.noticeReference,
    required this.noticeDocumentId,
  });

  final String staffId;
  final String branchId;
  final int alternativeWeekday;
  final DateTime effectiveFrom;
  final DateTime notifiedOn;
  final String noticeReference;
  final String noticeDocumentId;
}

class _WeeklyRestSubstitutionDialog extends StatefulWidget {
  const _WeeklyRestSubstitutionDialog({
    required this.employees,
    required this.branches,
    required this.initialBranchId,
    required this.loadDocuments,
    required this.save,
  });

  final List<HrScheduleEmployee> employees;
  final List<HrScheduleBranch> branches;
  final String? initialBranchId;
  final Future<List<HrWeeklyRestNoticeDocument>> Function(String staffId)
  loadDocuments;
  final Future<void> Function(_WeeklyRestSubstitutionInput input) save;

  @override
  State<_WeeklyRestSubstitutionDialog> createState() =>
      _WeeklyRestSubstitutionDialogState();
}

class _WeeklyRestSubstitutionDialogState
    extends State<_WeeklyRestSubstitutionDialog> {
  final _referenceController = TextEditingController();
  String? _staffId;
  String? _branchId;
  String? _documentId;
  List<HrWeeklyRestNoticeDocument> _documents = const [];
  int _weekday = 6;
  DateTime _effectiveFrom = DateUtils.dateOnly(DateTime.now());
  DateTime _notifiedOn = DateUtils.dateOnly(DateTime.now());
  bool _religiousDutiesEnabled = false;
  bool _loadingDocuments = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _branchId =
        widget.initialBranchId ??
        (widget.branches.length == 1 ? widget.branches.single.id : null);
  }

  @override
  void dispose() {
    _referenceController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate({required bool noticeDate}) async {
    final current = noticeDate ? _notifiedOn : _effectiveFrom;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (noticeDate) {
        _notifiedOn = DateUtils.dateOnly(picked);
      } else {
        _effectiveFrom = DateUtils.dateOnly(picked);
      }
      _error = null;
    });
  }

  Future<void> _chooseEmployee(String? value) async {
    setState(() {
      _staffId = value;
      _documentId = null;
      _documents = const [];
      _loadingDocuments = value != null;
      _error = null;
    });
    if (value == null) return;
    try {
      final documents = await widget.loadDocuments(value);
      if (!mounted || _staffId != value) return;
      setState(() {
        _documents = documents;
        _documentId = documents.length == 1 ? documents.single.id : null;
        _loadingDocuments = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingDocuments = false;
        _error = S.hrWeeklyRestSubstitutionSaveFailed;
      });
    }
  }

  Future<void> _save() async {
    final staffId = _staffId;
    final branchId = _branchId;
    final documentId = _documentId;
    final reference = _referenceController.text.trim();
    if (staffId == null ||
        branchId == null ||
        documentId == null ||
        reference.length < 3 ||
        _notifiedOn.isAfter(_effectiveFrom) ||
        !_religiousDutiesEnabled) {
      setState(() => _error = S.hrWeeklyRestSubstitutionSaveFailed);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(
        _WeeklyRestSubstitutionInput(
          staffId: staffId,
          branchId: branchId,
          alternativeWeekday: _weekday,
          effectiveFrom: _effectiveFrom,
          notifiedOn: _notifiedOn,
          noticeReference: reference,
          noticeDocumentId: documentId,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = S.hrWeeklyRestSubstitutionSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrWeeklyRestSubstitutionTitle),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(S.hrWeeklyRestSubstitutionHint),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _staffId,
              decoration: InputDecoration(
                labelText: S.hrWeeklyRestSubstitutionEmployee,
              ),
              items: [
                for (final employee in widget.employees)
                  DropdownMenuItem(
                    value: employee.id,
                    child: Text(employee.name),
                  ),
              ],
              onChanged: _saving ? null : _chooseEmployee,
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _branchId,
              decoration: InputDecoration(
                labelText: S.hrWeeklyRestSubstitutionBranch,
              ),
              items: [
                for (final branch in widget.branches)
                  DropdownMenuItem(
                    value: branch.id,
                    child: Text(
                      AppLocale.instance.isArabic
                          ? branch.nameAr
                          : branch.nameEn,
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _branchId = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _weekday,
              decoration: InputDecoration(
                labelText: S.hrWeeklyRestSubstitutionDay,
              ),
              items: [
                for (final day in const [1, 2, 3, 4, 6, 7])
                  DropdownMenuItem(
                    value: day,
                    child: Text(S.hrWeeklyRestSubstitutionWeekday(day)),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _weekday = value ?? _weekday),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              onPressed: _saving ? null : () => _chooseDate(noticeDate: true),
              child: Row(
                children: [
                  const Icon(Icons.event_outlined),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '${S.hrWeeklyRestSubstitutionNotifiedOn}: ${MaterialLocalizations.of(context).formatMediumDate(_notifiedOn)}',
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: _saving ? null : () => _chooseDate(noticeDate: false),
              child: Row(
                children: [
                  const Icon(Icons.event_available_outlined),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '${S.hrWeeklyRestSubstitutionEffectiveFrom}: ${MaterialLocalizations.of(context).formatMediumDate(_effectiveFrom)}',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _referenceController,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: S.hrWeeklyRestSubstitutionReference,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_loadingDocuments)
              const LinearProgressIndicator()
            else if (_documents.isEmpty)
              Text(S.hrWeeklyRestSubstitutionNoDocument)
            else
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _documentId,
                decoration: InputDecoration(
                  labelText: S.hrWeeklyRestSubstitutionDocument,
                ),
                items: [
                  for (final document in _documents)
                    DropdownMenuItem(
                      value: document.id,
                      child: Text(document.title),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _documentId = value),
              ),
            Row(
              children: [
                Checkbox(
                  value: _religiousDutiesEnabled,
                  onChanged: _saving
                      ? null
                      : (value) => setState(
                          () => _religiousDutiesEnabled = value ?? false,
                        ),
                ),
                Expanded(child: Text(S.hrWeeklyRestSubstitutionReligiousDuty)),
              ],
            ),
            if (_error != null) AdminInlineError(message: _error!),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox.square(
                dimension: AppDimensions.iconSizeSm,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(S.hrWeeklyRestSubstitutionSave),
      ),
    ],
  );
}

class _Article105Input {
  const _Article105Input({
    required this.staffId,
    required this.branchId,
    required this.from,
    required this.until,
    required this.arrivalAtNearestCity,
    required this.returnedToNearestCity,
    required this.locality,
    required this.agreementDocumentId,
    required this.ministryDocumentId,
    required this.ministryReference,
    required this.accumulatedWeeks,
  });
  final String staffId;
  final String branchId;
  final DateTime from;
  final DateTime until;
  final DateTime arrivalAtNearestCity;
  final DateTime returnedToNearestCity;
  final String locality;
  final String agreementDocumentId;
  final String ministryDocumentId;
  final String ministryReference;
  final int accumulatedWeeks;
}

class _Article105ApprovalDialog extends StatefulWidget {
  const _Article105ApprovalDialog({
    required this.employees,
    required this.branches,
    required this.initialBranchId,
    required this.loadDocuments,
    required this.save,
  });
  final List<HrScheduleEmployee> employees;
  final List<HrScheduleBranch> branches;
  final String? initialBranchId;
  final Future<List<HrWeeklyRestAccumulationDocument>> Function(String staffId)
  loadDocuments;
  final Future<void> Function(_Article105Input input) save;

  @override
  State<_Article105ApprovalDialog> createState() =>
      _Article105ApprovalDialogState();
}

class _Article105ApprovalDialogState extends State<_Article105ApprovalDialog> {
  final _locality = TextEditingController();
  final _reference = TextEditingController();
  String? _staffId;
  String? _branchId;
  String? _agreementId;
  String? _ministryId;
  List<HrWeeklyRestAccumulationDocument> _documents = const [];
  DateTime _from = DateUtils.dateOnly(DateTime.now());
  DateTime _until = DateUtils.dateOnly(DateTime.now())
      .add(const Duration(days: 7));
  DateTime _arrivalAtNearestCity = DateUtils.dateOnly(DateTime.now())
      .add(const Duration(hours: 9));
  DateTime _returnedToNearestCity = DateUtils.dateOnly(DateTime.now())
      .add(const Duration(days: 7, hours: 17));
  int _weeks = 1;
  bool _continuousWork = false;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  bool get _ar => AppLocale.instance.isArabic;
  String _text(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _branchId =
        widget.initialBranchId ??
        (widget.branches.length == 1 ? widget.branches.single.id : null);
  }

  @override
  void dispose() {
    _locality.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _chooseEmployee(String? value) async {
    setState(() {
      _staffId = value;
      _agreementId = null;
      _ministryId = null;
      _documents = const [];
      _loading = value != null;
      _error = null;
    });
    if (value == null) return;
    try {
      final documents = await widget.loadDocuments(value);
      if (!mounted || _staffId != value) return;
      setState(() {
        _documents = documents;
        _agreementId = documents
            .where(
              (d) =>
                  d.documentKey == 'weekly_rest_accumulation_worker_agreement',
            )
            .firstOrNull
            ?.id;
        _ministryId = documents
            .where(
              (d) =>
                  d.documentKey == 'weekly_rest_accumulation_ministry_approval',
            )
            .firstOrNull
            ?.id;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _text(
            'تعذر تحميل المستندات',
            'Could not load employee documents',
          );
        });
      }
    }
  }

  Future<void> _chooseDate({required bool isEnd}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isEnd ? _until : _from,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isEnd) {
        _until = DateUtils.dateOnly(picked);
      } else {
        _from = DateUtils.dateOnly(picked);
        if (_until.isBefore(_from)) _until = _from;
      }
      _error = null;
    });
  }

  Future<void> _chooseTravelBoundary({required bool isReturn}) async {
    final current = isReturn ? _returnedToNearestCity : _arrivalAtNearestCity;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selectedDate == null || !mounted) return;
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selectedTime == null || !mounted) return;
    setState(() {
      final value = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );
      if (isReturn) {
        _returnedToNearestCity = value;
      } else {
        _arrivalAtNearestCity = value;
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    final staff = _staffId;
    final branch = _branchId;
    final locality = _locality.text.trim();
    final reference = _reference.text.trim();
    if (staff == null ||
        branch == null ||
        _agreementId == null ||
        _ministryId == null ||
        _agreementId == _ministryId ||
        DateUtils.dateOnly(_arrivalAtNearestCity).isBefore(_from) ||
        DateUtils.dateOnly(_returnedToNearestCity).isAfter(_until) ||
        !_returnedToNearestCity.isAfter(_arrivalAtNearestCity) ||
        _returnedToNearestCity.difference(_arrivalAtNearestCity).inHours >
            56 * 24 ||
        locality.length < 3 ||
        reference.length < 3 ||
        !_continuousWork ||
        _until.isBefore(_from) ||
        _until.difference(_from).inDays >= 56) {
      setState(
        () => _error = _text(
          'أكمل الشروط والمستندات، واجعل الوصول والعودة داخل الفترة وبحد أقصى 8 أسابيع',
          'Complete the evidence, keep arrival and return inside the period, and stay within 8 weeks',
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(
        _Article105Input(
          staffId: staff,
          branchId: branch,
          from: _from,
          until: _until,
          arrivalAtNearestCity: _arrivalAtNearestCity,
          returnedToNearestCity: _returnedToNearestCity,
          locality: locality,
          agreementDocumentId: _agreementId!,
          ministryDocumentId: _ministryId!,
          ministryReference: reference,
          accumulatedWeeks: _weeks,
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _text(
            'تعذر حفظ الموافقة. راجع النطاق والمستندات والفترة.',
            'Could not save. Check scope, documents and dates.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      _text('تسجيل استثناء المادة 105', 'Record Article 105 approval'),
    ),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _text(
                'يتطلب هذا المسار موقعًا نائيًا، استمرار ظروف العمل، اتفاق العامل وموافقة الوزارة. الحد الأقصى 8 أسابيع. التسجيل يحفظ الأدلة ولا يتجاوز تحقق الجدول.',
                'Requires a remote locality, continuous work conditions, worker agreement and Ministry approval. Maximum 8 weeks. This records evidence and does not bypass schedule validation.',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _text(
                'أدخل وقت الوصول والعودة بالتوقيت المحلي للمنشأة. يحوّل الخادم الوقت حسب المنطقة الزمنية المضبوطة في إعدادات HR.',
                'Enter arrival and return in the establishment’s local time. The server converts them using the HR business time zone.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _staffId,
              decoration: InputDecoration(
                labelText: _text('العامل', 'Employee'),
              ),
              items: [
                for (final e in widget.employees)
                  DropdownMenuItem(value: e.id, child: Text(e.name)),
              ],
              onChanged: _saving ? null : _chooseEmployee,
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _branchId,
              decoration: InputDecoration(labelText: _text('الفرع', 'Branch')),
              items: [
                for (final b in widget.branches)
                  DropdownMenuItem(
                    value: b.id,
                    child: Text(_ar ? b.nameAr : b.nameEn),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _branchId = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _locality,
              decoration: InputDecoration(
                labelText: _text('الموقع النائي', 'Remote locality'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _reference,
              decoration: InputDecoration(
                labelText: _text(
                  'مرجع موافقة الوزارة',
                  'Ministry approval reference',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _weeks,
              decoration: InputDecoration(
                labelText: _text(
                  'أسابيع الراحة المجمعة (حتى 8)',
                  'Accumulated rest weeks (up to 8)',
                ),
              ),
              items: [
                for (var i = 1; i <= 8; i++)
                  DropdownMenuItem(value: i, child: Text('$i')),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _weeks = value ?? 1),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _chooseDate(isEnd: false),
              icon: const Icon(Icons.event_outlined),
              label: Text(
                '${_text('بداية الفترة', 'Period starts')}: ${MaterialLocalizations.of(context).formatMediumDate(_from)}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _chooseDate(isEnd: true),
              icon: const Icon(Icons.event_available_outlined),
              label: Text(
                '${_text('نهاية الفترة', 'Period ends')}: ${MaterialLocalizations.of(context).formatMediumDate(_until)}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () => _chooseTravelBoundary(isReturn: false),
              icon: const Icon(Icons.directions_bus_outlined),
              label: Text(
                '${_text('وقت الوصول لأقرب مدينة بها نقل', 'Arrival at nearest city with transport')}: ${MaterialLocalizations.of(context).formatMediumDate(_arrivalAtNearestCity)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_arrivalAtNearestCity))}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _saving
                  ? null
                  : () => _chooseTravelBoundary(isReturn: true),
              icon: const Icon(Icons.home_outlined),
              label: Text(
                '${_text('وقت العودة إلى المدينة', 'Return to the city')}: ${MaterialLocalizations.of(context).formatMediumDate(_returnedToNearestCity)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_returnedToNearestCity))}',
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _agreementId,
              decoration: InputDecoration(
                labelText: _text(
                  'اتفاق العامل الموقّع',
                  'Signed worker agreement',
                ),
              ),
              items: [
                for (final d in _documents.where(
                  (d) =>
                      d.documentKey ==
                      'weekly_rest_accumulation_worker_agreement',
                ))
                  DropdownMenuItem(value: d.id, child: Text(d.title)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _agreementId = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _ministryId,
              decoration: InputDecoration(
                labelText: _text('موافقة الوزارة', 'Ministry approval'),
              ),
              items: [
                for (final d in _documents.where(
                  (d) =>
                      d.documentKey ==
                      'weekly_rest_accumulation_ministry_approval',
                ))
                  DropdownMenuItem(value: d.id, child: Text(d.title)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _ministryId = value),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _continuousWork,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _continuousWork = value == true),
              title: Text(
                _text(
                  'تأكيد استمرار ظروف العمل طوال الفترة',
                  'Confirm continuous work conditions for the period',
                ),
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: AdminInlineError(message: error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        child: Text(S.cancel),
      ),
      FilledButton.icon(
        onPressed: _saving ? null : _save,
        icon: const Icon(Icons.save_outlined),
        label: Text(_text('حفظ الأدلة', 'Save evidence')),
      ),
    ],
  );
}

class _Article106Input {
  const _Article106Input({
    required this.staffId,
    required this.branchId,
    required this.caseType,
    required this.from,
    required this.until,
    required this.days,
    required this.documentId,
    required this.reference,
    required this.reason,
  });
  final String staffId, branchId, caseType, documentId, reference, reason;
  final DateTime from, until;
  final int days;
}

class _Article106Dialog extends StatefulWidget {
  const _Article106Dialog({
    required this.employees,
    required this.branches,
    required this.initialBranchId,
    required this.loadDocuments,
    required this.save,
  });
  final List<HrScheduleEmployee> employees;
  final List<HrScheduleBranch> branches;
  final String? initialBranchId;
  final Future<List<HrArticle106Document>> Function(String staffId)
  loadDocuments;
  final Future<void> Function(_Article106Input input) save;
  @override
  State<_Article106Dialog> createState() => _Article106DialogState();
}

class _Article106DialogState extends State<_Article106Dialog> {
  static const _types = [
    'annual_operations',
    'prevent_accident_or_loss',
    'unusual_workload',
    'seasonal_event',
  ];
  final _days = TextEditingController(text: '1');
  final _reference = TextEditingController();
  final _reason = TextEditingController();
  String? _staffId, _branchId, _documentId;
  String _type = _types.first;
  List<HrArticle106Document> _documents = const [];
  DateTime _from = DateUtils.dateOnly(DateTime.now()),
      _until = DateUtils.dateOnly(DateTime.now());
  bool _loading = false, _saving = false;
  String? _error;
  bool get _ar => AppLocale.instance.isArabic;
  String _text(String ar, String en) => _ar ? ar : en;
  String _caseLabel(String value) => switch (value) {
    'annual_operations' => _text(
      'الجرد والميزانية والإقفال والمواسم للبيع',
      'Inventory, budgeting, closing and sale preparation',
    ),
    'prevent_accident_or_loss' => _text(
      'منع حادث أو إصلاحه أو منع خسارة',
      'Preventing or repairing an accident or loss',
    ),
    'unusual_workload' => _text('ضغط عمل غير عادي', 'Unusual workload'),
    'seasonal_event' => _text(
      'مناسبة أو موسم بقرار وزاري',
      'Seasonal event under ministerial decision',
    ),
    _ => value,
  };

  @override
  void initState() {
    super.initState();
    _branchId =
        widget.initialBranchId ??
        (widget.branches.length == 1 ? widget.branches.single.id : null);
  }

  @override
  void dispose() {
    _days.dispose();
    _reference.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _employee(String? value) async {
    setState(() {
      _staffId = value;
      _documentId = null;
      _documents = const [];
      _loading = value != null;
    });
    if (value == null) return;
    final docs = await widget.loadDocuments(value);
    if (!mounted || _staffId != value) return;
    setState(() {
      _documents = docs;
      _loading = false;
    });
  }

  Future<void> _date(bool end) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: end ? _until : _from,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (end) {
        _until = DateUtils.dateOnly(picked);
      } else {
        _from = DateUtils.dateOnly(picked);
        if (_until.isBefore(_from)) _until = _from;
      }
    });
  }

  Future<void> _save() async {
    final days = int.tryParse(_days.text);
    final key = 'article106_$_type';
    final documentId = _documentId;
    final annualBad =
        _type == 'annual_operations' &&
        (_from.year != _until.year || days == null || days > 30);
    if (_staffId == null ||
        _branchId == null ||
        documentId == null ||
        days == null ||
        days < 1 ||
        days > 366 ||
        annualBad ||
        _until.isBefore(_from) ||
        _reference.text.trim().length < 3 ||
        _reason.text.trim().length < 10 ||
        !_documents.any((d) => d.id == documentId && d.documentKey == key)) {
      setState(
        () => _error = _text(
          'أكمل بيانات الحالة وارفق مستندها. الحالة الأولى حدها 30 يومًا في السنة.',
          'Complete the case and attach its evidence. The first case is limited to 30 days per year.',
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(
        _Article106Input(
          staffId: _staffId!,
          branchId: _branchId!,
          caseType: _type,
          from: _from,
          until: _until,
          days: days,
          documentId: documentId,
          reference: _reference.text.trim(),
          reason: _reason.text.trim(),
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = _text(
            'تعذر الحفظ. تحقق من الفرع والأدلة والفترة.',
            'Could not save. Check branch, evidence and dates.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_text('إثبات حالة المادة 106', 'Record Article 106 case')),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _text(
                'الحالات الأربع المحددة فقط. الحد الأعلى 10 ساعات يوميًا و60 أسبوعيًا، وتبقى راحة 24 ساعة المتصلة. هذا السجل لا يرفع تحقق الجدول تلقائيًا.',
                'Only the four listed cases. Maximum 10 hours/day and 60/week; 24 consecutive hours of weekly rest remain. This record does not automatically relax schedule validation.',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _staffId,
              decoration: InputDecoration(
                labelText: _text('العامل', 'Employee'),
              ),
              items: [
                for (final e in widget.employees)
                  DropdownMenuItem(value: e.id, child: Text(e.name)),
              ],
              onChanged: _saving ? null : _employee,
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _branchId,
              decoration: InputDecoration(labelText: _text('الفرع', 'Branch')),
              items: [
                for (final b in widget.branches)
                  DropdownMenuItem(
                    value: b.id,
                    child: Text(_ar ? b.nameAr : b.nameEn),
                  ),
              ],
              onChanged: _saving ? null : (v) => setState(() => _branchId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _type,
              decoration: InputDecoration(
                labelText: _text('نوع الحالة', 'Case type'),
              ),
              items: [
                for (final type in _types)
                  DropdownMenuItem(value: type, child: Text(_caseLabel(type))),
              ],
              onChanged: _saving
                  ? null
                  : (v) => setState(() {
                      _type = v ?? _types.first;
                      _documentId = null;
                    }),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _days,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _text(
                  'أيام الاستثناء المطلوبة',
                  'Exception days requested',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _date(false),
              icon: const Icon(Icons.event_outlined),
              label: Text(
                '${_text('من', 'From')}: ${MaterialLocalizations.of(context).formatMediumDate(_from)}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _date(true),
              icon: const Icon(Icons.event_available_outlined),
              label: Text(
                '${_text('إلى', 'Until')}: ${MaterialLocalizations.of(context).formatMediumDate(_until)}',
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _documentId,
              decoration: InputDecoration(
                labelText: _text(
                  'مستند الحالة في ملف العامل',
                  'Case evidence in employee file',
                ),
              ),
              items: [
                for (final d in _documents.where(
                  (d) => d.documentKey == 'article106_$_type',
                ))
                  DropdownMenuItem(value: d.id, child: Text(d.title)),
              ],
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _documentId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _reference,
              decoration: InputDecoration(
                labelText: _text(
                  'رقم مرجع الحالة/القرار',
                  'Case or decision reference',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _reason,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: _text('سبب الحالة', 'Case reason'),
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: AdminInlineError(message: error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        child: Text(S.cancel),
      ),
      FilledButton.icon(
        onPressed: _saving ? null : _save,
        icon: const Icon(Icons.save_outlined),
        label: Text(_text('حفظ الأدلة', 'Save evidence')),
      ),
    ],
  );
}

class _WeeklyRestReviewDialog extends StatefulWidget {
  const _WeeklyRestReviewDialog();

  @override
  State<_WeeklyRestReviewDialog> createState() =>
      _WeeklyRestReviewDialogState();
}

class _WeeklyRestReviewDialogState extends State<_WeeklyRestReviewDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrWeeklyRestReviewTitle),
    content: SizedBox(
      width: AppDimensions.dialogFormWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(S.hrWeeklyRestReviewHint),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _controller,
            minLines: 3,
            maxLines: 6,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: S.hrWeeklyRestReviewAction,
              errorText: _error,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(AppLocale.instance.isArabic ? 'إلغاء' : 'Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final value = _controller.text.trim();
          if (value.length < 10) {
            setState(() => _error = S.hrWeeklyRestReviewNoteRequired);
            return;
          }
          Navigator.pop(context, value);
        },
        child: Text(S.hrWeeklyRestReviewAction),
      ),
    ],
  );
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
    required this.applyRamadanLimit,
    required this.ramadanWorkHourStandard,
  });
  final String staffId;
  final String branchId;
  final DateTime start;
  final DateTime end;
  final int breakMinutes;
  final String status;
  final String note;
  final bool applyRamadanLimit;
  final String ramadanWorkHourStandard;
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
  late bool _applyRamadanLimit = widget.schedule?.ramadanLimitApplies ?? false;
  late String _ramadanWorkHourStandard =
      widget.schedule?.ramadanWorkHourStandard ?? 'daily';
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
    scrollable: true,
    title: Text(
      widget.schedule == null ? S.hrCreateOneOffShift : S.hrEditSchedule,
    ),
    content: SizedBox(
      width: MediaQuery.sizeOf(context).width < 900
          ? MediaQuery.sizeOf(context).width - 80
          : 540,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (MediaQuery.sizeOf(context).height - 220).clamp(180, 620),
        ),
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
                        isExpanded: true,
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
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.hrScheduleBreakRule,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _applyRamadanLimit,
                  title: Text(S.hrApplyRamadanLimit),
                  subtitle: Text(S.hrApplyRamadanLimitHelp),
                  onChanged: widget.schedule?.ramadanLimitApplies == true
                      ? null
                      : (value) =>
                            setState(() => _applyRamadanLimit = value ?? false),
                ),
                if (_applyRamadanLimit)
                  DropdownButtonFormField<String>(
                    initialValue: _ramadanWorkHourStandard,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: S.hrScheduleStandard,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'daily',
                        child: Text(S.hrRamadanDailyStandard),
                      ),
                      DropdownMenuItem(
                        value: 'weekly',
                        child: Text(S.hrRamadanWeeklyStandard),
                      ),
                    ],
                    onChanged: widget.schedule?.ramadanLimitApplies == true
                        ? null
                        : (value) => setState(
                            () => _ramadanWorkHourStandard = value ?? 'daily',
                          ),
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
        applyRamadanLimit: _applyRamadanLimit,
        ramadanWorkHourStandard: _ramadanWorkHourStandard,
      ),
    );
  }
}
