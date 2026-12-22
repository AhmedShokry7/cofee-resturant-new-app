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
import '../manager/hr_self_service_cubit.dart';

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
                      _SelfServiceSection.leave,
                      S.hrSelfLeave,
                      AppIcons.calendar01,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                switch (_section) {
                  _SelfServiceSection.attendance => _attendanceContent(state),
                  _SelfServiceSection.schedule => _scheduleContent(state),
                  _SelfServiceSection.leave => _leaveContent(state),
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

  Widget _sectionChip(
    _SelfServiceSection section,
    String label,
    IconData icon,
  ) => ChoiceChip(
    selected: _section == section,
    avatar: AppIcon(icon, size: 16),
    label: Text(label),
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
                  onEndBreak: () =>
                      _runAction(_cubit.endBreak, S.hrSelfBreakEnded),
                ),
              ),
              SizedBox(width: width, child: const _HowItWorksCard()),
            ],
          );
        },
      ),
      const SizedBox(height: AppSpacing.md),
      _AttendanceHistoryCard(state: state, branchName: _sessionBranchName),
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
        ? AppColor.adminMuted
        : isOnBreak
        ? AppColor.adminWarning
        : AppColor.trendPositive;

    return AdminSectionCard(
      title: S.hrSelfCurrentStatus,
      leading: AppIcon(
        AppIcons.clock01,
        size: 18,
        color: AppColor.primaryColor,
      ),
      trailing: AdminStatusBadge(label: statusLabel, color: statusColor),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (openSession == null) ...[
            if (state.branches.isEmpty)
              Text(
                S.hrSelfNoBranchAvailable,
                style: TextStyle(
                  color: adminMutedColor(Theme.of(context)),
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
  const _AttendanceHistoryCard({required this.state, required this.branchName});

  final HrSelfServiceState state;
  final String Function(Map<String, dynamic>) branchName;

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
    child: state.sessions.isEmpty
        ? AdminEmptyState(
            icon: AppIcons.calendar01,
            message: S.hrSelfNoAttendance,
            compact: true,
          )
        : Column(
            children: [
              for (var index = 0; index < state.sessions.length; index++) ...[
                if (index > 0) const Divider(height: AppSpacing.lg),
                _AttendanceSessionRow(
                  session: state.sessions[index],
                  branchName: branchName,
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
  });

  final Map<String, dynamic> session;
  final String Function(Map<String, dynamic>) branchName;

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
            ],
          ),
        ),
      ],
    );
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
      AppIcon(icon, size: 16, color: adminMutedColor(Theme.of(context))),
      const SizedBox(width: AppSpacing.sm),
      Text(
        '$label: ',
        style: TextStyle(
          color: adminMutedColor(Theme.of(context)),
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

enum _SelfServiceSection { attendance, schedule, leave }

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
