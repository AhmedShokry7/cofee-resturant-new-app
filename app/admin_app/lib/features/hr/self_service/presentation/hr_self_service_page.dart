import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/locale/app_locale.dart';
import '../../../../core/locale/app_strings.dart';
import '../../../../core/theme/app_color.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/typography.dart';
import '../../../../core/utils/localized_digits.dart';
import '../../../../shared/widgets/admin_empty_state.dart';
import '../../../../shared/widgets/admin_inline_error.dart';
import '../../../../shared/widgets/admin_page_frame.dart';
import '../../../../shared/widgets/admin_page_header.dart';
import '../../../../shared/widgets/admin_refresh_action.dart';
import '../../../../shared/widgets/admin_state_view.dart';
import '../../../../shared/widgets/admin_status_badge.dart';
import '../../../../shared/widgets/admin_surface.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../leave/domain/models/hr_leave_models.dart';
import '../../leave/presentation/hr_leave_strings.dart';
import '../data/hr_business_time.dart';
import '../manager/hr_self_service_cubit.dart';

Color _selfServiceSecondaryText(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppColor.darkTextSecondary
    : AppColor.greyColor;

/// Employee-facing actions and personal attendance history.
class HrSelfServicePage extends StatefulWidget {
  const HrSelfServicePage({super.key, required this.staffId, this.cubit});

  final String staffId;
  final HrSelfServiceCubit? cubit;

  @override
  State<HrSelfServicePage> createState() => _HrSelfServicePageState();
}

class _HrSelfServicePageState extends State<HrSelfServicePage> {
  late final HrSelfServiceCubit _cubit;
  late final bool _ownsCubit;
  _SelfServiceSection _section = _SelfServiceSection.attendance;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrSelfServiceCubit(staffId: widget.staffId);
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
    child: BlocBuilder<HrSelfServiceCubit, HrSelfServiceState>(
      builder: (context, state) {
        if (state.status == HrSelfServiceStatus.loading && !state.hasLoaded) {
          return const AdminLoadingView();
        }
        if (state.status == HrSelfServiceStatus.failure && !state.hasLoaded) {
          return AdminFailureView(
            message: S.hrSelfLoadError,
            onRetry: _cubit.load,
          );
        }

        return AdminPageFrame(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminPageHeader(
                  title: S.hrSelfService,
                  subtitle: S.hrSelfServiceHelp,
                  subtitleColor: _selfServiceSecondaryText(context),
                  actions: [
                    AdminRefreshAction(
                      busy: state.status == HrSelfServiceStatus.loading,
                      onRefresh: _cubit.load,
                    ),
                  ],
                ),
                if (state.error != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  AdminInlineError(
                    message: state.error == 'load'
                        ? S.hrSelfLoadError
                        : S.hrSelfActionError,
                    onRetry: state.error == 'load' ? _cubit.load : null,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _sectionChip(
                      _SelfServiceSection.attendance,
                      S.hrSelfAttendance,
                      AppIcons.clock01,
                    ),
                    _sectionChip(
                      _SelfServiceSection.schedule,
                      S.hrSelfSchedules,
                      AppIcons.calendar01,
                    ),
                    _sectionChip(
                      _SelfServiceSection.overtime,
                      S.hrSelfOvertime,
                      AppIcons.clock01,
                    ),
                    _sectionChip(
                      _SelfServiceSection.leave,
                      S.hrSelfLeave,
                      AppIcons.calendar01,
                    ),
                    _sectionChip(
                      _SelfServiceSection.deductions,
                      S.hrSelfDamageDeductions,
                      AppIcons.coins01,
                    ),
                    _sectionChip(
                      _SelfServiceSection.requests,
                      S.hrSelfRequests,
                      AppIcons.transactionHistory,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                switch (_section) {
                  _SelfServiceSection.attendance => _attendanceContent(state),
                  _SelfServiceSection.schedule => _scheduleContent(state),
                  _SelfServiceSection.overtime => _overtimeConsentCard(state),
                  _SelfServiceSection.leave => _leaveContent(state),
                  _SelfServiceSection.deductions => _damageDeductionsContent(
                    state,
                  ),
                  _SelfServiceSection.requests => _requestHistoryContent(state),
                },
              ],
            ),
          ),
        );
      },
    ),
  );

  String _branchName(Map<String, dynamic> branch) {
    final arabic = AppLocale.instance.isArabic;
    final preferred =
        branch[arabic ? 'name_ar' : 'name_en'] ??
        branch[arabic ? 'branch_name_ar' : 'branch_name_en'];
    final fallback =
        branch[arabic ? 'name_en' : 'name_ar'] ??
        branch[arabic ? 'branch_name_en' : 'branch_name_ar'];
    final preferredName = preferred?.toString().trim() ?? '';
    final fallbackName = fallback?.toString().trim() ?? '';
    return preferredName.isNotEmpty
        ? preferredName
        : fallbackName.isNotEmpty
        ? fallbackName
        : S.hrBranch;
  }

  String _sessionBranchName(Map<String, dynamic> session) {
    final arabic = AppLocale.instance.isArabic;
    final preferred = session[arabic ? 'branch_name_ar' : 'branch_name_en']
        ?.toString();
    final fallback = session[arabic ? 'branch_name_en' : 'branch_name_ar']
        ?.toString();
    return preferred?.isNotEmpty == true ? preferred! : fallback ?? S.hrBranch;
  }

  Widget _overtimeConsentCard(HrSelfServiceState state) {
    final consent = state.overtimeConsent;
    final year = '${consent['calendar_year'] ?? DateTime.now().year}';
    final used = localizeDigits('${consent['used_hours'] ?? 0}');
    final remaining = localizeDigits('${consent['remaining_hours'] ?? 720}');
    final isConsented = consent['consented'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: S.hrSelfOvertimeConsentTitle,
          subtitle: S.hrSelfOvertimeConsentExplanation,
          leading: AppIcon(
            AppIcons.clock01,
            size: 18,
            color: AppColor.primaryColor,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.overtimeConsentError)
                AdminInlineError(
                  message: consent.isEmpty
                      ? S.hrSelfOvertimeConsentLoadError
                      : S.hrSelfOvertimeConsentError,
                  onRetry: _cubit.load,
                )
              else ...[
                Text(
                  S.hrSelfOvertimeConsentBalance(year, used, remaining),
                  style: TextStyle(
                    color: adminBodyColor(Theme.of(context)),
                    fontSize: AppFontSizes.size11,
                    height: AppTextHeights.line1_5,
                  ),
                ),
                if (isConsented) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    S.hrSelfOvertimeConsentAccepted,
                    style: TextStyle(
                      color: adminBodyColor(Theme.of(context)),
                      fontWeight: AppFontWeights.semiBold,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: isConsented
                      ? OutlinedButton.icon(
                          onPressed: state.overtimeConsentBusy
                              ? null
                              : () =>
                                    _confirmOvertimeConsentChange(revoke: true),
                          icon: const AppIcon(AppIcons.cancel01, size: 16),
                          label: Text(S.hrSelfOvertimeConsentRevoke),
                        )
                      : FilledButton.icon(
                          onPressed: state.overtimeConsentBusy
                              ? null
                              : () => _confirmOvertimeConsentChange(
                                  revoke: false,
                                ),
                          icon: const AppIcon(
                            AppIcons.checkmarkCircle01,
                            size: 16,
                          ),
                          label: Text(S.hrSelfOvertimeConsentAccept),
                        ),
                ),
                if (state.overtimeConsentBusy) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const LinearProgressIndicator(),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AdminSectionCard(
          title: S.hrSelfOvertimeAssignmentsTitle,
          subtitle: S.hrSelfOvertimeAssignmentsHelp,
          leading: AppIcon(
            AppIcons.calendar01,
            size: 18,
            color: AppColor.primaryColor,
          ),
          child: _overtimeAssignmentList(state),
        ),
      ],
    );
  }

  Widget _overtimeAssignmentList(HrSelfServiceState state) {
    if (state.overtimeAssignmentsError) {
      return AdminInlineError(
        message: S.hrSelfOvertimeAssignmentError,
        onRetry: _cubit.load,
      );
    }
    if (state.overtimeAssignments.isEmpty) {
      return Text(
        S.hrSelfOvertimeAssignmentsEmpty,
        style: TextStyle(
          color: adminBodyColor(Theme.of(context)),
          fontSize: AppFontSizes.size11,
          height: AppTextHeights.line1_5,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final assignment in state.overtimeAssignments) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${S.hrSelfOvertimeAssignmentDate}: ${localizeDigits('${assignment['work_date'] ?? ''}')}',
                  style: TextStyle(
                    color: adminBodyColor(Theme.of(context)),
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${S.hrSelfOvertimeAssignmentHours}: ${localizeDigits('${assignment['planned_hours'] ?? ''}')}',
                  style: TextStyle(color: _selfServiceSecondaryText(context)),
                ),
                if ('${assignment['reason'] ?? ''}'.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${S.hrSelfOvertimeAssignmentReason}: ${assignment['reason']}',
                    style: TextStyle(color: _selfServiceSecondaryText(context)),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.hrSelfOvertimeAssignmentReceiptHelp,
                  style: TextStyle(
                    color: _selfServiceSecondaryText(context),
                    fontSize: AppFontSizes.size10,
                    height: AppTextHeights.line1_5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: assignment['received'] == true
                      ? Text(
                          S.hrSelfOvertimeAssignmentReceived,
                          style: TextStyle(
                            color: adminBodyColor(Theme.of(context)),
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        )
                      : OutlinedButton.icon(
                          onPressed: state.overtimeAssignmentBusyId == null
                              ? () => _acknowledgeOvertimeAssignment(
                                  '${assignment['id'] ?? ''}',
                                )
                              : null,
                          icon:
                              state.overtimeAssignmentBusyId ==
                                  '${assignment['id'] ?? ''}'
                              ? const SizedBox.square(
                                  dimension: AppSizes.px16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const AppIcon(
                                  AppIcons.checkmarkCircle01,
                                  size: 16,
                                ),
                          label: Text(S.hrSelfOvertimeAssignmentAcknowledge),
                        ),
                ),
              ],
            ),
          ),
          if (assignment != state.overtimeAssignments.last)
            const Divider(height: AppSpacing.md),
        ],
      ],
    );
  }

  Future<void> _acknowledgeOvertimeAssignment(String assignmentId) async {
    if (assignmentId.trim().isEmpty) return;
    final completed = await _cubit.acknowledgeOvertimeAssignment(assignmentId);
    if (!mounted) return;
    _showActionResult(
      completed,
      S.hrSelfOvertimeAssignmentReceived,
      S.hrSelfOvertimeAssignmentError,
    );
  }

  Future<void> _confirmOvertimeConsentChange({required bool revoke}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.hrSelfOvertimeConsentConfirmTitle),
        content: SingleChildScrollView(
          child: Text(
            revoke
                ? S.hrSelfOvertimeConsentRevokeConfirm
                : S.hrSelfOvertimeConsentConfirm,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(revoke ? S.hrSelfOvertimeConsentRevoke : S.yes),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final completed = revoke
        ? await _cubit.revokeOvertimeAbove720Consent()
        : await _cubit.acceptOvertimeAbove720();
    if (!mounted) return;
    _showActionResult(
      completed,
      revoke ? S.hrSelfOvertimeConsentRevoke : S.hrSelfOvertimeConsentAccepted,
      S.hrSelfOvertimeConsentError,
    );
  }

  Widget _sectionChip(
    _SelfServiceSection section,
    String label,
    IconData icon,
  ) => ChoiceChip(
    selected: _section == section,
    selectedColor: Theme.of(context).brightness == Brightness.dark
        ? AppColor.darkSurfaceContainer
        : AppColor.adminAccentSurface,
    avatar: AppIcon(icon, size: 16),
    label: Text(label),
    labelStyle: TextStyle(
      color: Theme.of(context).brightness == Brightness.dark
          ? AppColor.darkText
          : AppColor.adminHeading,
    ),
    onSelected: (_) => setState(() => _section = section),
  );

  Widget _attendanceContent(HrSelfServiceState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth >= 880
              ? (constraints.maxWidth - AppSpacing.md) / 2
              : constraints.maxWidth;
          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              SizedBox(
                width: width,
                child: _AttendanceControlCard(
                  state: state,
                  branchName: _branchName,
                  onBranchChanged: _cubit.selectBranch,
                  onClockIn: () =>
                      _runAction(_cubit.clockIn, S.hrSelfClockInSaved),
                  onClockOut: _confirmClockOut,
                  onStartBreak: () =>
                      _runAction(_cubit.startBreak, S.hrSelfBreakStarted),
                  onEndBreak: _confirmBreakEnd,
                ),
              ),
              SizedBox(width: width, child: const _HowItWorksCard()),
            ],
          );
        },
      ),
      const SizedBox(height: AppSpacing.md),
      _AttendanceHistoryCard(
        state: state,
        branchName: _sessionBranchName,
        canRequestCorrection: state.businessTimeZone?.trim().isNotEmpty == true,
        canRequestMissingCorrection:
            !state.attendanceBranchesError &&
            state.attendanceBranches.isNotEmpty,
        missingCorrectionUnavailableMessage: state.attendanceBranchesError
            ? S.hrSelfAttendanceBranchesError
            : S.hrSelfNoAttendanceBranch,
        onRequestCorrection: _openAttendanceCorrection,
      ),
    ],
  );

  Widget _scheduleContent(HrSelfServiceState state) => _MyScheduleCard(
    schedules: state.schedules,
    failed: state.scheduleError,
    branchName: _sessionBranchName,
    onRetry: _cubit.load,
  );

  Widget _leaveContent(HrSelfServiceState state) => _MyLeaveCard(
    types: state.leaveTypes,
    requests: state.leaveRequests,
    failed: state.leaveError,
    busy: state.leaveBusy,
    onRetry: _cubit.load,
    onRequest: _openLeaveRequest,
    onCancel: _confirmLeaveCancel,
  );

  Widget _requestHistoryContent(HrSelfServiceState state) =>
      _MyRequestHistoryCard(
        requests: state.requestHistory,
        failed: state.requestHistoryError,
        onRetry: _cubit.load,
      );

  Widget _damageDeductionsContent(HrSelfServiceState state) =>
      _MyDamageDeductionsCard(
        deductions: state.damageDeductions,
        failed: state.damageDeductionsError,
        busy: state.actionBusy,
        onRetry: _cubit.load,
        onAppeal: _openDamageAppeal,
        onWithdraw: _withdrawDamageAppeal,
        onAcknowledge: (deduction) async {
          final id = deduction['article91_notice_id']?.toString();
          if (id == null || id.isEmpty) return;
          await _cubit.acknowledgeArticle91Notice(id);
        },
      );

  Future<void> _openDamageAppeal(Map<String, dynamic> deduction) async {
    final reason = await _damageAppealReasonDialog(
      title: S.hrSelfDamageAppeal,
      helper: S.hrSelfDamageAppealHelp,
    );
    if (reason == null || !mounted) return;
    final completed = await _cubit.appealDamageDeduction(
      deduction['adjustment_id']?.toString() ?? '',
      reason,
    );
    if (!mounted) return;
    _showActionResult(
      completed,
      S.hrSelfDamageAppealPending,
      S.hrSelfActionError,
    );
  }

  Future<void> _withdrawDamageAppeal(Map<String, dynamic> deduction) async {
    final reason = await _damageAppealReasonDialog(
      title: S.hrSelfDamageAppealWithdrawn,
      helper: S.hrSelfDamageAppealReason,
    );
    if (reason == null || !mounted) return;
    final completed = await _cubit.withdrawDamageAppeal(
      deduction['appeal_id']?.toString() ?? '',
      reason,
    );
    if (!mounted) return;
    _showActionResult(
      completed,
      S.hrSelfDamageAppealWithdrawn,
      S.hrSelfActionError,
    );
  }

  Future<String?> _damageAppealReasonDialog({
    required String title,
    required String helper,
  }) => showDialog<String>(
    context: context,
    builder: (_) => _DamageAppealReasonDialog(title: title, helper: helper),
  );

  Future<void> _openLeaveRequest(List<HrLeaveType> types) async {
    final type = await showDialog<_LeaveDraft>(
      context: context,
      builder: (context) => _LeaveRequestDialog(types: types),
    );
    if (type == null || !mounted) return;
    final completed = await _cubit.requestLeave(
      leaveTypeId: type.typeId,
      startsOn: type.startsOn,
      endsOn: type.endsOn,
      reason: type.reason,
    );
    if (!mounted) return;
    _showActionResult(completed, S.hrSelfLeaveSubmitted, S.hrSelfActionError);
  }

  Future<void> _confirmLeaveCancel(HrLeaveRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.hrSelfCancel),
        content: Text(S.hrSelfCancelConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.hrSelfCancel),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final completed = await _cubit.cancelLeaveRequest(request.id);
    if (!mounted) return;
    _showActionResult(completed, S.hrSelfLeaveCancelled, S.hrSelfActionError);
  }

  Future<void> _openAttendanceCorrection(Map<String, dynamic> session) async {
    final businessTimeZone = _cubit.state.businessTimeZone;
    final attendanceBranches = _cubit.state.attendanceBranches;
    if (businessTimeZone == null || businessTimeZone.trim().isEmpty) {
      _showActionResult(
        false,
        S.hrCorrectionRequested,
        S.hrSelfCorrectionTimeZoneUnavailable,
      );
      return;
    }
    final draft = await showDialog<_AttendanceCorrectionDraft>(
      context: context,
      builder: (context) => _AttendanceCorrectionDialog(
        session: session,
        businessTimeZone: businessTimeZone,
        branches: attendanceBranches,
        branchName: _branchName,
      ),
    );
    if (draft == null || !mounted) return;
    final completed = await _cubit.requestAttendanceCorrection(
      sessionId: session['id']?.toString(),
      clockInLocal: draft.clockInLocal,
      clockOutLocal: draft.clockOutLocal,
      branchId: draft.branchId,
      reason: draft.reason,
    );
    if (!mounted) return;
    _showActionResult(completed, S.hrCorrectionRequested, S.hrSelfActionError);
  }

  void _showActionResult(bool completed, String success, String error) {
    ScaffoldMessenger.of(context)
      ..dismissAppToasts()
      ..showAppToast(SnackBar(content: Text(completed ? success : error)));
  }

  Future<void> _confirmClockOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.hrClockOut),
        content: Text(S.hrSelfClockOutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.hrClockOut),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _runAction(_cubit.clockOut, S.hrSelfClockOutSaved);
    }
  }

  Future<void> _confirmBreakEnd() async {
    final workerFree = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.hrSelfBreakFreedomTitle),
        content: Text(S.hrSelfBreakFreedomPrompt),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: Text(S.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.hrSelfBreakFreedomNo),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.hrSelfBreakFreedomYes),
          ),
        ],
      ),
    );
    if (workerFree != null && mounted) {
      await _runAction(() => _cubit.endBreak(workerFree), S.hrSelfBreakEnded);
    }
  }

  Future<void> _runAction(
    Future<bool> Function() action,
    String success,
  ) async {
    final completed = await action();
    if (!mounted || !completed) return;
    ScaffoldMessenger.of(context)
      ..dismissAppToasts()
      ..showAppToast(SnackBar(content: Text(success)));
  }
}

