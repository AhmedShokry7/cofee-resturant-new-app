import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/locale/app_locale.dart';
import '../../../core/locale/app_strings.dart';
import '../../../core/theme/app_color.dart';
import '../../../core/theme/app_icons.dart';
import '../../../shared/widgets/admin_directory_panel.dart';
import '../../../shared/widgets/admin_inline_error.dart';
import '../../../shared/widgets/admin_page_frame.dart';
import '../../../shared/widgets/admin_page_header.dart';
import '../../../shared/widgets/admin_state_view.dart';
import '../../../shared/widgets/app_icon.dart';
import 'hr_settings_cubit.dart';
import 'hr_leave_policy_strings.dart';
import 'hr_settlement_policy_strings.dart';
import 'hr_settings_repository.dart';
import '../presentation/strings/hr_employee_strings.dart';

class HrSettingsPage extends StatefulWidget {
  const HrSettingsPage({super.key, required this.canManage, this.cubit});

  final bool canManage;
  final HrSettingsCubit? cubit;

  @override
  State<HrSettingsPage> createState() => _HrSettingsPageState();
}

class _HrSettingsPageState extends State<HrSettingsPage> {
  late final HrSettingsCubit _cubit;
  late final bool _ownsCubit;
  final _formKey = GlobalKey<FormState>();
  final _timeZone = TextEditingController();
  final _grace = TextEditingController();
  final _late = TextEditingController();
  final _early = TextEditingController();
  final _absence = TextEditingController();
  final _cap = TextEditingController();
  final _unpaid = TextEditingController();
  final _prorationSource = TextEditingController();
  final _prorationNote = TextEditingController();
  final _leaveAnnual = TextEditingController();
  final _leaveCarryover = TextEditingController();
  final _leaveSource = TextEditingController();
  final _leaveNote = TextEditingController();
  final _settlementCurrency = TextEditingController();
  final _settlementRule = TextEditingController();
  final _settlementSource = TextEditingController();
  final _workHourPolicyReference = TextEditingController();
  final _article99JobTitle = TextEditingController();
  final _article99Activity = TextEditingController();
  final _article99Source = TextEditingController();
  bool _cashierDeductions = false;
  bool _seeded = false;
  String? _workHourBasis;
  String? _article99StaffId;
  int _article99DailyLimitMinutes = 540;
  bool _article99ActivityVerified = false;
  bool _article99JobVerified = false;
  DateTime _article99EffectiveFrom = DateTime.now();
  DateTime _workHourPolicyEffectiveOn = DateTime.now();
  DateTime _prorationStart = _nextMonth();
  DateTime? _prorationEnd;
  String _prorationMethod = 'calendar_days';
  String? _leavePolicyTypeId;
  DateTime _leaveEffectiveFrom = _currentYearStart();
  DateTime? _leaveEffectiveTo;
  String? _leaveAccrualMethod;
  String? _leaveDayCountBasis;
  DateTime _settlementEffectiveFrom = _currentYearStart();
  DateTime? _settlementEffectiveTo;

