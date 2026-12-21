import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/locale/app_strings.dart';
import '../../../core/theme/app_icons.dart';
import '../../../shared/widgets/admin_directory_panel.dart';
import '../../../shared/widgets/admin_inline_error.dart';
import '../../../shared/widgets/admin_page_frame.dart';
import '../../../shared/widgets/admin_page_header.dart';
import '../../../shared/widgets/admin_state_view.dart';
import '../../../shared/widgets/app_icon.dart';
import 'hr_settings_cubit.dart';
import 'hr_settings_repository.dart';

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
  bool _cashierDeductions = false;
  bool _seeded = false;
  DateTime _prorationStart = _nextMonth();
  DateTime? _prorationEnd;
  String _prorationMethod = 'calendar_days';

  static DateTime _nextMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1);
  }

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
          decoration: InputDecoration(
            labelText: S.hrProrationMethod,
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(
              value: 'calendar_days',
              child: Text(S.hrProrationCalendarDays),
            ),
            DropdownMenuItem(
              value: 'fixed_30',
              child: Text(S.hrProrationFixed30),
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
          .showSnackBar(SnackBar(content: Text(S.hrPolicySourceRequired)));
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
          .showSnackBar(SnackBar(content: Text(S.hrPolicyDraftSaved)));
    }
  }

  Future<void> _approveProrationPolicy(HrPayrollProrationPolicy policy) async {
    final approved = await _cubit.approveProrationPolicy(policy.id);
    if (approved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.hrPolicyApproved)));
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
          .showSnackBar(SnackBar(content: Text(S.hrAmountInvalid)));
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
          .showSnackBar(SnackBar(content: Text(S.hrSettingsSaved)));
    }
  }

  double? _nullableNumber(String text) =>
      text.trim().isEmpty ? null : double.tryParse(text.trim());
}