class _AttendanceControlCard extends StatelessWidget {
  const _AttendanceControlCard({
    required this.state,
    required this.branchName,
    required this.onBranchChanged,
    required this.onClockIn,
    required this.onClockOut,
    required this.onStartBreak,
    required this.onEndBreak,
  });

  final HrSelfServiceState state;
  final String Function(Map<String, dynamic>) branchName;
  final ValueChanged<String?> onBranchChanged;
  final VoidCallback onClockIn;
  final VoidCallback onClockOut;
  final VoidCallback onStartBreak;
  final VoidCallback onEndBreak;

  @override
  Widget build(BuildContext context) {
    final openSession = state.openSession;
    final isOnBreak = state.isOnBreak;
    final statusLabel = openSession == null
        ? S.hrSelfNotClockedIn
        : isOnBreak
        ? S.hrSelfOnBreak
        : S.hrSelfWorking;
    final statusColor = openSession == null
        ? AppColor.greyColor
        : isOnBreak
        ? AppColor.adminWarning
        : AppColor.primaryColor;

    return AdminSectionCard(
      title: S.hrSelfCurrentStatus,
      leading: AppIcon(
        AppIcons.clock01,
        size: 18,
        color: AppColor.primaryColor,
      ),
      trailing: AdminStatusBadge(
        label: statusLabel,
        color: statusColor,
        labelColor: adminBodyColor(Theme.of(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (openSession == null) ...[
            if (state.branches.isEmpty)
              Text(
                S.hrSelfNoBranchAvailable,
                style: TextStyle(
                  color: _selfServiceSecondaryText(context),
                  fontSize: AppFontSizes.size12,
                  height: AppTextHeights.line1_5,
                ),
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: state.selectedBranchId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: S.hrSelfChooseBranch,
                  prefixIcon: const AppIcon(AppIcons.store01, size: 18),
                ),
                items: [
                  for (final branch in state.branches)
                    DropdownMenuItem<String>(
                      value: branch['id']?.toString(),
                      child: Text(
                        branchName(branch),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: state.actionBusy ? null : onBranchChanged,
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: state.actionBusy || state.selectedBranchId == null
                    ? null
                    : onClockIn,
                icon: state.actionBusy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const AppIcon(AppIcons.tick01, size: 18),
                label: Text(S.hrClockIn),
              ),
            ],
          ] else ...[
            _SessionDetailLine(
              icon: AppIcons.store01,
              label: S.hrBranch,
              value: branchName(openSession),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SessionDetailLine(
              icon: AppIcons.clock01,
              label: S.hrClockIn,
              value: _timeOnly(openSession['clock_in_local']?.toString()),
            ),
            for (final segment in _breakSegments(openSession)) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                S.hrSelfBreakSegment(
                  segment.segmentNo,
                  segment.start,
                  segment.end,
                ),
                style: TextStyle(
                  color: _selfServiceSecondaryText(context),
                  fontSize: AppFontSizes.size10_5,
                ),
              ),
              if (!segment.isOpen && segment.workerFree == null)
                Text(
                  S.hrSelfBreakFreedomNotRecorded,
                  style: const TextStyle(color: AppColor.adminWarning),
                )
              else if (segment.workerFree == false)
                Text(
                  S.hrSelfBreakFreedomReportedNo,
                  style: const TextStyle(color: AppColor.errorColor),
                ),
            ],
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: state.actionBusy
                      ? null
                      : isOnBreak
                      ? onEndBreak
                      : onStartBreak,
                  icon: AppIcon(
                    isOnBreak ? AppIcons.play : AppIcons.pause,
                    size: 17,
                  ),
                  label: Text(
                    isOnBreak ? S.hrSelfEndBreak : S.hrSelfStartBreak,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: state.actionBusy ? null : onClockOut,
                  icon: const AppIcon(AppIcons.logout01, size: 17),
                  label: Text(S.hrClockOut),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HowItWorksCard extends StatelessWidget {
  const _HowItWorksCard();

  @override
  Widget build(BuildContext context) => AdminSectionCard(
    title: S.hrSelfHowItWorks,
    leading: AppIcon(
      AppIcons.informationCircle,
      size: 18,
      color: AppColor.primaryColor,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InstructionLine(
          number: localizeDigits('1'),
          text: S.hrSelfStepChooseBranch,
        ),
        const SizedBox(height: AppSpacing.sm),
        _InstructionLine(
          number: localizeDigits('2'),
          text: S.hrSelfStepManageBreaks,
        ),
        const SizedBox(height: AppSpacing.sm),
        _InstructionLine(
          number: localizeDigits('3'),
          text: S.hrSelfStepClockOut,
        ),
      ],
    ),
  );
}

class _InstructionLine extends StatelessWidget {
  const _InstructionLine({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColor.secondaryColor,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Text(
          number,
          style: TextStyle(
            color: AppColor.primaryColor,
            fontSize: AppFontSizes.size10,
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            color: adminBodyColor(Theme.of(context)),
            fontSize: AppFontSizes.size11,
            height: AppTextHeights.line1_5,
          ),
        ),
      ),
    ],
  );
}

class _AttendanceHistoryCard extends StatelessWidget {
  const _AttendanceHistoryCard({
    required this.state,
    required this.branchName,
    required this.canRequestCorrection,
    required this.canRequestMissingCorrection,
    required this.missingCorrectionUnavailableMessage,
    required this.onRequestCorrection,
  });

  final HrSelfServiceState state;
  final String Function(Map<String, dynamic>) branchName;
  final bool canRequestCorrection;
  final bool canRequestMissingCorrection;
  final String missingCorrectionUnavailableMessage;
  final ValueChanged<Map<String, dynamic>> onRequestCorrection;

  @override
  Widget build(BuildContext context) => AdminSectionCard(
    title: S.hrSelfAttendanceHistory,
    subtitle: S.hrSelfAttendance,
    leading: AppIcon(
      AppIcons.calendar01,
      size: 18,
      color: AppColor.primaryColor,
    ),
    count: state.sessions.length,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.sessions.isEmpty)
          AdminEmptyState(
            icon: AppIcons.calendar01,
            message: S.hrSelfNoAttendance,
            compact: true,
          )
        else
          for (var index = 0; index < state.sessions.length; index++) ...[
            if (index > 0) const Divider(height: AppSpacing.lg),
            _AttendanceSessionRow(
              session: state.sessions[index],
              branchName: branchName,
              canRequestCorrection:
                  canRequestCorrection &&
                  state.sessions[index]['id']?.toString().isNotEmpty == true,
              correctionBusy: state.correctionBusy,
              onRequestCorrection: onRequestCorrection,
            ),
          ],
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed:
                canRequestCorrection &&
                    canRequestMissingCorrection &&
                    !state.correctionBusy
                ? () => onRequestCorrection(const <String, dynamic>{})
                : null,
            icon: const AppIcon(AppIcons.calendarAdd01, size: 16),
            label: Text(S.hrSelfMissingAttendance),
          ),
        ),
        if (canRequestCorrection && !canRequestMissingCorrection) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            missingCorrectionUnavailableMessage,
            style: TextStyle(
              color: adminMutedColor(Theme.of(context)),
              fontSize: AppFontSizes.size10_5,
            ),
          ),
        ],
        if (state.correctionError || !canRequestCorrection) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            state.correctionError
                ? S.hrSelfActionError
                : S.hrSelfCorrectionTimeZoneUnavailable,
            style: const TextStyle(color: AppColor.errorColor),
          ),
        ],
      ],
    ),
  );
}

