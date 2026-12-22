import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_change.dart';
import 'package:admin_app/features/hr/employment_history/hr_employment_history_repository.dart';
import 'package:admin_app/features/hr/employment_history/supabase_hr_employment_history_repository.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

class HrEmploymentHistoryPanel extends StatefulWidget {
  const HrEmploymentHistoryPanel({
    super.key,
    required this.staffId,
    this.repository,
  });

  final String staffId;
  final HrEmploymentHistoryRepository? repository;

  @override
  State<HrEmploymentHistoryPanel> createState() =>
      _HrEmploymentHistoryPanelState();
}

class _HrEmploymentHistoryPanelState extends State<HrEmploymentHistoryPanel> {
  late HrEmploymentHistoryRepository _repository;
  late Future<List<HrEmploymentChange>> _history;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SupabaseHrEmploymentHistoryRepository();
    _history = _repository.load(widget.staffId);
  }

  void _retry() {
    final next = _repository.load(widget.staffId);
    setState(() {
      _history = next;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<HrEmploymentChange>>(
    future: _history,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: AppSpacing.md),
              Text(HrEmployeeStrings.historyLoading),
            ],
          ),
        );
      }
      if (snapshot.hasError) {
        return AdminFailureView(
          message: HrEmployeeStrings.historyLoadFailed,
          onRetry: _retry,
        );
      }
      final rows = snapshot.data ?? const <HrEmploymentChange>[];
      if (rows.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Text(
              HrEmployeeStrings.historyEmpty,
              textAlign: TextAlign.center,
            ),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) => _changeCard(rows[index]),
      );
    },
  );
}

Widget _changeCard(HrEmploymentChange change) {
  final before = change.beforeValues;
  final fields = <(String, String)>[];
  for (final key in const <String>[
    'employee_number',
    'department',
    'job_title',
    'employment_type',
    'employment_status',
    'hired_on',
    'terminated_on',
  ]) {
    final next = change.afterValues[key];
    final previous = before?[key];
    if (before == null || previous?.toString() != next?.toString()) {
      fields.add((
        HrEmployeeStrings.historyFieldLabel(key),
        _changeValue(previous, next),
      ));
    }
  }

  return Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                HrEmployeeStrings.historyChange,
                style: const TextStyle(
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
              _EffectiveDateBadge(date: _date(change.effectiveOn)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final field in fields)
            _HistoryField(label: field.$1, value: field.$2),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                '${HrEmployeeStrings.historyChangedBy}: ${change.actorName.isEmpty ? HrEmployeeStrings.noValue : change.actorName}',
              ),
              Text(
                '${HrEmployeeStrings.historyRecorded}: ${_dateTime(change.recordedAt)}',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _HistoryField extends StatelessWidget {
  const _HistoryField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 170,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColor.adminDate,
              fontSize: AppFontSizes.size10_5,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: AppFontSizes.size10_5),
          ),
        ),
      ],
    ),
  );
}

class _EffectiveDateBadge extends StatelessWidget {
  const _EffectiveDateBadge({required this.date});

  final String date;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColor.adminAccent.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Text(
        '${HrEmployeeStrings.historyEffectiveOn}: $date',
        style: const TextStyle(color: AppColor.adminAccent),
      ),
    ),
  );
}

String _changeValue(Object? before, Object? after) {
  final oldValue = _display(before);
  final newValue = _display(after);
  if (before == null && after == null) return HrEmployeeStrings.noValue;
  if (before == null) return newValue;
  if (after == null) return '$oldValue → ${HrEmployeeStrings.noValue}';
  return '$oldValue → $newValue';
}

String _display(Object? value) {
  if (value == null || value.toString().trim().isEmpty) {
    return HrEmployeeStrings.noValue;
  }
  final raw = '$value';
  if (raw == 'full_time') return HrEmployeeStrings.fullTime;
  if (raw == 'part_time') return HrEmployeeStrings.partTime;
  if (raw == 'contract') return HrEmployeeStrings.contract;
  if (raw == 'active') return HrEmployeeStrings.active;
  if (raw == 'probation') return HrEmployeeStrings.probation;
  if (raw == 'on_leave') return HrEmployeeStrings.onLeave;
  if (raw == 'terminated') return HrEmployeeStrings.terminated;
  return raw;
}

String _date(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _dateTime(DateTime value) =>
    '${_date(value)} ${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
