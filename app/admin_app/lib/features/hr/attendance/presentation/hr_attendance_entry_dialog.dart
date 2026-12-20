import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/locale/app_locale.dart';
import '../../../../core/locale/app_strings.dart';
import '../../../../core/theme/app_color.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/utils/localized_digits.dart';
import '../../../../shared/widgets/admin_dialog_chrome.dart';
import '../../../../shared/widgets/app_icon.dart';

typedef HrAttendanceEntrySubmit = Future<bool> Function({
  required String staffId,
  required String branchId,
  required DateTime date,
  required String clockIn,
  String? clockOut,
  required String reason,
});

class HrAttendanceEntryDialog extends StatefulWidget {
  const HrAttendanceEntryDialog({
    super.key,
    required this.employees,
    required this.onSubmit,
  });

  final List<Map<String, dynamic>> employees;
  final HrAttendanceEntrySubmit onSubmit;

  @override
  State<HrAttendanceEntryDialog> createState() =>
      _HrAttendanceEntryDialogState();
}

class _HrAttendanceEntryDialogState extends State<HrAttendanceEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  late DateTime _date;
  String? _staffId;
  String? _branchId;
  TimeOfDay? _clockIn;
  TimeOfDay? _clockOut;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrAttendanceEntryTitle),
    content: adminDialogFormContent(
      width: (MediaQuery.sizeOf(context).width - AppSpacing.xxxl * 2)
          .clamp(0.0, 520.0)
          .toDouble(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .68,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  S.hrAttendanceEntryHelp,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColor.adminMuted, height: 1.5),
                ),
                const SizedBox(height: AppSpacing.md),
                _employeeField(),
                const SizedBox(height: AppSpacing.md),
                _branchField(),
                const SizedBox(height: AppSpacing.md),
                Text(
                  S.hrAttendanceEntryTime,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _dateButton(),
                    _timeButton(
                      label: S.hrClockIn,
                      value: _clockIn,
                      onPressed: () => _pickTime(isClockIn: true),
                    ),
                    _timeButton(
                      label: S.hrClockOut,
                      value: _clockOut,
                      onPressed: () => _pickTime(isClockIn: false),
                      optional: true,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.hrAttendanceEntryOvernightHint,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColor.adminMuted),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _reason,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: S.hrCorrectionReason,
                    hintText: S.hrAttendanceEntryReasonHint,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) => value?.trim().isEmpty == true
                      ? S.hrAttendanceEntryReasonRequired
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
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton.icon(
        onPressed: _saving ? null : _submit,
        icon: _saving
            ? const SizedBox(
                width: AppSizes.px16,
                height: AppSizes.px16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColor.whiteColor,
                ),
              )
            : const AppIcon(AppIcons.calendarAdd01, size: AppSizes.px16),
        label: Text(
          _saving ? S.hrAttendanceEntrySubmitting : S.hrAttendanceEntrySubmit,
        ),
      ),
    ],
  );

  Widget _employeeField() => DropdownButtonFormField<String>(
    initialValue: _staffId,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: S.hrEmployeeName,
      border: const OutlineInputBorder(),
    ),
    items: [
      for (final employee in widget.employees)
        DropdownMenuItem(
          value: employee['staff_id']?.toString(),
          child: Text(
            _employeeLabel(employee),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: _saving
        ? null
        : (value) {
            final employee = _employee(value);
            final branches = _branches(employee);
            setState(() {
              _staffId = value;
              _branchId = branches.isEmpty
                  ? null
                  : branches.first['id']?.toString();
            });
          },
    validator: (value) => value == null ? S.hrEmployeeRequired : null,
  );

  Widget _branchField() {
    final branches = _branches(_employee(_staffId));
    return DropdownButtonFormField<String>(
      initialValue: branches.any((row) => row['id']?.toString() == _branchId)
          ? _branchId
          : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: S.hrBranch,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final branch in branches)
          DropdownMenuItem(
            value: branch['id']?.toString(),
            child: Text(
              _branchName(branch),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _saving ? null : (value) => setState(() => _branchId = value),
      validator: (value) =>
          value == null ? S.hrAttendanceEntryBranchRequired : null,
    );
  }

  Widget _dateButton() => OutlinedButton.icon(
    onPressed: _saving ? null : _pickDate,
    icon: const AppIcon(AppIcons.calendar01, size: AppSizes.px16),
    label: Text(_dateLabel(_date)),
  );

  Widget _timeButton({
    required String label,
    required TimeOfDay? value,
    required VoidCallback onPressed,
    bool optional = false,
  }) => OutlinedButton.icon(
    onPressed: _saving ? null : onPressed,
    icon: const AppIcon(AppIcons.clock01, size: AppSizes.px16),
    label: Text(
      value == null
          ? optional
                ? '$label · ${S.hrAttendanceEntryOptional}'
                : '$label · ${S.hrAttendanceEntryChooseTime}'
          : '$label · ${value.format(context)}',
    ),
  );

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDate: _date.isAfter(today) ? today : _date,
      helpText: S.hrAttendanceDate,
    );
    if (picked == null || !mounted) return;
    setState(() => _date = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _pickTime({required bool isClockIn}) async {
    final current = isClockIn ? _clockIn : _clockOut;
    final picked = await showTimePicker(
      context: context,
      initialTime: current ?? TimeOfDay.now(),
      helpText: isClockIn ? S.hrClockIn : S.hrClockOut,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isClockIn) {
        _clockIn = picked;
      } else {
        _clockOut = picked;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_clockIn == null) {
      setState(() => _error = S.hrAttendanceEntryClockInRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final created = await widget.onSubmit(
      staffId: _staffId!,
      branchId: _branchId!,
      date: _date,
      clockIn: _timeValue(_clockIn!),
      clockOut: _clockOut == null ? null : _timeValue(_clockOut!),
      reason: _reason.text.trim(),
    );
    if (!mounted) return;
    if (created) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = S.hrAttendanceEntryFailed;
      });
    }
  }

  Map<String, dynamic>? _employee(String? id) {
    for (final employee in widget.employees) {
      if (employee['staff_id']?.toString() == id) return employee;
    }
    return null;
  }

  List<Map<String, dynamic>> _branches(Map<String, dynamic>? employee) {
    final raw = employee?['branches'];
    return raw is List
        ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : const [];
  }

  String _employeeLabel(Map<String, dynamic> employee) {
    final name = employee['full_name']?.toString() ?? '';
    final number = employee['employee_number']?.toString().trim();
    return number == null || number.isEmpty ? name : '$name · $number';
  }

  String _branchName(Map<String, dynamic> branch) {
    final arabic = AppLocale.instance.isArabic;
    final primary = branch[arabic ? 'name_ar' : 'name_en']?.toString();
    final fallback = branch[arabic ? 'name_en' : 'name_ar']?.toString();
    return primary?.isNotEmpty == true ? primary! : fallback ?? '';
  }

  String _dateLabel(DateTime value) => localizeDigits(
    '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}',
  );

  String _timeValue(TimeOfDay value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:00';
}