class _AttendanceSessionRow extends StatelessWidget {
  const _AttendanceSessionRow({
    required this.session,
    required this.branchName,
    required this.canRequestCorrection,
    required this.correctionBusy,
    required this.onRequestCorrection,
  });

  final Map<String, dynamic> session;
  final String Function(Map<String, dynamic>) branchName;
  final bool canRequestCorrection;
  final bool correctionBusy;
  final ValueChanged<Map<String, dynamic>> onRequestCorrection;

  @override
  Widget build(BuildContext context) {
    final clockIn = session['clock_in_local']?.toString() ?? '';
    final clockOut = session['clock_out_local']?.toString();
    final workedMinutes = int.tryParse(
      session['worked_minutes']?.toString() ?? '',
    );
    final workedTime = workedMinutes == null
        ? '—'
        : localizeDigits(
            '${workedMinutes ~/ 60}:${(workedMinutes % 60).toString().padLeft(2, '0')}',
          );
    final timeRange =
        '${_timeOnly(clockIn)} — ${clockOut == null ? S.hrSelfClockOpen : _timeOnly(clockOut)}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColor.secondaryColor,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: const AppIcon(
            AppIcons.clock01,
            size: 19,
            color: AppColor.primaryColor,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _dateOnly(clockIn),
                style: TextStyle(
                  color: adminHeadingColor(Theme.of(context)),
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${branchName(session)} · $timeRange',
                style: TextStyle(
                  color: adminMutedColor(Theme.of(context)),
                  fontSize: AppFontSizes.size10_5,
                  height: AppTextHeights.line1_5,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${S.hrSelfWorkedHours}: $workedTime',
                style: TextStyle(
                  color: adminBodyColor(Theme.of(context)),
                  fontSize: AppFontSizes.size10_5,
                  height: AppTextHeights.line1_5,
                ),
              ),
              for (final segment in _breakSegments(session)) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  S.hrSelfBreakSegment(
                    segment.segmentNo,
                    segment.start,
                    segment.end,
                  ),
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
                if (!segment.isOpen && segment.workerFree == null)
                  Text(
                    S.hrSelfBreakFreedomNotRecorded,
                    style: const TextStyle(color: AppColor.adminWarning),
                  )
                else if (segment.workerFree == false)
                  Text(
                    S.hrSelfBreakFreedomReportedNo,
                    style: const TextStyle(color: AppColor.errorColor),
                  ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: canRequestCorrection && !correctionBusy
                      ? () => onRequestCorrection(session)
                      : null,
                  icon: correctionBusy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const AppIcon(AppIcons.clock01, size: 16),
                  label: Text(S.hrSelfRequestCorrection),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AttendanceCorrectionDraft {
  const _AttendanceCorrectionDraft({
    required this.clockInLocal,
    required this.clockOutLocal,
    required this.branchId,
    required this.reason,
  });

  final DateTime? clockInLocal;
  final DateTime? clockOutLocal;
  final String? branchId;
  final String reason;
}

class _AttendanceCorrectionDialog extends StatefulWidget {
  const _AttendanceCorrectionDialog({
    required this.session,
    required this.businessTimeZone,
    required this.branches,
    required this.branchName,
  });

  final Map<String, dynamic> session;
  final String businessTimeZone;
  final List<Map<String, dynamic>> branches;
  final String Function(Map<String, dynamic>) branchName;

  @override
  State<_AttendanceCorrectionDialog> createState() =>
      _AttendanceCorrectionDialogState();
}

class _AttendanceCorrectionDialogState
    extends State<_AttendanceCorrectionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late final DateTime? _currentClockIn;
  late final DateTime? _currentClockOut;
  DateTime? _proposedClockIn;
  DateTime? _proposedClockOut;
  String? _selectedBranchId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentClockIn = parseBusinessWallTime(widget.session['clock_in_local']);
    _currentClockOut = parseBusinessWallTime(widget.session['clock_out_local']);
    if (widget.session['id'] == null && widget.branches.length == 1) {
      _selectedBranchId = widget.branches.single['id']?.toString();
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrSelfRequestCorrection),
    content: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 520,
        maxHeight: MediaQuery.sizeOf(context).height * .68,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                S.hrSelfCorrectionHelp,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: adminMutedColor(Theme.of(context)),
                  height: AppTextHeights.line1_5,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${S.hrSelfCorrectionTimeZone}: ${widget.businessTimeZone}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: adminMutedColor(Theme.of(context))),
              ),
              if (widget.session['id'] == null) ...[
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _selectedBranchId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: S.hrSelfCorrectionBranch,
                    prefixIcon: const AppIcon(AppIcons.store01, size: 18),
                  ),
                  items: [
                    for (final branch in widget.branches)
                      DropdownMenuItem<String>(
                        value: branch['id']?.toString(),
                        child: Text(
                          widget.branchName(branch),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedBranchId = value),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? S.hrSelfCorrectionBranchRequired
                      : null,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _timeRow(
                label: S.hrClockIn,
                editLabel: S.hrSelfEditClockIn,
                current: _currentClockIn,
                proposed: _proposedClockIn,
                onPressed: () => _pickDateAndTime(isClockIn: true),
              ),
              const SizedBox(height: AppSpacing.sm),
              _timeRow(
                label: S.hrClockOut,
                editLabel: S.hrSelfEditClockOut,
                current: _currentClockOut,
                proposed: _proposedClockOut,
                onPressed: () => _pickDateAndTime(isClockIn: false),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _reason,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: S.hrSelfCorrectionReason,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) => value?.trim().isEmpty == true
                    ? S.hrSelfCorrectionReasonRequired
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColor.errorColor),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton.icon(
        onPressed: _submit,
        icon: const AppIcon(AppIcons.clock01, size: 16),
        label: Text(S.hrSelfCorrectionSubmit),
      ),
    ],
  );