  static DateTime _nextMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1);
  }

  static DateTime _currentYearStart() => DateTime(DateTime.now().year);

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrSettingsCubit();
    if (_ownsCubit && widget.canManage) _cubit.load();
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    _timeZone.dispose();
    _grace.dispose();
    _late.dispose();
    _early.dispose();
    _absence.dispose();
    _cap.dispose();
    _unpaid.dispose();
    _prorationSource.dispose();
    _prorationNote.dispose();
    _leaveAnnual.dispose();
    _leaveCarryover.dispose();
    _leaveSource.dispose();
    _leaveNote.dispose();
    _settlementCurrency.dispose();
    _settlementRule.dispose();
    _settlementSource.dispose();
    _workHourPolicyReference.dispose();
    _article99JobTitle.dispose();
    _article99Activity.dispose();
    _article99Source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocConsumer<HrSettingsCubit, HrSettingsState>(
      listenWhen: (previous, current) =>
          current.status == HrSettingsStatus.ready &&
          (!(_seeded) || (previous.saving && !current.saving)),
      listener: (context, state) {
        _seed(state.values, onlyHiddenRates: _seeded);
      },
      builder: (context, state) {
        if (!widget.canManage) {
          return AdminFailureView(message: S.errorNoPermission);
        }
        if (state.status == HrSettingsStatus.loading && state.values.isEmpty) {
          return const AdminLoadingView();
        }
        if (state.status == HrSettingsStatus.failure && state.values.isEmpty) {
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
                title: S.hrSettings,
                subtitle: S.hrHiddenPolicyKeep,
                subtitleColor: Theme.of(context).brightness == Brightness.dark
                    ? AppColor.darkTextSecondary
                    : AppColor.greyColor,
                actions: [
                  FilledButton.icon(
                    onPressed: state.saving ? null : _save,
                    icon: state.saving
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                    label: Text(S.hrSettingsSave),
                  ),
                ],
              ),
              if (state.error != null) AdminInlineError(message: state.error!),
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _workHourPolicyPanel(state),
                              const SizedBox(height: AppSpacing.md),
                              _article99EmployeePolicyPanel(state),
                              const SizedBox(height: AppSpacing.md),
                              AdminDirectoryPanel(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _section(S.hrAttendance),
                                    _field(
                                      _timeZone,
                                      S.hrTimeZone,
                                      required: true,
                                    ),
                                    _field(
                                      _grace,
                                      S.hrLateGrace,
                                      required: true,
                                      integer: true,
                                      max: 240,
                                    ),
                                    const Divider(height: AppSpacing.lg),
                                    _field(
                                      _late,
                                      S.hrLateMinuteRate,
                                      decimal: true,
                                      max: 10000,
                                    ),
                                    _field(
                                      _early,
                                      S.hrEarlyMinuteRate,
                                      decimal: true,
                                      max: 10000,
                                    ),
                                    _field(
                                      _absence,
                                      S.hrAbsenceDayRate,
                                      decimal: true,
                                      max: 100000,
                                    ),
                                    _field(
                                      _unpaid,
                                      S.hrUnpaidLeaveRate,
                                      decimal: true,
                                      max: 100000,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AdminDirectoryPanel(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _section(S.hrFinance),
                                    Material(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surface,
                                      child: SwitchListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(S.hrCashierDeductions),
                                        value: _cashierDeductions,
                                        onChanged: state.saving
                                            ? null
                                            : (value) => setState(
                                                () =>
                                                    _cashierDeductions = value,
                                              ),
                                      ),
                                    ),
                                    _field(
                                      _cap,
                                      S.hrDeductionCap,
                                      decimal: true,
                                      max: 100,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              _prorationPolicyPanel(state),
                              const SizedBox(height: AppSpacing.md),
                              _leavePolicyPanel(state),
                              const SizedBox(height: AppSpacing.md),
                              _settlementPolicyPanel(state),
                              const SizedBox(height: AppSpacing.xxl),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  void _seed(Map<String, dynamic> values, {bool onlyHiddenRates = false}) {
    if (!onlyHiddenRates) {
      _timeZone.text = values['business_time_zone']?.toString() ?? '';
      _grace.text = values['late_grace_minutes']?.toString() ?? '0';
      _cashierDeductions = values['cashier_deduction_allowed'] == true;
      final basis = values['standard_work_hour_basis']?.toString();
      _workHourBasis = basis == 'daily' || basis == 'weekly' ? basis : null;
      _workHourPolicyReference.text =
          values['standard_work_hour_reference']?.toString() ?? '';
      final effectiveOn = DateTime.tryParse(
        values['standard_work_hour_effective_on']?.toString() ?? '',
      );
      if (effectiveOn != null) {
        _workHourPolicyEffectiveOn = effectiveOn;
      }
    }
    _setMasked(_late, values['late_minute_rate']);
    _setMasked(_early, values['early_minute_rate']);
    _setMasked(_absence, values['absence_day_rate']);
    _setMasked(_cap, values['max_salary_deduction_percent']);
    _setMasked(_unpaid, values['unpaid_leave_day_rate']);
    if (!onlyHiddenRates) {
      _seeded = true;
      if (mounted) setState(() {});
    }
  }

  Widget _workHourPolicyPanel(HrSettingsState state) => AdminDirectoryPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(S.hrStandardWorkHourPolicy),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(
            S.hrStandardWorkHourPolicyHelp,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        DropdownButtonFormField<String>(
          key: const ValueKey('hrStandardWorkHourBasis'),
          initialValue: _workHourBasis,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: S.hrStandardWorkHourPolicy,
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(value: 'daily', child: Text(S.hrWorkHourDaily)),
            DropdownMenuItem(value: 'weekly', child: Text(S.hrWorkHourWeekly)),
          ],
          onChanged: state.saving
              ? null
              : (value) => setState(() => _workHourBasis = value),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hrStandardWorkHourReference'),
          controller: _workHourPolicyReference,
          enabled: !state.saving,
          decoration: InputDecoration(
            labelText: S.hrWorkHourPolicyReference,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          key: const ValueKey('hrStandardWorkHourEffectiveOn'),
          onPressed: state.saving ? null : _chooseWorkHourPolicyDate,
          icon: const Icon(Icons.event_outlined),
          label: Text(
            '${S.hrWorkHourPolicyEffectiveOn}: ${MaterialLocalizations.of(context).formatMediumDate(_workHourPolicyEffectiveOn)}',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            key: const ValueKey('hrSaveStandardWorkHourPolicy'),
            onPressed: state.saving ? null : _saveWorkHourPolicy,
            icon: state.saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(AppIcons.checkmarkCircle01, size: 17),
            label: Text(S.hrWorkHourPolicySave),
          ),
        ),
      ],
    ),
  );

  Future<void> _chooseWorkHourPolicyDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _workHourPolicyEffectiveOn,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _workHourPolicyEffectiveOn = picked);
    }
  }

  Future<void> _saveWorkHourPolicy() async {
    if (!widget.canManage) return;
    final reference = _workHourPolicyReference.text.trim();
    if (_workHourBasis == null ||
        reference.length < 3 ||
        reference.length > 200) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrWorkHourPolicyRequired)));
      return;
    }
    final saved = await _cubit.saveScheduleWorkHourPolicy(
      basis: _workHourBasis!,
      sourceReference: reference,
      effectiveOn: _workHourPolicyEffectiveOn,
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrWorkHourPolicySaved)));
    }
  }

  Widget _article99EmployeePolicyPanel(HrSettingsState state) {
    final employees = (state.values['article99_employees'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .where((row) => (row['staff_id']?.toString() ?? '').isNotEmpty)
        .toList(growable: false);
    final policies =
        (state.values['article99_employee_work_hour_policies'] as List? ??
                const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
    final selectedExists = employees.any(
      (row) => row['staff_id']?.toString() == _article99StaffId,
    );
    return AdminDirectoryPanel(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _section(HrEmployeeStrings.article99Title),
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                HrEmployeeStrings.article99Help,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (_workHourBasis != 'daily')
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Text(S.hrArticle99RequiresDailyBasis),
              ),
            DropdownButtonFormField<String>(
              key: const ValueKey('hrArticle99Employee'),
              initialValue: selectedExists ? _article99StaffId : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.article99Employee,
                border: const OutlineInputBorder(),
              ),
              items: employees
                  .map(
                    (employee) => DropdownMenuItem(
                      value: employee['staff_id'].toString(),
                      child: Text(
                        employee['full_name']?.toString() ??
                            employee['email']?.toString() ??
                            HrEmployeeStrings.noValue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(growable: false),
              onChanged: state.saving || _workHourBasis != 'daily'
                  ? null
                  : (value) => setState(() {
                      _article99StaffId = value;
                      final employee = employees
                          .where((row) => row['staff_id']?.toString() == value)
                          .firstOrNull;
                      _article99JobTitle.text =
                          employee?['job_title']?.toString() ?? '';
                    }),
            ),
            if (employees.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(HrEmployeeStrings.article99NoEmployees),
              ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              key: const ValueKey('hrArticle99DailyLimit'),
              initialValue: _article99DailyLimitMinutes,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.article99DailyLimit,
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(
                  value: 480,
                  child: Text(HrEmployeeStrings.article99EightHours),
                ),
                DropdownMenuItem(
                  value: 540,
                  child: Text(HrEmployeeStrings.article99NineHours),
                ),
                DropdownMenuItem(
                  value: 420,
                  child: Text(HrEmployeeStrings.article99SevenHours),
                ),
              ],
              onChanged: state.saving || _workHourBasis != 'daily'
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _article99DailyLimitMinutes = value);
                      }
                    },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const ValueKey('hrArticle99JobTitle'),
              controller: _article99JobTitle,
              enabled: !state.saving && _workHourBasis == 'daily',
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.article99JobTitle,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const ValueKey('hrArticle99Activity'),
              controller: _article99Activity,
              enabled: !state.saving && _workHourBasis == 'daily',
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.article99EstablishmentActivity,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const ValueKey('hrArticle99Source'),
              controller: _article99Source,
              enabled: !state.saving && _workHourBasis == 'daily',
              decoration: InputDecoration(
                labelText: HrEmployeeStrings.article99Source,
                border: const OutlineInputBorder(),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _article99ActivityVerified,
              onChanged: state.saving || _workHourBasis != 'daily'
                  ? null
                  : (value) => setState(
                      () => _article99ActivityVerified = value ?? false,
                    ),
              title: Text(HrEmployeeStrings.article99ConfirmActivity),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _article99JobVerified,
              onChanged: state.saving || _workHourBasis != 'daily'
                  ? null
                  : (value) =>
                        setState(() => _article99JobVerified = value ?? false),
              title: Text(HrEmployeeStrings.article99ConfirmJob),
            ),
            OutlinedButton.icon(
              key: const ValueKey('hrArticle99EffectiveFrom'),
              onPressed: state.saving || _workHourBasis != 'daily'
                  ? null
                  : _chooseArticle99EffectiveDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                '${S.hrWorkHourPolicyEffectiveOn}: ${MaterialLocalizations.of(context).formatMediumDate(_article99EffectiveFrom)}',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                key: const ValueKey('hrSaveArticle99EmployeePolicy'),
                onPressed: state.saving || _workHourBasis != 'daily'
                    ? null
                    : _saveArticle99EmployeePolicy,
                icon: state.saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                label: Text(HrEmployeeStrings.article99Save),
              ),
            ),
            if (policies.isNotEmpty) ...[
              const Divider(height: AppSpacing.lg),
              for (final policy in policies)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${policy['staff_name'] ?? HrEmployeeStrings.noValue} · ${switch (policy['daily_work_limit_minutes']) {
                      420 => HrEmployeeStrings.article99SevenHours,
                      480 => HrEmployeeStrings.article99EightHours,
                      _ => HrEmployeeStrings.article99NineHours,
                    }}',
                  ),
                  subtitle: Text(
                    '${policy['job_title'] ?? ''} · ${policy['establishment_activity'] ?? ''}\n${policy['source_reference'] ?? ''}\n${policy['currently_applies'] == true ? HrEmployeeStrings.article99CurrentlyApplies : HrEmployeeStrings.article99NeedsReview}',
                  ),
                  isThreeLine: true,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _chooseArticle99EffectiveDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _article99EffectiveFrom,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _article99EffectiveFrom = picked);
    }
  }

  Future<void> _saveArticle99EmployeePolicy() async {
    if (!widget.canManage) return;
    final staffId = _article99StaffId;
    final jobTitle = _article99JobTitle.text.trim();
    final activity = _article99Activity.text.trim();
    final source = _article99Source.text.trim();
    if (staffId == null ||
        jobTitle.length < 2 ||
        activity.length < 2 ||
        source.length < 3 ||
        !_article99ActivityVerified ||
        !_article99JobVerified) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(HrEmployeeStrings.article99Required)),
      );
      return;
    }
    final saved = await _cubit.saveArticle99EmployeeWorkHourPolicy(
      staffId: staffId,
      dailyWorkLimitMinutes: _article99DailyLimitMinutes,
      jobTitle: jobTitle,
      establishmentActivity: activity,
      sourceReference: source,
      effectiveFrom: _article99EffectiveFrom,
    );
    if (saved && mounted) {
      _article99JobTitle.clear();
      _article99Activity.clear();
      _article99Source.clear();
      setState(() {
        _article99ActivityVerified = false;
        _article99JobVerified = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showAppToast(SnackBar(content: Text(HrEmployeeStrings.article99Saved)));
    }
  }

  Widget _prorationPolicyPanel(HrSettingsState state) => AdminDirectoryPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(S.hrProrationPolicy),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(
            S.hrProrationPolicyHelp,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        DropdownButtonFormField<String>(
          initialValue: _prorationMethod,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: S.hrProrationMethod,
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(
              value: 'calendar_days',
              child: Text(
                S.hrProrationCalendarDays,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            DropdownMenuItem(
              value: 'fixed_30',
              child: Text(
                S.hrProrationFixed30,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          onChanged: state.policySaving
              ? null
              : (value) {
                  if (value != null) {
                    setState(() => _prorationMethod = value);
                  }
                },
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: state.policySaving ? null : _chooseProrationStart,
              icon: const AppIcon(AppIcons.calendar03, size: 17),
              label: Text(
                '${S.hrPolicyEffectiveFrom}: ${_monthLabel(_prorationStart)}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: state.policySaving ? null : _chooseProrationEnd,
              icon: const AppIcon(AppIcons.calendar03, size: 17),
              label: Text(
                _prorationEnd == null
                    ? S.hrPolicyNoEndDate
                    : '${S.hrPolicyEffectiveTo}: ${_monthLabel(_prorationEnd!)}',
              ),
            ),
            if (_prorationEnd != null)
              IconButton(
                tooltip: S.hrPolicyClearEndDate,
                onPressed: state.policySaving
                    ? null
                    : () => setState(() => _prorationEnd = null),
                icon: const AppIcon(AppIcons.cancelCircle, size: 18),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hrProrationSource'),
          controller: _prorationSource,
          enabled: !state.policySaving,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: S.hrPolicySourceReference,
            helperText: S.hrPolicySourceHelp,
            helperStyle: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColor.greyColor),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _prorationNote,
          enabled: !state.policySaving,
          maxLength: 1000,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: S.hrPolicyNote,
            border: const OutlineInputBorder(),
          ),
        ),
        if (state.prorationError != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AdminInlineError(message: state.prorationError!),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: state.policySaving ? null : _saveProrationDraft,
            icon: state.policySaving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(AppIcons.note01, size: 17),
            label: Text(S.hrPolicySaveDraft),
          ),
        ),
        const Divider(height: AppSpacing.xxl),
        _section(S.hrPolicyHistory),
        if (state.prorationPolicies.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              state.prorationError == null
                  ? S.hrPolicyHistoryEmpty
                  : S.hrPolicyHistoryUnavailable,
            ),
          )
        else
          ...state.prorationPolicies.map(
            (policy) => _prorationPolicyRow(policy, state),
          ),
      ],
    ),
  );

  Widget _prorationPolicyRow(
    HrPayrollProrationPolicy policy,
    HrSettingsState state,
  ) {
    final canApprove =
        policy.status == 'draft' &&
        policy.preparedBy != state.prorationRequestedBy &&
        state.prorationRequestedBy != null;
    final preparedBy = policy.preparedByName?.trim().isNotEmpty == true
        ? policy.preparedByName!
        : policy.preparedBy ?? S.auditUnknownActor;
    final approvedBy = policy.approvedByName?.trim().isNotEmpty == true
        ? policy.approvedByName!
        : policy.approvedBy;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${S.hrPolicyVersion} ${policy.version}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Chip(label: Text(_policyStatusLabel(policy.status))),
                  Text(_policyMethodLabel(policy.method)),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${S.hrPolicyEffectiveFrom}: ${_monthLabel(policy.effectiveFrom)} · '
                '${S.hrPolicyEffectiveTo}: ${policy.effectiveTo == null ? S.hrPolicyNoEndDate : _monthLabel(policy.effectiveTo!)}',
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('${S.hrPolicySourceReference}: ${policy.sourceReference}'),
              if ((policy.note ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text('${S.hrPolicyNote}: ${policy.note}'),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text('${S.hrPolicyPreparedBy}: $preparedBy'),
              if (approvedBy != null)
                Text('${S.hrPolicyApprovedBy}: $approvedBy'),
              if (canApprove) ...[
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: state.policySaving
                        ? null
                        : () => _approveProrationPolicy(policy),
                    icon: const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                    label: Text(S.hrPolicyApprove),
                  ),
                ),
              ] else if (policy.status == 'draft')
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(S.hrPolicyMakerCannotApprove),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _leavePolicyPanel(HrSettingsState state) {
    final types = state.leavePolicyTypes;
    final selectedId =
        types.any((type) => type['id']?.toString() == _leavePolicyTypeId)
        ? _leavePolicyTypeId
        : types.isEmpty
        ? null
        : types.first['id']?.toString();
    final currentYear = DateTime.now().year;
    final yearStart = DateTime(currentYear);
    final yearEnd = DateTime(currentYear, 12, 31);

    return AdminDirectoryPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(HrLeavePolicyStrings.title),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              HrLeavePolicyStrings.help,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          if (types.isEmpty)
            Text(state.leavePolicyError ?? HrLeavePolicyStrings.historyEmpty)
          else ...[
            DropdownButtonFormField<String>(
              initialValue: selectedId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: HrLeavePolicyStrings.leaveType,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final type in types)
                  DropdownMenuItem(
                    value: type['id']?.toString(),
                    child: Text(_leaveTypeName(type)),
                  ),
              ],
              onChanged: state.policySaving
                  ? null
                  : (value) => setState(() => _leavePolicyTypeId = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: state.policySaving ? null : _chooseLeaveStart,
                  icon: const AppIcon(AppIcons.calendar03, size: 17),
                  label: Text(
                    '${HrLeavePolicyStrings.effectiveFrom}: ${_monthLabel(_leaveEffectiveFrom)}',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: state.policySaving ? null : _chooseLeaveEnd,
                  icon: const AppIcon(AppIcons.calendar03, size: 17),
                  label: Text(
                    _leaveEffectiveTo == null
                        ? HrLeavePolicyStrings.noEndDate
                        : '${HrLeavePolicyStrings.effectiveTo}: ${_monthLabel(_leaveEffectiveTo!)}',
                  ),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('hrLeavePolicyClearEndDate'),
                  onPressed: state.policySaving || _leaveEffectiveTo == null
                      ? null
                      : () => setState(() => _leaveEffectiveTo = null),
                  icon: const AppIcon(AppIcons.cancelCircle, size: 17),
                  label: Text(S.hrPolicyClearEndDate),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 620;
                final width = wide
                    ? (constraints.maxWidth - AppSpacing.sm) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: width,
                      child: TextField(
                        key: const ValueKey('hrLeaveAnnualEntitlement'),
                        controller: _leaveAnnual,
                        enabled: !state.policySaving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: HrLeavePolicyStrings.annualEntitlement,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: TextField(
                        key: const ValueKey('hrLeaveCarryoverCap'),
                        controller: _leaveCarryover,
                        enabled: !state.policySaving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: HrLeavePolicyStrings.carryoverCap,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: DropdownButtonFormField<String>(
                        key: const ValueKey('hrLeaveAccrualMethod'),
                        initialValue: _leaveAccrualMethod,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: HrLeavePolicyStrings.accrualMethod,
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'annual_upfront',
                            child: Text(HrLeavePolicyStrings.annualUpfront),
                          ),
                          DropdownMenuItem(
                            value: 'service_day_prorated',
                            child: Text(
                              HrLeavePolicyStrings.serviceDayProrated,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'manual',
                            child: Text(HrLeavePolicyStrings.manual),
                          ),
                        ],
                        onChanged: state.policySaving
                            ? null
                            : (value) =>
                                  setState(() => _leaveAccrualMethod = value),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: DropdownButtonFormField<String>(
                        key: const ValueKey('hrLeaveDayCountBasis'),
                        initialValue: _leaveDayCountBasis,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: HrLeavePolicyStrings.dayCountBasis,
                          border: const OutlineInputBorder(),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'calendar_days',
                            child: Text(HrLeavePolicyStrings.calendarDays),
                          ),
                          DropdownMenuItem(
                            value: 'published_workdays',
                            child: Text(HrLeavePolicyStrings.publishedWorkdays),
                          ),
                        ],
                        onChanged: state.policySaving
                            ? null
                            : (value) =>
                                  setState(() => _leaveDayCountBasis = value),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const ValueKey('hrLeavePolicySource'),
              controller: _leaveSource,
              enabled: !state.policySaving,
              maxLength: 500,
              decoration: InputDecoration(
                labelText: HrLeavePolicyStrings.sourceReference,
                helperText: HrLeavePolicyStrings.sourceHelp,
                helperStyle: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColor.greyColor),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _leaveNote,
              enabled: !state.policySaving,
              maxLength: 1000,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: HrLeavePolicyStrings.note,
                border: const OutlineInputBorder(),
              ),
            ),
            if (state.leavePolicyError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              AdminInlineError(message: state.leavePolicyError!),
            ],
            if (state.leaveAccrualResult case final result?)
              if (result['leave_type_id']?.toString() == selectedId)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    HrLeavePolicyStrings.accrualResult(
                      int.tryParse(result['applied_count']?.toString() ?? '') ??
                          0,
                      int.tryParse(
                            result['skipped_existing_balance_count']
                                    ?.toString() ??
                                '',
                          ) ??
                          0,
                    ),
                  ),
                ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                key: const ValueKey('hrLeavePolicySaveDraft'),
                onPressed: state.policySaving
                    ? null
                    : () => _saveLeavePolicyDraft(selectedId),
                icon: state.policySaving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const AppIcon(AppIcons.note01, size: 17),
                label: Text(HrLeavePolicyStrings.saveDraft),
              ),
            ),
            const Divider(height: AppSpacing.xxl),
            _section(HrLeavePolicyStrings.history),
            if (state.leavePolicies.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text(HrLeavePolicyStrings.historyEmpty),
              )
            else
              ...state.leavePolicies.map((policy) {
                final canApprove =
                    policy.status == 'draft' &&
                    policy.preparedBy != state.leavePolicyRequestedBy &&
                    state.leavePolicyRequestedBy != null;
                final coversCurrentYear =
                    !policy.effectiveFrom.isAfter(yearStart) &&
                    (policy.effectiveTo == null ||
                        !policy.effectiveTo!.isBefore(yearEnd));
                return Card(
                  key: ValueKey('hrLeavePolicy-${policy.id}'),
                  margin: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            Text(
                              '${_typeNameForPolicy(policy)} · ${S.hrPolicyVersion} ${policy.version}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Chip(
                              label: Text(
                                policy.status == 'approved'
                                    ? HrLeavePolicyStrings.approved
                                    : HrLeavePolicyStrings.draft,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${HrLeavePolicyStrings.effectiveFrom}: ${_monthLabel(policy.effectiveFrom)} · ${HrLeavePolicyStrings.effectiveTo}: ${policy.effectiveTo == null ? HrLeavePolicyStrings.noEndDate : _monthLabel(policy.effectiveTo!)}',
                        ),
                        Text(
                          '${HrLeavePolicyStrings.annualEntitlement}: ${policy.annualEntitlementDays} · ${HrLeavePolicyStrings.carryoverCap}: ${policy.carryoverCapDays}',
                        ),
                        Text(
                          '${HrLeavePolicyStrings.accrualMethod}: ${_leaveAccrualLabel(policy.accrualMethod)} · '
                          '${HrLeavePolicyStrings.dayCountBasis}: ${_leaveBasisLabel(policy.dayCountBasis)}',
                        ),
                        Text(
                          '${HrLeavePolicyStrings.sourceReference}: ${policy.sourceReference}',
                        ),
                        Text(
                          '${HrLeavePolicyStrings.preparedBy}: ${policy.preparedByName ?? policy.preparedBy ?? S.auditUnknownActor}',
                        ),
                        if (policy.approvedBy != null)
                          Text(
                            '${HrLeavePolicyStrings.approvedBy}: ${policy.approvedByName ?? policy.approvedBy}',
                          ),
                        if (policy.status == 'draft' && !canApprove)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: Text(
                              HrLeavePolicyStrings.makerCannotApprove,
                            ),
                          ),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            if (canApprove)
                              OutlinedButton.icon(
                                key: ValueKey(
                                  'approveLeavePolicy-${policy.id}',
                                ),
                                onPressed: state.policySaving
                                    ? null
                                    : () => _approveLeavePolicy(policy),
                                icon: const AppIcon(
                                  AppIcons.checkmarkCircle01,
                                  size: 17,
                                ),
                                label: Text(HrLeavePolicyStrings.approve),
                              ),
                            if (policy.status == 'approved' &&
                                coversCurrentYear &&
                                policy.accrualMethod != 'manual' &&
                                policy.leaveTypeId == selectedId &&
                                types.any(
                                  (type) =>
                                      type['id']?.toString() == selectedId &&
                                      type['tracks_balance'] == true,
                                ))
                              OutlinedButton.icon(
                                key: ValueKey('applyLeavePolicy-${policy.id}'),
                                onPressed: state.policySaving
                                    ? null
                                    : () => _applyLeaveAccrual(policy),
                                icon: const AppIcon(
                                  AppIcons.checkmarkCircle01,
                                  size: 17,
                                ),
                                label: Text(
                                  '${HrLeavePolicyStrings.applyCurrentYear} ($currentYear)',
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Widget _settlementPolicyPanel(HrSettingsState state) => AdminDirectoryPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(HrSettlementPolicyStrings.title),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(HrSettlementPolicyStrings.help),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('hrSettlementPolicyEffectiveFrom'),
              onPressed: state.policySaving ? null : _chooseSettlementStart,
              icon: const AppIcon(AppIcons.calendar03, size: 17),
              label: Text(
                '${S.hrPolicyEffectiveFrom}: ${_monthLabel(_settlementEffectiveFrom)}',
              ),
            ),
            OutlinedButton.icon(
              key: const ValueKey('hrSettlementPolicyEffectiveTo'),
              onPressed: state.policySaving ? null : _chooseSettlementEnd,
              icon: const AppIcon(AppIcons.calendar03, size: 17),
              label: Text(
                _settlementEffectiveTo == null
                    ? S.hrPolicyNoEndDate
                    : '${S.hrPolicyEffectiveTo}: ${_monthLabel(_settlementEffectiveTo!)}',
              ),
            ),
            OutlinedButton.icon(
              key: const ValueKey('hrSettlementPolicyClearEndDate'),
              onPressed: state.policySaving || _settlementEffectiveTo == null
                  ? null
                  : () => setState(() => _settlementEffectiveTo = null),
              icon: const AppIcon(AppIcons.cancelCircle, size: 17),
              label: Text(S.hrPolicyClearEndDate),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hrSettlementPolicyCurrency'),
          controller: _settlementCurrency,
          enabled: !state.policySaving,
          maxLength: 3,
          textCapitalization: TextCapitalization.characters,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: HrSettlementPolicyStrings.currency,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hrSettlementPolicyRule'),
          controller: _settlementRule,
          enabled: !state.policySaving,
          minLines: 2,
          maxLines: 5,
          maxLength: 4000,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: HrSettlementPolicyStrings.rule,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hrSettlementPolicySource'),
          controller: _settlementSource,
          enabled: !state.policySaving,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: HrSettlementPolicyStrings.source,
            border: const OutlineInputBorder(),
          ),
        ),
        if (state.settlementPolicyError != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AdminInlineError(message: state.settlementPolicyError!),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            key: const ValueKey('hrSettlementPolicySaveDraft'),
            onPressed:
                state.policySaving ||
                    _settlementCurrency.text.trim().length != 3 ||
                    _settlementRule.text.trim().isEmpty ||
                    _settlementSource.text.trim().isEmpty
                ? null
                : _saveSettlementPolicyDraft,
            icon: state.policySaving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(AppIcons.note01, size: 17),
            label: Text(HrSettlementPolicyStrings.saveDraft),
          ),
        ),
        const Divider(height: AppSpacing.xxl),
        _section(S.hrPolicyHistory),
        if (state.settlementPolicies.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              state.settlementPolicyError == null
                  ? HrSettlementPolicyStrings.noVersions
                  : S.hrPolicyHistoryUnavailable,
            ),
          )
        else
          ...state.settlementPolicies.map(
            (policy) => _settlementPolicyRow(policy, state),
          ),
      ],
    ),
  );

  Widget _settlementPolicyRow(
    HrSettlementPolicyVersion policy,
    HrSettingsState state,
  ) {
    final canApprove =
        policy.status == 'draft' &&
        policy.preparedBy != state.settlementPolicyRequestedBy &&
        state.settlementPolicyRequestedBy != null;
    return Card(
      key: ValueKey('hrSettlementPolicy-${policy.id}'),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text('${S.hrPolicyVersion} ${policy.version}'),
                Chip(
                  label: Text(
                    policy.status == 'approved'
                        ? HrSettlementPolicyStrings.approved
                        : HrSettlementPolicyStrings.draft,
                  ),
                ),
                Text(policy.currencyCode),
              ],
            ),
            Text(
              '${S.hrPolicyEffectiveFrom}: ${_monthLabel(policy.effectiveFrom)} · '
              '${S.hrPolicyEffectiveTo}: ${policy.effectiveTo == null ? S.hrPolicyNoEndDate : _monthLabel(policy.effectiveTo!)}',
            ),
            Text(
              '${HrSettlementPolicyStrings.rule}: ${policy.ruleDescription}',
            ),
            Text(
              '${HrSettlementPolicyStrings.source}: ${policy.sourceReference}',
            ),
            Text(
              '${S.hrPolicyPreparedBy}: ${policy.preparedByName ?? policy.preparedBy ?? S.auditUnknownActor}',
            ),
            if (policy.approvedBy != null)
              Text(
                '${S.hrPolicyApprovedBy}: ${policy.approvedByName ?? policy.approvedBy}',
              ),
            if (canApprove)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: ValueKey('approveSettlementPolicy-${policy.id}'),
                  onPressed: state.policySaving
                      ? null
                      : () => _approveSettlementPolicy(policy),
                  icon: const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                  label: Text(HrSettlementPolicyStrings.approve),
                ),
              )
            else if (policy.status == 'draft')
              Text(HrSettlementPolicyStrings.makerCannotApprove),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseSettlementStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _settlementEffectiveFrom,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _settlementEffectiveFrom = picked;
        if (_settlementEffectiveTo != null &&
            _settlementEffectiveTo!.isBefore(picked)) {
          _settlementEffectiveTo = null;
        }
      });
    }
  }

  Future<void> _chooseSettlementEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _settlementEffectiveTo ?? _settlementEffectiveFrom,
      firstDate: _settlementEffectiveFrom,
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _settlementEffectiveTo = picked);
    }
  }

  Future<void> _saveSettlementPolicyDraft() async {
    final saved = await _cubit.saveSettlementPolicyDraft(
      effectiveFrom: _settlementEffectiveFrom,
      effectiveTo: _settlementEffectiveTo,
      currencyCode: _settlementCurrency.text.trim().toUpperCase(),
      ruleDescription: _settlementRule.text,
      sourceReference: _settlementSource.text,
    );
    if (saved && mounted) {
      _settlementCurrency.clear();
      _settlementRule.clear();
      _settlementSource.clear();
      setState(() {});
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(HrSettlementPolicyStrings.draftSaved)),
      );
    }
  }

  Future<void> _approveSettlementPolicy(
    HrSettlementPolicyVersion policy,
  ) async {
    await _cubit.approveSettlementPolicy(policy.id);
  }

  String _leaveTypeName(Map<String, dynamic> type) =>
      AppLocale.instance.isArabic
      ? '${type['name_ar'] ?? type['code'] ?? ''}'
      : '${type['name_en'] ?? type['code'] ?? ''}';

  String _typeNameForPolicy(HrLeavePolicyVersion policy) =>
      AppLocale.instance.isArabic
      ? policy.leaveTypeNameAr
      : policy.leaveTypeNameEn;

  String _leaveAccrualLabel(String method) => switch (method) {
    'annual_upfront' => HrLeavePolicyStrings.annualUpfront,
    'service_day_prorated' => HrLeavePolicyStrings.serviceDayProrated,
    'manual' => HrLeavePolicyStrings.manual,
    _ => method,
  };

  String _leaveBasisLabel(String basis) => switch (basis) {
    'calendar_days' => HrLeavePolicyStrings.calendarDays,
    'published_workdays' => HrLeavePolicyStrings.publishedWorkdays,
    _ => basis,
  };

  Future<void> _chooseLeaveStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _leaveEffectiveFrom,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _leaveEffectiveFrom = picked;
        if (_leaveEffectiveTo != null &&
            _leaveEffectiveTo!.isBefore(_leaveEffectiveFrom)) {
          _leaveEffectiveTo = null;
        }
      });
    }
  }

  Future<void> _chooseLeaveEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _leaveEffectiveTo ?? _leaveEffectiveFrom,
      firstDate: _leaveEffectiveFrom,
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) setState(() => _leaveEffectiveTo = picked);
  }

  Future<void> _saveLeavePolicyDraft(String? leaveTypeId) async {
    final annual = double.tryParse(_leaveAnnual.text.trim());
    final carryover = double.tryParse(_leaveCarryover.text.trim());
    if (leaveTypeId == null ||
        annual == null ||
        carryover == null ||
        _leaveAccrualMethod == null ||
        _leaveDayCountBasis == null ||
        _leaveSource.text.trim().isEmpty) {
      return;
    }
    final saved = await _cubit.saveLeavePolicyDraft(
      leaveTypeId: leaveTypeId,
      effectiveFrom: _leaveEffectiveFrom,
      effectiveTo: _leaveEffectiveTo,
      annualEntitlementDays: annual,
      accrualMethod: _leaveAccrualMethod!,
      carryoverCapDays: carryover,
      dayCountBasis: _leaveDayCountBasis!,
      sourceReference: _leaveSource.text,
      note: _leaveNote.text,
    );
    if (saved && mounted) {
      _leaveSource.clear();
      _leaveNote.clear();
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(HrLeavePolicyStrings.policyDraftSaved)),
      );
    }
  }

  Future<void> _approveLeavePolicy(HrLeavePolicyVersion policy) async {
    await _cubit.approveLeavePolicy(policy.id);
  }

  Future<void> _applyLeaveAccrual(HrLeavePolicyVersion policy) async {
    final year = DateTime.now().year;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(HrLeavePolicyStrings.applyCurrentYear),
        content: Text(HrLeavePolicyStrings.applyHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(S.cancel),
          ),
          FilledButton(
            key: const ValueKey('confirmLeaveAccrual'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(HrLeavePolicyStrings.applyCurrentYear),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _cubit.applyLeaveAccrual(leaveTypeId: policy.leaveTypeId, year: year);
  }

  Future<void> _chooseProrationStart() async {
    final now = DateTime.now();
    final firstMonth = DateTime(now.year, now.month + 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _prorationStart.isBefore(firstMonth)
          ? firstMonth
          : _prorationStart,
      firstDate: firstMonth,
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _prorationStart = DateTime(picked.year, picked.month);
        if (_prorationEnd != null && !_prorationEnd!.isAfter(_prorationStart)) {
          _prorationEnd = null;
        }
      });
    }
  }

  Future<void> _chooseProrationEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _prorationEnd ?? _prorationStart,
      firstDate: _prorationStart,
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() {
        _prorationEnd = DateTime(picked.year, picked.month + 1, 0);
      });
    }
  }

  Future<void> _saveProrationDraft() async {
    if (_prorationSource.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrPolicySourceRequired)));
      return;
    }
    final saved = await _cubit.saveProrationDraft(
      effectiveFrom: _prorationStart,
      effectiveTo: _prorationEnd,
      method: _prorationMethod,
      sourceReference: _prorationSource.text,
      note: _prorationNote.text,
    );
    if (saved && mounted) {
      _prorationSource.clear();
      _prorationNote.clear();
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrPolicyDraftSaved)));
    }
  }

  Future<void> _approveProrationPolicy(HrPayrollProrationPolicy policy) async {
    final approved = await _cubit.approveProrationPolicy(policy.id);
    if (approved && mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrPolicyApproved)));
    }
  }

  String _monthLabel(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}';

  String _policyMethodLabel(String method) => switch (method) {
    'calendar_days' => S.hrProrationCalendarDays,
    'fixed_30' => S.hrProrationFixed30,
    _ => method,
  };

  String _policyStatusLabel(String status) => switch (status) {
    'draft' => S.hrPolicyDraft,
    'approved' => S.hrPolicyApprovedStatus,
    _ => status,
  };

  void _setMasked(TextEditingController controller, Object? value) {
    controller.text = value == null ? '' : value.toString();
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool integer = false,
    bool decimal = false,
    double? max,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: TextFormField(
      controller: controller,
      enabled: !_cubit.state.saving,
      keyboardType: integer || decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        helperText: decimal && controller.text.isEmpty
            ? S.hrHiddenPolicyKeep
            : null,
        helperStyle: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColor.greyColor),
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return S.requiredField;
        if (text.isEmpty) return null;
        final number = double.tryParse(text);
        if ((integer && int.tryParse(text) == null) ||
            (decimal && (number == null || number < 0 || number > max!))) {
          return S.hrAmountInvalid;
        }
        if (integer && (int.parse(text) < 0 || int.parse(text) > max!)) {
          return S.hrAmountInvalid;
        }
        return null;
      },
    ),
  );

  Future<void> _save() async {
    if (!widget.canManage) return;
    if (!_formKey.currentState!.validate()) return;
    final grace = int.tryParse(_grace.text.trim());
    if (grace == null) return;
    final cap = _nullableNumber(_cap.text);
    if (_cashierDeductions && (cap ?? 0) <= 0) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrAmountInvalid)));
      return;
    }
    final saved = await _cubit.save(
      timeZone: _timeZone.text,
      graceMinutes: grace,
      lateRate: _nullableNumber(_late.text),
      earlyRate: _nullableNumber(_early.text),
      absenceRate: _nullableNumber(_absence.text),
      cashierDeductions: _cashierDeductions,
      deductionCap: cap,
      unpaidLeaveRate: _nullableNumber(_unpaid.text),
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.hrSettingsSaved)));
    }
  }

  double? _nullableNumber(String text) =>
      text.trim().isEmpty ? null : double.tryParse(text.trim());
}