  Widget _timeRow({
    required String label,
    required String editLabel,
    required DateTime? current,
    required DateTime? proposed,
    required VoidCallback onPressed,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '$label · ${S.hrSelfCorrectionCurrent}: ${_timeLabel(current)}',
        style: TextStyle(
          color: adminBodyColor(Theme.of(context)),
          fontSize: AppFontSizes.size10_5,
        ),
      ),
      if (proposed != null) ...[
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '${S.hrSelfCorrectionTime}: ${_timeLabel(proposed)}',
          style: TextStyle(
            color: AppColor.primaryColor,
            fontSize: AppFontSizes.size10_5,
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.xs),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: const AppIcon(AppIcons.calendar01, size: 16),
          label: Text(
            proposed == null && current == null
                ? S.hrSelfCorrectionSetTime
                : editLabel,
          ),
        ),
      ),
    ],
  );

  String _timeLabel(DateTime? value) {
    if (value == null) return S.hrNotRecorded;
    final date = MaterialLocalizations.of(context).formatMediumDate(value);
    final time = MaterialLocalizations.of(context)
        .formatTimeOfDay(TimeOfDay.fromDateTime(value));
    return localizeDigits('$date · $time');
  }

  Future<void> _pickDateAndTime({required bool isClockIn}) async {
    final current = isClockIn
        ? (_proposedClockIn ?? _currentClockIn)
        : (_proposedClockOut ?? _currentClockOut ?? _currentClockIn);
    final initial = current ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDate: DateTime.utc(initial.year, initial.month, initial.day),
      helpText: S.hrAttendanceDate,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: isClockIn ? S.hrClockIn : S.hrClockOut,
    );
    if (time == null || !mounted) return;
    final wallTime = DateTime.utc(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (isClockIn) {
        _proposedClockIn = wallTime;
      } else {
        _proposedClockOut = wallTime;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final clockIn = _changed(_proposedClockIn, _currentClockIn);
    final clockOut = _changed(_proposedClockOut, _currentClockOut);
    if (clockIn == null && clockOut == null) {
      setState(() => _error = S.hrSelfCorrectionNoChange);
      return;
    }
    final effectiveClockIn = _proposedClockIn ?? _currentClockIn;
    final effectiveClockOut = _proposedClockOut ?? _currentClockOut;
    if (effectiveClockIn == null) {
      setState(() => _error = S.hrSelfCorrectionNoChange);
      return;
    }
    if (effectiveClockOut != null &&
        !effectiveClockOut.isAfter(effectiveClockIn)) {
      setState(() => _error = S.hrSelfCorrectionOrderInvalid);
      return;
    }
    Navigator.of(context).pop(
      _AttendanceCorrectionDraft(
        clockInLocal: clockIn,
        clockOutLocal: clockOut,
        branchId: widget.session['id'] == null ? _selectedBranchId : null,
        reason: _reason.text.trim(),
      ),
    );
  }

  DateTime? _changed(DateTime? proposed, DateTime? current) {
    if (proposed == null) return null;
    if (current == null) return proposed;
    final same =
        proposed.year == current.year &&
        proposed.month == current.month &&
        proposed.day == current.day &&
        proposed.hour == current.hour &&
        proposed.minute == current.minute;
    return same ? null : proposed;
  }
}

class _SessionDetailLine extends StatelessWidget {
  const _SessionDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIcon(icon, size: 16, color: _selfServiceSecondaryText(context)),
      const SizedBox(width: AppSpacing.sm),
      Text(
        '$label: ',
        style: TextStyle(
          color: _selfServiceSecondaryText(context),
          fontSize: AppFontSizes.size10_5,
        ),
      ),
      Expanded(
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: adminHeadingColor(Theme.of(context)),
            fontSize: AppFontSizes.size11,
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
      ),
    ],
  );
}

List<_SelfBreakSegment> _breakSegments(Map<String, dynamic> session) {
  final raw = session['break_segments'] ?? session['actual_break_segments'];
  if (raw is! List) return const [];
  return [
    for (final value in raw.whereType<Map>())
      _SelfBreakSegment(
        segmentNo: int.tryParse('${value['segment_no'] ?? 0}') ?? 0,
        start: _timeOnly(value['started_at_local']?.toString()),
        end: value['ended_at_local'] == null
            ? S.hrSelfBreakOpen
            : _timeOnly(value['ended_at_local']?.toString()),
        workerFree: value['worker_free_attested'] is bool
            ? value['worker_free_attested'] as bool
            : null,
        isOpen: value['ended_at'] == null,
      ),
  ];
}

class _SelfBreakSegment {
  const _SelfBreakSegment({
    required this.segmentNo,
    required this.start,
    required this.end,
    required this.workerFree,
    required this.isOpen,
  });

  final int segmentNo;
  final String start;
  final String end;
  final bool? workerFree;
  final bool isOpen;
}

String _timeOnly(String? value) {
  if (value == null || value.isEmpty) return S.hrNotRecorded;
  final separator = value.indexOf(' ');
  return localizeDigits(separator < 0 ? value : value.substring(separator + 1));
}

String _dateOnly(String value) {
  if (value.isEmpty) return S.hrNotRecorded;
  final separator = value.indexOf(' ');
  return localizeDigits(separator < 0 ? value : value.substring(0, separator));
}

enum _SelfServiceSection {
  attendance,
  schedule,
  overtime,
  leave,
  deductions,
  requests,
}

class _MyDamageDeductionsCard extends StatelessWidget {
  const _MyDamageDeductionsCard({
    required this.deductions,
    required this.failed,
    required this.busy,
    required this.onRetry,
    required this.onAppeal,
    required this.onWithdraw,
    required this.onAcknowledge,
  });

  final List<Map<String, dynamic>> deductions;
  final bool failed, busy;
  final VoidCallback onRetry;
  final ValueChanged<Map<String, dynamic>> onAppeal, onWithdraw;
  final ValueChanged<Map<String, dynamic>> onAcknowledge;

  @override
  Widget build(BuildContext context) => AdminSectionCard(
    title: S.hrSelfDamageDeductions,
    subtitle: S.hrSelfDamageAppealHelp,
    leading: const AppIcon(
      AppIcons.coins01,
      size: 18,
      color: AppColor.primaryColor,
    ),
    count: deductions.length,
    child: failed
        ? AdminInlineError(
            message: S.hrSelfDamageDeductionsError,
            onRetry: onRetry,
          )
        : deductions.isEmpty
        ? AdminEmptyState(
            icon: AppIcons.coins01,
            message: S.hrSelfDamageNoDeductions,
            compact: true,
          )
        : Column(
            children: [
              for (var index = 0; index < deductions.length; index++) ...[
                if (index > 0) const Divider(height: AppSpacing.lg),
                _DamageDeductionRow(
                  deduction: deductions[index],
                  busy: busy,
                  onAppeal: () => onAppeal(deductions[index]),
                  onWithdraw: () => onWithdraw(deductions[index]),
                  onAcknowledge: () => onAcknowledge(deductions[index]),
                ),
              ],
            ],
          ),
  );
}

class _DamageDeductionRow extends StatelessWidget {
  const _DamageDeductionRow({
    required this.deduction,
    required this.busy,
    required this.onAppeal,
    required this.onWithdraw,
    required this.onAcknowledge,
  });

  final Map<String, dynamic> deduction;
  final bool busy;
  final VoidCallback onAppeal, onWithdraw;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final appealStatus = deduction['appeal_status']?.toString();
    final currency = AppLocale.instance.isArabic ? 'ر.س' : 'SAR';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${localizeDigits('${deduction['amount'] ?? ''}')} $currency',
          style: TextStyle(
            color: adminHeadingColor(Theme.of(context)),
            fontSize: AppFontSizes.size14,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${deduction['reason'] ?? ''} · ${deduction['effective_date'] ?? ''}',
        ),
        if (deduction['worker_notified_at'] != null)
          Text(
            '${S.hrSelfDamageNotifiedAt}: ${deduction['worker_notified_at']}',
          ),
        if (deduction['article91_notice_id'] != null) ...[
          const SizedBox(height: AppSpacing.xs),
          if ((deduction[AppLocale.instance.isArabic
                      ? 'notice_branch_name_ar'
                      : 'notice_branch_name_en'] ??
                  '')
              .toString()
              .isNotEmpty)
            Text(
              '${S.hrSelfDamageNoticeBranch}: ${deduction[AppLocale.instance.isArabic ? 'notice_branch_name_ar' : 'notice_branch_name_en']}',
            ),
          if ((deduction['notice_liability_evidence'] ?? '')
              .toString()
              .trim()
              .isNotEmpty)
            Text(
              '${S.hrSelfDamageNoticeEvidence}: ${deduction['notice_liability_evidence']}',
            ),
          if ((deduction['notice_delivery_method'] ?? '').toString().isNotEmpty)
            Text(
              '${S.hrSelfDamageNoticeDeliveryMethod}: ${deduction['notice_delivery_method']}',
            ),
          Text(S.hrSelfDamageReceiptOnly),
          if (deduction['notice_acknowledged_at'] != null)
            Text(
              '${S.hrSelfDamageNoticeReceived}: ${deduction['notice_acknowledged_at']}',
            )
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: busy ? null : onAcknowledge,
                child: Text(S.hrSelfDamageNoticeReceipt),
              ),
            ),
        ],
        if (deduction['claimed'] == true) Text(S.hrSelfDamageClaimed),
        if (appealStatus != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(switch (appealStatus) {
            'pending_review' => S.hrSelfDamageAppealPending,
            'worker_withdrew' => S.hrSelfDamageAppealWithdrawn,
            'employer_upheld' => S.hrSelfDamageAppealUpheld,
            'court_decided' => S.hrSelfDamageCourtDecided,
            _ => appealStatus,
          }),
        ],
        if (deduction['court_judgment_date'] != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${S.hrSelfDamageCourtDecided}: ${deduction['court_judgment_date']}',
          ),
          Text(
            '${S.hrSelfDamageCourtAward}: ${localizeDigits('${deduction['court_award_amount'] ?? 0}')} $currency',
          ),
          Text(
            '${S.hrSelfDamageRefundDue}: ${localizeDigits('${deduction['court_refund_due'] ?? 0}')} $currency',
          ),
          Text(
            '${S.hrSelfDamageRefundPaid}: ${localizeDigits('${deduction['court_refund_paid'] ?? 0}')} $currency',
          ),
          if (deduction['court_refund_deadline'] != null)
            Text(
              '${S.hrSelfDamageRefundDeadline}: ${deduction['court_refund_deadline']}',
            ),
          if (deduction['court_refund_overdue'] == true)
            Text(S.hrSelfDamageRefundOverdue),
        ],
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: appealStatus == null
              ? OutlinedButton.icon(
                  onPressed: busy ? null : onAppeal,
                  icon: const AppIcon(AppIcons.edit01, size: 16),
                  label: Text(S.hrSelfDamageAppeal),
                )
              : appealStatus == 'pending_review'
              ? OutlinedButton(
                  onPressed: busy ? null : onWithdraw,
                  child: Text(S.hrSelfDamageAppealWithdrawn),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _DamageAppealReasonDialog extends StatefulWidget {
  const _DamageAppealReasonDialog({required this.title, required this.helper});
  final String title, helper;

  @override
  State<_DamageAppealReasonDialog> createState() =>
      _DamageAppealReasonDialogState();
}

class _DamageAppealReasonDialogState extends State<_DamageAppealReasonDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: AppDimensions.dialogPickerWidth,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.helper),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _reason,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: S.hrSelfDamageAppealReason,
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: () {
          final value = _reason.text.trim();
          if (value.isEmpty) {
            setState(() => _error = S.requiredField);
            return;
          }
          Navigator.pop(context, value);
        },
        child: Text(S.save),
      ),
    ],
  );
}

class _MyRequestHistoryCard extends StatelessWidget {
  const _MyRequestHistoryCard({
    required this.requests,
    required this.failed,
    required this.onRetry,
  });

  final List<Map<String, dynamic>> requests;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AdminSectionCard(
    title: S.hrSelfRequestHistory,
    subtitle: S.hrSelfRequestHistoryHelp,
    leading: const AppIcon(
      AppIcons.transactionHistory,
      size: 18,
      color: AppColor.primaryColor,
    ),
    count: requests.length,
    child: failed
        ? AdminInlineError(
            message: S.hrSelfRequestHistoryError,
            onRetry: onRetry,
          )
        : requests.isEmpty
        ? AdminEmptyState(
            icon: AppIcons.transactionHistory,
            message: S.hrSelfNoRequestHistory,
            compact: true,
          )
        : Column(
            children: [
              for (var index = 0; index < requests.length; index++) ...[
                if (index > 0) const Divider(height: AppSpacing.lg),
                _MyRequestHistoryRow(
                  key: ValueKey(
                    '${requests[index]['request_type']}_${requests[index]['id']}',
                  ),
                  request: requests[index],
                ),
              ],
            ],
          ),
  );
}

class _MyRequestHistoryRow extends StatelessWidget {
  const _MyRequestHistoryRow({super.key, required this.request});

  final Map<String, dynamic> request;

  @override
  Widget build(BuildContext context) {
    final arabic = AppLocale.instance.isArabic;
    final type = request['request_type']?.toString() ?? '';
    final isLeave = type == 'leave';
    final title = isLeave
        ? (request[arabic ? 'type_name_ar' : 'type_name_en']
                      ?.toString()
                      .trim()
                      .isNotEmpty ==
                  true
              ? request[arabic ? 'type_name_ar' : 'type_name_en'].toString()
              : S.hrSelfLeaveRequestType)
        : S.hrSelfCorrectionHistory;
    final detail = isLeave
        ? _leavePeriod(context, request)
        : _correctionTimes(request);
    final submitted = request['created_at_local']?.toString().trim();
    final reviewed = request['reviewed_at_local']?.toString().trim();
    final reason = request['reason']?.toString().trim() ?? '';
    final reviewNote = request['review_note']?.toString().trim() ?? '';
    final status = request['status']?.toString() ?? 'pending';

    return Row(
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
          child: AppIcon(
            isLeave ? AppIcons.calendar01 : AppIcons.clock01,
            size: 18,
            color: AppColor.primaryColor,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: adminHeadingColor(Theme.of(context)),
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  detail,
                  style: TextStyle(
                    color: adminBodyColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
              if (submitted?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${S.hrSelfCreatedAt}: ${localizeDigits(submitted!)}',
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
              if (reviewed?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${S.hrSelfReviewedAt}: ${localizeDigits(reviewed!)}',
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
              if (reason.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  reason,
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
              if (reviewNote.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${S.hrSelfReviewNote}: $reviewNote',
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        AdminStatusBadge(
          label: _leaveStatusLabel(status),
          color: _leaveStatusColor(status),
        ),
      ],
    );
  }

  String _leavePeriod(BuildContext context, Map<String, dynamic> value) {
    final start = _historyDate(context, value['starts_on']);
    final end = _historyDate(context, value['ends_on']);
    final days = value['days']?.toString();
    if (start.isEmpty || end.isEmpty) return '';
    final period = '$start – $end';
    return days == null
        ? period
        : '$period · ${localizeDigits(days)} ${S.hrSelfDays}';
  }

  String _correctionTimes(Map<String, dynamic> value) {
    final clockIn = value['proposed_clock_in_local']?.toString().trim();
    final clockOut = value['proposed_clock_out_local']?.toString().trim();
    if (clockIn?.isNotEmpty != true && clockOut?.isNotEmpty != true) return '';
    final values = <String>[];
    if (clockIn?.isNotEmpty == true) values.add(localizeDigits(clockIn!));
    if (clockOut?.isNotEmpty == true) values.add(localizeDigits(clockOut!));
    return '${S.hrSelfCorrectionTime}: ${values.join(' – ')}';
  }

  String _historyDate(BuildContext context, Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty) return '';
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return localizeDigits(text);
    return localizeDigits(
      MaterialLocalizations.of(context).formatMediumDate(parsed),
    );
  }
}

class _MyScheduleCard extends StatelessWidget {
  const _MyScheduleCard({
    required this.schedules,
    required this.failed,
    required this.branchName,
    required this.onRetry,
  });

  final List<Map<String, dynamic>> schedules;
  final bool failed;
  final String Function(Map<String, dynamic>) branchName;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AdminSectionCard(
    title: S.hrSelfSchedules,
    subtitle: S.hrSelfScheduleHelp,
    leading: AppIcon(
      AppIcons.calendar01,
      size: 18,
      color: AppColor.primaryColor,
    ),
    count: schedules.length,
    child: failed
        ? AdminInlineError(message: S.hrSelfLoadError, onRetry: onRetry)
        : schedules.isEmpty
        ? AdminEmptyState(
            icon: AppIcons.calendar01,
            message: S.hrSelfNoSchedules,
            compact: true,
          )
        : Column(
            children: [
              for (var index = 0; index < schedules.length; index++) ...[
                if (index > 0) const Divider(height: AppSpacing.lg),
                _MyScheduleRow(
                  schedule: schedules[index],
                  branchName: branchName,
                ),
              ],
            ],
          ),
  );
}

class _MyScheduleRow extends StatelessWidget {
  const _MyScheduleRow({required this.schedule, required this.branchName});

  final Map<String, dynamic> schedule;
  final String Function(Map<String, dynamic>) branchName;

  @override
  Widget build(BuildContext context) {
    final start = _parseBusinessTime(schedule['start_local']);
    final end = _parseBusinessTime(schedule['end_local']);
    final scheduledDate = DateTime.tryParse('${schedule['date_local'] ?? ''}');
    final localizations = MaterialLocalizations.of(context);
    final date = scheduledDate == null
        ? S.hrNotRecorded
        : localizeDigits(localizations.formatMediumDate(scheduledDate));
    final time = start == null || end == null
        ? S.hrNotRecorded
        : '${_formatTime(context, start)} – ${_formatTime(context, end)}';
    final breakMinutes = int.tryParse('${schedule['break_minutes'] ?? 0}') ?? 0;
    return Row(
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
            AppIcons.clock01,
            size: 19,
            color: AppColor.primaryColor,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date,
                style: TextStyle(
                  color: adminHeadingColor(Theme.of(context)),
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${branchName(schedule)} · $time',
                style: TextStyle(
                  color: adminBodyColor(Theme.of(context)),
                  fontSize: AppFontSizes.size11,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${S.hrBreakMinutes}: ${localizeDigits('$breakMinutes')}',
                style: TextStyle(
                  color: adminMutedColor(Theme.of(context)),
                  fontSize: AppFontSizes.size10_5,
                ),
              ),
              if ('${schedule['note'] ?? ''}'.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${schedule['note']}',
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        AdminStatusBadge(
          label: S.hrSchedulePublished,
          color: AppColor.trendPositive,
        ),
      ],
    );
  }
}

class _MyLeaveCard extends StatelessWidget {
  const _MyLeaveCard({
    required this.types,
    required this.requests,
    required this.failed,
    required this.busy,
    required this.onRetry,
    required this.onRequest,
    required this.onCancel,
  });

  final List<Map<String, dynamic>> types;
  final List<Map<String, dynamic>> requests;
  final bool failed;
  final bool busy;
  final VoidCallback onRetry;
  final ValueChanged<List<HrLeaveType>> onRequest;
  final ValueChanged<HrLeaveRequest> onCancel;

  @override
  Widget build(BuildContext context) {
    final activeTypes = types
        .map(HrLeaveType.fromJson)
        .where((type) => type.isActive)
        .toList(growable: false);
    final requestable = activeTypes
        .where((type) => !type.requiresDocument)
        .toList(growable: false);
    final leaveRequests = requests
        .map(HrLeaveRequest.fromJson)
        .toList(growable: false);
    return AdminSectionCard(
      title: S.hrSelfLeave,
      subtitle: S.hrSelfLeaveHelp,
      leading: AppIcon(
        AppIcons.calendar01,
        size: 18,
        color: AppColor.primaryColor,
      ),
      count: requests.length,
      trailing: FilledButton.icon(
        onPressed: failed || busy || requestable.isEmpty
            ? null
            : () => onRequest(requestable),
        icon: busy
            ? const SizedBox.square(
                dimension: 15,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const AppIcon(AppIcons.add01, size: 16),
        label: Text(S.hrSelfRequestLeave),
      ),
      child: failed
          ? AdminInlineError(message: S.hrSelfLoadError, onRetry: onRetry)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (activeTypes.any((type) => type.requiresDocument)) ...[
                  _LeaveNotice(message: S.hrSelfDocumentUploadUnavailable),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (activeTypes.isEmpty)
                  AdminEmptyState(
                    icon: AppIcons.calendar01,
                    message: S.hrSelfNoLeaveTypes,
                    compact: true,
                  )
                else if (leaveRequests.isEmpty)
                  AdminEmptyState(
                    icon: AppIcons.calendar01,
                    message: S.hrSelfNoRequests,
                    compact: true,
                  )
                else
                  for (
                    var index = 0;
                    index < leaveRequests.length;
                    index++
                  ) ...[
                    if (index > 0) const Divider(height: AppSpacing.lg),
                    _MyLeaveRequestRow(
                      request: leaveRequests[index],
                      busy: busy,
                      onCancel: () => onCancel(leaveRequests[index]),
                    ),
                  ],
              ],
            ),
    );
  }
}

class _MyLeaveRequestRow extends StatelessWidget {
  const _MyLeaveRequestRow({
    required this.request,
    required this.busy,
    required this.onCancel,
  });

  final HrLeaveRequest request;
  final bool busy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final arabic = AppLocale.instance.isArabic;
    final period =
        '${_displayDate(context, request.startsOn)} – ${_displayDate(context, request.endsOn)}';
    final remainingDays = request.balance?['remaining_days']?.toString() ?? '—';
    final canCancel =
        request.status == 'pending' || request.status == 'approved';
    return Row(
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
            AppIcons.calendar01,
            size: 18,
            color: AppColor.primaryColor,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                request.typeName(arabic),
                style: TextStyle(
                  color: adminHeadingColor(Theme.of(context)),
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '$period · ${localizeDigits('${request.days}')} ${S.hrSelfDays}',
                style: TextStyle(
                  color: adminBodyColor(Theme.of(context)),
                  fontSize: AppFontSizes.size10_5,
                ),
              ),
              if (request.reason.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  request.reason,
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
              if (request.balance != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${S.hrSelfDaysRemaining}: ${localizeDigits(remainingDays)}',
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AdminStatusBadge(
              label: _leaveStatusLabel(request.status),
              color: _leaveStatusColor(request.status),
            ),
            if (canCancel) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                onPressed: busy ? null : onCancel,
                child: Text(S.hrSelfCancel),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _LeaveNotice extends StatelessWidget {
  const _LeaveNotice({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: AppColor.adminAccentSurface,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Text(
      message,
      style: TextStyle(
        color: adminBodyColor(Theme.of(context)),
        fontSize: AppFontSizes.size10_5,
        height: AppTextHeights.line1_5,
      ),
    ),
  );
}

class _LeaveDraft {
  const _LeaveDraft({
    required this.typeId,
    required this.startsOn,
    required this.endsOn,
    required this.reason,
  });

  final String typeId;
  final DateTime startsOn;
  final DateTime endsOn;
  final String reason;
}

class _LeaveRequestDialog extends StatefulWidget {
  const _LeaveRequestDialog({required this.types});
  final List<HrLeaveType> types;

  @override
  State<_LeaveRequestDialog> createState() => _LeaveRequestDialogState();
}

class _LeaveRequestDialogState extends State<_LeaveRequestDialog> {
  final _reasonController = TextEditingController();
  String? _typeId;
  DateTime _startsOn = DateUtils.dateOnly(DateTime.now());
  DateTime _endsOn = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    if (widget.types.isNotEmpty) _typeId = widget.types.first.id;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrSelfRequestLeave),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _typeId,
            decoration: InputDecoration(labelText: S.hrSelfLeaveType),
            items: [
              for (final type in widget.types)
                DropdownMenuItem(
                  value: type.id,
                  child: Text(type.label(AppLocale.instance.isArabic)),
                ),
            ],
            onChanged: (value) => setState(() => _typeId = value),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _LeaveDateButton(
                  label: S.hrSelfStartDate,
                  date: _startsOn,
                  onTap: () => _pickDate(start: true),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _LeaveDateButton(
                  label: S.hrSelfEndDate,
                  date: _endsOn,
                  onTap: () => _pickDate(start: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _reasonController,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(labelText: S.hrSelfReason),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: _typeId == null
            ? null
            : () {
                if (_endsOn.isBefore(_startsOn)) {
                  setState(() => _endsOn = _startsOn);
                }
                Navigator.of(context).pop(
                  _LeaveDraft(
                    typeId: _typeId!,
                    startsOn: _startsOn,
                    endsOn: _endsOn,
                    reason: _reasonController.text,
                  ),
                );
              },
        child: Text(S.hrSelfSubmit),
      ),
    ],
  );

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _startsOn : _endsOn;
    final value = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (start) {
        _startsOn = DateUtils.dateOnly(value);
        if (_endsOn.isBefore(_startsOn)) _endsOn = _startsOn;
      } else {
        _endsOn = DateUtils.dateOnly(value);
      }
    });
  }
}

class _LeaveDateButton extends StatelessWidget {
  const _LeaveDateButton({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.all(AppSpacing.sm),
      alignment: AlignmentDirectional.centerStart,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: AppFontSizes.size10)),
        const SizedBox(height: AppSpacing.xxs),
        Text(_displayDate(context, date)),
      ],
    ),
  );
}

String _displayDate(BuildContext context, DateTime date) =>
    localizeDigits(MaterialLocalizations.of(context).formatMediumDate(date));

String _formatTime(BuildContext context, DateTime date) => localizeDigits(
  MaterialLocalizations.of(context)
      .formatTimeOfDay(TimeOfDay.fromDateTime(date)),
);

DateTime? _parseBusinessTime(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return null;
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}

String _leaveStatusLabel(String status) => switch (status) {
  'approved' => HrLeaveStrings.approved,
  'rejected' => HrLeaveStrings.rejected,
  'cancelled' => HrLeaveStrings.cancelled,
  _ => HrLeaveStrings.pending,
};

Color _leaveStatusColor(String status) => switch (status) {
  'approved' => AppColor.trendPositive,
  'rejected' || 'cancelled' => AppColor.trendNegative,
  _ => AppColor.adminWarning,
};
