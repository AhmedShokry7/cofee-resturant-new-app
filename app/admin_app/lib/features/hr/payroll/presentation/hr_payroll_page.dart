import 'dart:convert';
import 'dart:typed_data';

import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:file_picker/file_picker.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/hr/payroll/domain/hr_payroll_models.dart';
import 'package:admin_app/features/hr/payroll/data/hr_payroll_csv.dart';
import 'package:admin_app/features/hr/payroll/presentation/hr_wps_profile_dialogs.dart';
import 'package:admin_app/features/hr/payroll/manager/hr_payroll_cubit.dart';
import 'package:admin_app/features/hr/payroll/manager/hr_payroll_state.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_metric_grid.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

class HrPayrollPage extends StatefulWidget {
  const HrPayrollPage({
    super.key,
    required this.canRead,
    required this.canPrepare,
    required this.canApprove,
    required this.canPay,
    this.canExport = false,
    this.canManageWps = false,
    this.canExportWps = false,
    this.cubit,
  });

  final bool canRead;
  final bool canPrepare;
  final bool canApprove;
  final bool canPay;
  final bool canExport;
  final bool canManageWps;
  final bool canExportWps;
  final HrPayrollCubit? cubit;

  @override
  State<HrPayrollPage> createState() => _HrPayrollPageState();
}

class _HrPayrollPageState extends State<HrPayrollPage> {
  late final HrPayrollCubit _cubit;
  late final bool _ownsCubit;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrPayrollCubit();
    if (widget.canRead) _cubit.load();
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrPayrollCubit, HrPayrollState>(
      builder: (context, state) {
        if (!widget.canRead) {
          return AdminFailureView(
            message: _txt(
              'لا تملك صلاحية عرض الرواتب',
              'You cannot view payroll',
            ),
          );
        }
        if (state.status == HrPayrollStatus.loading && state.runs.isEmpty) {
          return const AdminLoadingView();
        }
        if (state.status == HrPayrollStatus.failure && state.runs.isEmpty) {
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
                title: _txt('الرواتب', 'Payroll'),
                subtitle: _txt(
                  'مسير شهري موحّد على مستوى الشركة؛ الصرف يُسجّل بعد الدفع الفعلي خارج النظام.',
                  'One consolidated company-wide monthly run. Recording payment follows an external transfer.',
                ),
                subtitleColor: Theme.of(context).brightness == Brightness.dark
                    ? AppColor.darkTextSecondary
                    : AppColor.greyColor,
                actions: [
                  if (widget.canPrepare) ...[
                    AdminFilterButton<int>(
                      filter: state.selectedMonth,
                      options: [
                        for (var month = 1; month <= 12; month++) month,
                      ],
                      optionLabel: _month,
                      onFilterChanged: (value) {
                        if (!state.actionBusy) _cubit.selectMonth(value);
                      },
                      buttonLabel:
                          '${_txt('الشهر', 'Month')}: ${_month(state.selectedMonth)}',
                      buttonIcon: AppIcons.calendar01,
                    ),
                    AdminFilterButton<int>(
                      filter: state.selectedYear,
                      options: [
                        for (
                          var year = DateTime.now().year;
                          year >= DateTime.now().year - 7;
                          year--
                        )
                          year,
                      ],
                      optionLabel: (year) => localizeDigits('$year'),
                      onFilterChanged: (value) {
                        if (!state.actionBusy) _cubit.selectYear(value);
                      },
                      buttonLabel:
                          '${_txt('السنة', 'Year')}: ${localizeDigits('${state.selectedYear}')}',
                      buttonIcon: AppIcons.calendar01,
                    ),
                    FilledButton.icon(
                      onPressed: state.actionBusy
                          ? null
                          : () => _cubit.loadPreview(
                              includeAttendanceData: widget.canPrepare,
                              includeAttendanceReview:
                                  widget.canPrepare || widget.canApprove,
                            ),
                      icon: AppIcon(AppIcons.search01, size: 18),
                      label: Text(_txt('معاينة المسير', 'Preview run')),
                    ),
                  ],
                  if (widget.canManageWps)
                    OutlinedButton.icon(
                      onPressed: state.actionBusy
                          ? null
                          : _manageWpsEstablishment,
                      icon: const Icon(
                        Icons.account_balance_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _txt(
                          'بيانات المنشأة البنكية',
                          'Establishment bank profile',
                        ),
                      ),
                    ),
                  if (state.preview == null)
                    AdminRefreshAction(
                      busy:
                          state.status == HrPayrollStatus.loading ||
                          state.actionBusy,
                      onRefresh: _cubit.load,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.error != null) AdminInlineError(message: state.error!),
              if (state.preview != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Expanded(child: _preview(state.preview!, state.actionBusy)),
              ] else ...[
                const SizedBox(height: AppSpacing.sm),
                Expanded(child: _runList(state)),
              ],
            ],
          ),
        );
      },
    ),
  );

  Widget _runList(HrPayrollState state) {
    if (state.runs.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.money01,
        message: _txt('لا توجد مسيرات رواتب بعد', 'No payroll runs yet'),
      );
    }
    return ListView.separated(
      itemCount: state.runs.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final run = state.runs[index];
        return AdminDirectoryPanel(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const AppIcon(AppIcons.calendar01),
              title: Text('${_month(run.month)} ${run.year}'),
              subtitle: Text(
                '${run.count} ${_txt('موظف', 'employees')} · ${_money(run.net)} · ${run.scope == 'brand' ? _txt('النطاق الكامل', 'Full company scope') : _txt('النطاق المسموح', 'Your permitted branch scope')}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdminStatusBadge(
                    label: _status(run.status),
                    color: _runStatusColor(run.status),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const AppIcon(AppIcons.arrowRight01),
                ],
              ),
              onTap: state.actionBusy ? null : () => _openRun(run),
            ),
          ),
        );
      },
    );
  }

  Widget _preview(HrPayrollPreview preview, bool busy) {
    final existing = preview.run;
    final runStatus = '${existing?['status'] ?? ''}';
    final openSessions = preview.attendanceHours.fold<int>(
      0,
      (sum, row) => sum + ((row['open_sessions'] as num?)?.toInt() ?? 0),
    );
    final canGenerate =
        widget.canPrepare && runStatus != 'approved' && runStatus != 'paid';
    final leading = <Widget>[
      Row(
        children: [
          IconButton(
            tooltip: _txt('العودة للمسيرات', 'Back to runs'),
            onPressed: busy ? null : () => _cubit.clearPreview(),
            icon: const AppIcon(AppIcons.arrowLeft01),
          ),
          Expanded(
            child: Text(
              '${_txt('معاينة مسير', 'Payroll preview')} · ${_month(preview.month)} ${preview.year}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (canGenerate)
            FilledButton.icon(
              onPressed: busy ? null : () => _generate(preview),
              icon: AppIcon(AppIcons.money01, size: 18),
              label: Text(
                _txt('إنشاء / إعادة احتساب', 'Generate / recalculate'),
              ),
            ),
        ],
      ),
      if (existing != null)
        Text(
          _txt('حالة المسير الحالي: ', 'Existing run: ') + _status(runStatus),
        ),
      if (preview.missing.isNotEmpty)
        AdminInlineError(message: _missingDataSummary(preview.missing)),
      if (preview.attendanceHours.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            _txt(
              'ساعات الحضور الفعلية المغلقة مقارنة بالساعات المجدولة ظاهرة لكل موظف. لا تحتسب هذه الساعات مبلغ الإضافي تلقائيًا.',
              'Each employee shows closed actual hours beside scheduled hours. These totals do not automatically calculate overtime pay.',
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      if (openSessions > 0)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: AdminInlineError(
            message: _txt(
              'توجد ${localizeDigits('$openSessions')} جلسات حضور بلا انصراف في الفترة؛ الساعات الفعلية المعروضة لا تشملها، راجعها قبل اعتماد المسير.',
              '$openSessions attendance sessions remain open in this period. They are excluded from actual hours; review them before approving payroll.',
            ),
          ),
        ),
      if (widget.canPrepare || widget.canApprove)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: AdminDirectoryPanel(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  preview.attendanceReviewCurrent
                      ? Icons.verified_outlined
                      : Icons.fact_check_outlined,
                  color: preview.attendanceReviewCurrent
                      ? AppColor.trendPositive
                      : AppColor.adminWarning,
                ),
                Text(
                  preview.attendanceReviewCurrent
                      ? _txt(
                          'تم تسجيل مراجعة ساعات الحضور الحالية. أي تغيير في الحضور أو الجدول يبطل المراجعة قبل الاعتماد.',
                          'The current attendance snapshot has a recorded review. Any attendance or schedule change invalidates it before approval.',
                        )
                      : _txt(
                          preview.attendanceReview?['reviewed'] == true
                              ? 'تغيّرت بيانات الحضور أو الجدول بعد آخر مراجعة؛ أعد مراجعتها قبل اعتماد المسير.'
                              : 'سجّل مراجعة ساعات الحضور وملاحظتك؛ يلزم تطابقها مع البيانات الحالية لاعتماد المسير.',
                          preview.attendanceReview?['reviewed'] == true
                              ? 'Attendance or schedule data changed after the last review. Review again before approving payroll.'
                              : 'Record an attendance review note. It must match the current data before payroll can be approved.',
                        ),
                ),
                if (!preview.attendanceReviewCurrent && widget.canPrepare)
                  FilledButton.tonalIcon(
                    onPressed: busy ? null : () => _recordAttendanceReview(),
                    icon: const AppIcon(AppIcons.checkmarkCircle02, size: 18),
                    label: Text(_txt('تسجيل المراجعة', 'Record review')),
                  ),
              ],
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Text(
          _txt(
            'تُقيّد المعاينة استرداد السلف بحد 10%، وإجمالي الخصومات المسجلة بحد 50%، وخصومات أضرار العهدة بحد أجر خمسة أيام شهريًا. راجع البنود ومستنداتها قبل الاعتماد.',
            'The preview caps advance recovery at 10%, total recorded deductions at 50%, and custody-damage deductions at five days’ wages per month. Review each item and its evidence before approval.',
          ),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      AdminMetricGrid(
        children: [
          AdminMetricCard(
            label: _txt('الإجمالي قبل الخصم', 'Gross'),
            value: _money(preview.total('gross')),
            icon: AppIcons.money01,
            iconBackground: AppColor.adminAccentSurface,
            iconColor: AppColor.adminAccent,
            compact: true,
          ),
          AdminMetricCard(
            label: _txt('الخصومات', 'Deductions'),
            value: _money(
              preview.total('attendance_deduction') +
                  preview.total('other_deductions') +
                  preview.total('advance_planned'),
            ),
            icon: AppIcons.coins01,
            iconBackground: AppColor.adminWarningSurface,
            iconColor: AppColor.adminWarning,
            compact: true,
          ),
          AdminMetricCard(
            label: _txt('صافي المعاينة', 'Preview net'),
            value: _money(preview.total('net_preview')),
            icon: AppIcons.wallet01,
            iconBackground: AppColor.trendPositiveSurface,
            iconColor: AppColor.trendPositive,
            compact: true,
          ),
          AdminMetricCard(
            label: _txt('عدد الموظفين', 'Employees'),
            value: '${preview.employees.length}',
            icon: AppIcons.userMultiple,
            iconBackground: AppColor.adminInfoSurface,
            iconColor: AppColor.adminInfo,
            compact: true,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final empty = AdminEmptyState(
          icon: AppIcons.userMultiple,
          message: _txt(
            preview.missing.isEmpty ? 'لا يوجد موظفون مؤهلون لهذه الفترة' : 'لا يوجد موظفون مؤهلون. راجع البيانات الناقصة أعلى الصفحة وأكمل سجل التوظيف والراتب.',
            preview.missing.isEmpty ? 'No eligible employees for this period' : 'No eligible employees. Review the missing records above and complete employment and salary details.',
          ),
        );
        if (constraints.maxWidth < 700) {
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              ...leading,
              if (preview.employees.isEmpty)
                empty
              else
                for (final row in preview.employees) ...[
                  _previewCard(row, preview),
                  const SizedBox(height: AppSpacing.xs),
                ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...leading,
            Expanded(
              child: preview.employees.isEmpty ? empty : _previewTable(preview),
            ),
          ],
        );
      },
    );
  }

  Widget _previewTable(HrPayrollPreview preview) => AdminDirectoryPanel(
    padding: EdgeInsets.zero,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: [
          DataColumn(label: Text(_txt('الموظف', 'Employee'))),
          DataColumn(
            label: Text(_txt('الفعلي / المجدول', 'Actual / scheduled')),
          ),
          DataColumn(label: Text(_txt('الراتب الأساسي', 'Basic salary'))),
          DataColumn(label: Text(_txt('الخصم للحضور', 'Attendance deduction'))),
          DataColumn(label: Text(_txt('خصم السلفة', 'Advance deduction'))),
          DataColumn(label: Text(_txt('الصافي', 'Net'))),
        ],
        rows: preview.employees
            .map(
              (row) => DataRow(
                cells: [
                  DataCell(Text('${row['staff_name'] ?? '—'}')),
                  DataCell(
                    Text(_attendanceHoursSummary(preview, row['staff_id'])),
                  ),
                  DataCell(Text(_money(row['basic_salary']))),
                  DataCell(Text(_money(row['attendance_deduction']))),
                  DataCell(Text(_money(row['advance_planned']))),
                  DataCell(Text(_money(row['net_preview']))),
                ],
              ),
            )
            .toList(growable: false),
      ),
    ),
  );

  Widget _previewCard(
    HrJson row,
    HrPayrollPreview preview,
  ) => AdminDirectoryPanel(
    padding: const EdgeInsets.all(AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${row['staff_name'] ?? '—'}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Text(
          '${_txt('الفعلي / المجدول', 'Actual / scheduled')}: ${_attendanceHoursSummary(preview, row['staff_id'])}',
        ),
        Text(
          '${_txt('الأساسي', 'Basic')}: ${_money(row['basic_salary'])} · ${_txt('خصم الحضور', 'Attendance')}: ${_money(row['attendance_deduction'])}',
        ),
        Text(
          '${_txt('السلف', 'Advances')}: ${_money(row['advance_planned'])} · ${_txt('الصافي', 'Net')}: ${_money(row['net_preview'])}',
        ),
      ],
    ),
  );

  String _attendanceHoursSummary(HrPayrollPreview preview, Object? staffId) {
    final hours = preview.attendanceHoursFor('${staffId ?? ''}');
    if (hours == null) return '—';
    final actual = (hours['actual_work_minutes'] as num?)?.toInt() ?? 0;
    final scheduled = (hours['scheduled_minutes'] as num?)?.toInt() ?? 0;
    final open = (hours['open_sessions'] as num?)?.toInt() ?? 0;
    final value =
        '${localizeDigits((actual / 60).toStringAsFixed(2))} / '
        '${localizeDigits((scheduled / 60).toStringAsFixed(2))} h';
    return open > 0
        ? '$value · ${_txt('${localizeDigits('$open')} مفتوح', '$open open')}'
        : value;
  }

  Future<void> _generate(HrPayrollPreview preview) async {
    final run = preview.run;
    final existingCalculated = run?['status'] == 'calculated';
    final note = await _noteDialog(
      title: existingCalculated
          ? _txt('إعادة احتساب المسير؟', 'Recalculate this run?')
          : _txt('إنشاء المسير؟', 'Generate this run?'),
      message: existingCalculated
          ? _txt(
              'إعادة الاحتساب تستبدل تفاصيل المسير المحسوب السابق لهذه الفترة، مع تسجيل نسخة الحساب في التدقيق.',
              'Recalculation replaces the current draft statements for this period. The calculation revision remains audited.',
            )
          : _txt(
              'سيُنشأ مسير مركزي واحد لهذه الفترة.',
              'One consolidated company-wide run will be created for this period.',
            ),
      required: false,
    );
    if (note == null) return;
    await _cubit.generate(note.trim().isEmpty ? null : note.trim());
  }

  Future<void> _recordAttendanceReview() async {
    final note = await _noteDialog(
      title: _txt('مراجعة ساعات الحضور', 'Review attendance hours'),
      message: _txt(
        'دوّن ما راجعته، بما يشمل الجلسات المفتوحة أو فروقات الساعات إن وجدت. تُربط المراجعة ببصمة بيانات الفترة، وتبطل عند تغيّر الحضور أو الجدول.',
        'Describe what you reviewed, including open sessions or hour variances. The review is tied to this period’s data and becomes stale when attendance or schedules change.',
      ),
      required: true,
      minLength: 10,
    );
    if (note == null) return;
    final saved = await _cubit.recordAttendanceReview(note);
    if (saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _txt(
              'سُجلت المراجعة على بيانات الفترة الحالية.',
              'Review recorded for the current period data.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openRun(HrPayrollRun run) async {
    await _cubit.loadRun(run.id, includeAttendanceReview: widget.canApprove);
    if (!mounted || _cubit.state.detail == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => _RunDialog(
        detail: _cubit.state.detail!,
        busy: _cubit.state.actionBusy,
        canApprove: widget.canApprove,
        canPay: widget.canPay,
        canPrepare: widget.canPrepare,
        canExport: widget.canExport,
        canManageWps: widget.canManageWps,
        canExportWps: widget.canExportWps,
        fetchExport: () => _cubit.exportRun(run.id),
        fetchWpsReadiness: () => _cubit.loadWpsReadiness(run.id),
        generateWpsFile: (reference, date) => _cubit.generateWpsFile(
          runId: run.id,
          fileReference: reference,
          valueDate: date,
        ),
        loadWpsEmployeeProfile: _cubit.loadWpsEmployeeProfile,
        saveWpsEmployeeProfile: _cubit.saveWpsEmployeeProfile,
        loadWpsEstablishmentProfile: _cubit.loadWpsEstablishmentProfile,
        saveWpsEstablishmentProfile: _cubit.saveWpsEstablishmentProfile,
        onApprove: (note) => _runAction(() => _cubit.approve(run.id, note)),
        onPay: (note) => _runAction(() => _cubit.markPaid(run.id, note)),
        onCancel: (note) => _runAction(() => _cubit.cancel(run.id, note!)),
        onClose: (note) => _runAction(() => _cubit.closePeriod(run.id, note)),
        onCorrection: (statementId, kind, amount, reason, date) => _runAction(
          () => _cubit.correction(
            statementId: statementId,
            kind: kind,
            amount: amount,
            reason: reason,
            effectiveDate: date,
          ),
        ),
      ),
    );
  }

  Future<void> _manageWpsEstablishment() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => HrWpsEstablishmentProfileDialog(
        load: _cubit.loadWpsEstablishmentProfile,
        save: _cubit.saveWpsEstablishmentProfile,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _txt(
              'تم حفظ بيانات المنشأة بشكل مشفّر.',
              'Establishment details saved encrypted.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _runAction(Future<bool> Function() action) async {
    final ok = await action();
    if (ok && mounted) Navigator.of(context, rootNavigator: true).pop();
  }

  Future<String?> _noteDialog({
    required String title,
    String? message,
    required bool required,
    int minLength = 1,
  }) => _PayrollNoteDialog.ask(
    context,
    title: title,
    message: message,
    required: required,
    minLength: minLength,
  );

  Color _runStatusColor(String value) => switch (value) {
    'paid' => AppColor.trendPositive,
    'approved' => AppColor.adminInfo,
    'calculated' => AppColor.adminAccent,
    'cancelled' => AppColor.trendNegative,
    _ => AppColor.adminMuted,
  };

  String _money(Object? value) {
    final amount = (value as num?)?.toDouble() ?? 0;
    return '${localizeDigits(formatAmount(amount))} ${_txt('ر.س', 'SAR')}';
  }

  String _missingDataSummary(List<HrJson> rows) {
    final details = rows
        .map((row) {
          final name = '${row['staff_name'] ?? row['staff_id'] ?? '—'}';
          final reason = '${row['reason'] ?? ''}';
          final localizedReason = switch (reason) {
            'no employment record' => _txt(
              'لا يوجد سجل توظيف',
              'No active employment record',
            ),
            'no compensation covering the period' => _txt(
              'لا يوجد راتب ساري يغطي الفترة',
              'No compensation covers this period',
            ),
            _ => reason,
          };
          return '$name: $localizedReason';
        })
        .join('، ');
    return '${_txt('بيانات ناقصة تمنع احتساب بعض الموظفين', 'Missing data excludes employees from calculation')}: $details';
  }

  String _month(int month) {
    const en = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    const ar = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    if (month < 1 || month > 12) return '$month';
    return AppLocale.instance.isArabic ? ar[month - 1] : en[month - 1];
  }

  String _status(String value) => switch (value) {
    'draft' => _txt('مسودة', 'Draft'),
    'calculated' => _txt('محسوب', 'Calculated'),
    'approved' => _txt('معتمد', 'Approved'),
    'paid' => _txt('مدفوع', 'Paid'),
    'cancelled' => _txt('ملغى', 'Cancelled'),
    _ => value,
  };
  String _txt(String ar, String en) => AppLocale.instance.isArabic ? ar : en;
}

class _RunDialog extends StatelessWidget {
  const _RunDialog({
    required this.detail,
    required this.busy,
    required this.canApprove,
    required this.canPay,
    required this.canPrepare,
    required this.canExport,
    required this.canManageWps,
    required this.canExportWps,
    required this.fetchExport,
    required this.fetchWpsReadiness,
    required this.generateWpsFile,
    required this.loadWpsEmployeeProfile,
    required this.saveWpsEmployeeProfile,
    required this.loadWpsEstablishmentProfile,
    required this.saveWpsEstablishmentProfile,
    required this.onApprove,
    required this.onPay,
    required this.onCancel,
    required this.onClose,
    required this.onCorrection,
  });
  final HrJson detail;
  final bool busy;
  final bool canApprove;
  final bool canPay;
  final bool canPrepare;
  final bool canExport;
  final bool canManageWps;
  final bool canExportWps;
  final ValueChanged<String?> onApprove;
  final Future<HrJson> Function() fetchExport;
  final Future<HrJson> Function() fetchWpsReadiness;
  final Future<HrJson> Function(String reference, DateTime valueDate)
  generateWpsFile;
  final Future<HrJson?> Function(String staffId) loadWpsEmployeeProfile;
  final Future<void> Function({
    required String staffId,
    required String bankCode,
    required String bankName,
    required String iban,
    required String legalName,
    required String idKind,
    required String idNumber,
  })
  saveWpsEmployeeProfile;
  final HrWpsProfileLoader loadWpsEstablishmentProfile;
  final Future<void> Function({
    required String bankDestinationCode,
    required String establishmentBankId,
    required String molEstablishmentId,
    required String bankIban,
  })
  saveWpsEstablishmentProfile;
  final ValueChanged<String?> onPay;
  final ValueChanged<String?> onCancel;
  final ValueChanged<String?> onClose;
  final void Function(String, String, double, String, DateTime?) onCorrection;

  @override
  Widget build(BuildContext context) {
    final ar = AppLocale.instance.isArabic;
    final statements = hrJsonList(detail['statements']);
    final status = '${detail['status'] ?? 'draft'}';
    final attendanceReview = hrJson(detail['attendance_review']);
    final attendanceReviewCurrent = attendanceReview?['current'] == true;
    final closed = detail['closed_at'] != null;
    final actions = <Widget>[
      if (canExport && statements.isNotEmpty)
        TextButton.icon(
          onPressed: busy ? null : () => _exportStatements(context, ar),
          icon: const AppIcon(AppIcons.download01, size: AppSizes.px18),
          label: Text(ar ? 'تصدير CSV' : 'Export CSV'),
        ),
      if (canManageWps && statements.isNotEmpty)
        TextButton.icon(
          onPressed: busy ? null : () => _editWpsEstablishment(context, ar),
          icon: const Icon(Icons.account_balance_outlined, size: 18),
          label: Text(
            ar ? 'بيانات المنشأة البنكية' : 'Establishment bank details',
          ),
        ),
      if (canExportWps && statements.isNotEmpty)
        TextButton.icon(
          onPressed: busy ? null : () => _showWpsReadiness(context, ar),
          icon: const Icon(Icons.verified_outlined, size: 18),
          label: Text(ar ? 'جاهزية حماية الأجور' : 'WPS readiness'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(ar ? 'إغلاق' : 'Close'),
      ),
      if (canPrepare && (status == 'draft' || status == 'calculated'))
        TextButton(
          onPressed: busy
              ? null
              : () async {
                  final note = await _PayrollNoteDialog.ask(
                    context,
                    title: ar ? 'إلغاء المسير' : 'Cancel run',
                    required: true,
                  );
                  if (note != null) onCancel(note);
                },
          child: Text(ar ? 'إلغاء المسير' : 'Cancel run'),
        ),
      if (canApprove && status == 'calculated' && attendanceReviewCurrent)
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  final note = await _PayrollNoteDialog.ask(
                    context,
                    title: ar ? 'اعتماد المسير' : 'Approve run',
                    required: false,
                  );
                  if (note != null) onApprove(note.isEmpty ? null : note);
                },
          child: Text(ar ? 'اعتماد' : 'Approve'),
        ),
      if (canPay && status == 'approved')
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  final note = await _PayrollNoteDialog.ask(
                    context,
                    title: ar ? 'تسجيل الصرف' : 'Record payment',
                    required: true,
                    payment: true,
                  );
                  if (note != null) onPay(note);
                },
          child: Text(ar ? 'تسجيل الصرف' : 'Record payment'),
        ),
      if (canPay && status == 'paid' && !closed)
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  final note = await _PayrollNoteDialog.ask(
                    context,
                    title: ar ? 'إغلاق فترة الرواتب' : 'Close payroll period',
                    required: false,
                  );
                  if (note != null) onClose(note.isEmpty ? null : note);
                },
          child: Text(ar ? 'إغلاق الفترة' : 'Close period'),
        ),
    ];
    return AlertDialog(
      title: Text(
        '${_month(ar, (detail['period_month'] as num?)?.toInt() ?? 0)} ${detail['period_year'] ?? ''} · ${_status(ar, status)}',
      ),
      content: SizedBox(
        width: MediaQuery.sizeOf(context).width < 900
            ? MediaQuery.sizeOf(context).width - 80
            : 820,
        height: MediaQuery.sizeOf(context).height < 900
            ? (MediaQuery.sizeOf(context).height - 400).clamp(180.0, 460.0)
            : (MediaQuery.sizeOf(context).height - 220).clamp(160.0, 620.0),
        child: ListView(
          children: [
            Text(
              '${ar ? 'رقم نسخة الاحتساب' : 'Calculation revision'}: ${detail['calc_seq'] ?? '—'} · ${ar ? 'الموظفون' : 'Employees'}: ${detail['statement_count'] ?? 0}',
            ),
            Text(
              '${ar ? 'الإجمالي' : 'Gross'}: ${_money(detail['total_gross'])} · ${ar ? 'الخصومات' : 'Deductions'}: ${_money(detail['total_deductions'])} · ${ar ? 'الصافي' : 'Net'}: ${_money(detail['total_net'])}',
            ),
            if (canApprove && status == 'calculated')
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  attendanceReviewCurrent
                      ? (ar
                            ? 'مراجعة ساعات الحضور الحالية مسجلة.'
                            : 'A current attendance-hours review is recorded.')
                      : (ar
                            ? 'يلزم تسجيل مراجعة ساعات الحضور الحالية قبل الاعتماد. اطلب من مدير الرواتب تسجيلها ثم أعد فتح المسير للتحقق.'
                            : 'A current attendance-hours review is required. Ask a payroll manager to record it, then reopen this run.'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: attendanceReviewCurrent
                        ? AppColor.trendPositive
                        : AppColor.adminWarning,
                  ),
                ),
              ),
            if (status == 'paid')
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  ar
                      ? 'تم تسجيل المسير كمدفوع؛ لا ينفذ التطبيق تحويلًا ماليًا.'
                      : 'The run is marked paid; the app does not initiate a transfer.',
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            if (statements.isEmpty)
              Center(child: Text(ar ? 'لا توجد كشوف' : 'No statements'))
            else
              for (var index = 0; index < statements.length; index++) ...[
                if (index > 0) const Divider(height: 1),
                Builder(
                  builder: (context) {
                    final row = statements[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${row['staff_name'] ?? '—'}'),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '${ar ? 'أساسي' : 'Basic'} ${_money(row['basic_salary'])} · ${ar ? 'خصومات' : 'Deductions'} ${_money(row['deductions_total'])}',
                          ),
                          Text(
                            '${ar ? 'الصافي' : 'Net'} ${_money(row['net'])}',
                          ),
                          if (canManageWps ||
                              (canPrepare &&
                                  (status == 'approved' || status == 'paid') &&
                                  !closed))
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Wrap(
                                spacing: AppSpacing.xs,
                                children: [
                                  if (canManageWps)
                                    IconButton(
                                      tooltip: ar
                                          ? 'بيانات البنك والهوية لحماية الأجور'
                                          : 'WPS bank and identity details',
                                      icon: const Icon(
                                        Icons.account_balance_wallet_outlined,
                                      ),
                                      onPressed: busy
                                          ? null
                                          : () => _editWpsEmployee(
                                              context,
                                              ar,
                                              row,
                                            ),
                                    ),
                                  if (canPrepare &&
                                      (status == 'approved' ||
                                          status == 'paid') &&
                                      !closed)
                                    IconButton(
                                      tooltip: ar
                                          ? 'إنشاء تسوية'
                                          : 'Create correction',
                                      icon: const AppIcon(AppIcons.edit01),
                                      onPressed: busy
                                          ? null
                                          : () async {
                                              final draft =
                                                  await _PayrollCorrectionDialog.ask(
                                                    context,
                                                    ar: ar,
                                                    periodYear:
                                                        (detail['period_year']
                                                                as num?)
                                                            ?.toInt() ??
                                                        DateTime.now().year,
                                                    periodMonth:
                                                        (detail['period_month']
                                                                as num?)
                                                            ?.toInt() ??
                                                        DateTime.now().month,
                                                  );
                                              if (draft != null) {
                                                onCorrection(
                                                  '${row['statement_id']}',
                                                  draft.kind,
                                                  draft.amount,
                                                  draft.reason,
                                                  draft.effectiveDate,
                                                );
                                              }
                                            },
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
          ],
        ),
      ),
      actions: actions,
    );
  }

  Future<void> _editWpsEmployee(
    BuildContext context,
    bool arabic,
    HrJson row,
  ) async {
    final staffId = '${row['staff_id'] ?? ''}';
    if (staffId.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => HrWpsEmployeeProfileDialog(
        staffId: staffId,
        load: loadWpsEmployeeProfile,
        save: saveWpsEmployeeProfile,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            arabic
                ? 'تم حفظ بيانات حماية الأجور بشكل مشفّر.'
                : 'WPS details saved encrypted.',
          ),
        ),
      );
    }
  }

  Future<void> _editWpsEstablishment(BuildContext context, bool arabic) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => HrWpsEstablishmentProfileDialog(
        load: loadWpsEstablishmentProfile,
        save: saveWpsEstablishmentProfile,
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            arabic
                ? 'تم حفظ بيانات المنشأة بشكل مشفّر.'
                : 'Establishment details saved encrypted.',
          ),
        ),
      );
    }
  }

  Future<void> _showWpsReadiness(BuildContext context, bool arabic) async {
    try {
      final readiness = await fetchWpsReadiness();
      if (!context.mounted) return;
      final companyReady = readiness['company_profile_ready'] == true;
      final missing =
          (readiness['missing_staff_profile_count'] as num?)?.toInt() ?? 0;
      final nonSar =
          (readiness['non_sar_statement_count'] as num?)?.toInt() ?? 0;
      final count = (readiness['staff_count'] as num?)?.toInt() ?? 0;
      final ready = readiness['ready'] == true;
      final allBranchScope = readiness['all_branch_scope'] == true;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            arabic ? 'جاهزية بيانات حماية الأجور' : 'WPS profile readiness',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ready
                    ? (arabic
                          ? 'اكتملت بيانات الملف لهذا المسير.'
                          : 'Required profiles are configured for this run.')
                    : (arabic
                          ? 'تحتاج إلى إكمال البيانات قبل تجهيز الملف.'
                          : 'Complete the required profiles before preparing the file.'),
              ),
              const SizedBox(height: 12),
              Text(
                '${arabic ? 'ملف المنشأة' : 'Establishment profile'}: ${companyReady ? (arabic ? 'مكتمل' : 'Ready') : (arabic ? 'ناقص' : 'Missing')}',
              ),
              Text(
                '${arabic ? 'الموظفون ضمن نطاقك' : 'Employees in your scope'}: $count',
              ),
              Text(
                '${arabic ? 'ملفات الموظفين الناقصة' : 'Missing employee profiles'}: $missing',
              ),
              Text(
                '${arabic ? 'مسيرات بعملة غير الريال' : 'Non-SAR statements'}: $nonSar',
              ),
              const SizedBox(height: 12),
              Text(
                arabic
                    ? 'سيُنشأ ملف تعليمات للمصرف فقط. يجب أن يعالجه المصرف ويعيد الملف المعتمد قبل رفعه إلى مدد.'
                    : 'This creates bank payment instructions only. The bank must process and return its certified file before Mudad submission.',
              ),
              if (!allBranchScope) ...[
                const SizedBox(height: 8),
                Text(
                  arabic
                      ? 'يتطلب ملف البنك صلاحية تشمل جميع فروع المنشأة؛ البيانات المعروضة هنا ضمن نطاقك فقط.'
                      : 'Bank files require access to every establishment branch. The figures above reflect your current scope only.',
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  ready && allBranchScope && detail['status'] == 'approved'
                  ? () async {
                      Navigator.pop(dialogContext);
                      await _prepareWpsFile(context, arabic);
                    }
                  : null,
              child: Text(arabic ? 'تجهيز ملف البنك' : 'Prepare bank file'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(arabic ? 'إغلاق' : 'Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              arabic
                  ? 'تعذر فحص جاهزية حماية الأجور.'
                  : 'Could not load WPS readiness.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _prepareWpsFile(BuildContext context, bool arabic) async {
    final referenceController = TextEditingController();
    final today = DateTime.now();
    DateTime valueDate = DateTime(today.year, today.month, today.day);
    final values = await showDialog<(String, DateTime)?>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            arabic ? 'تجهيز ملف تعليمات البنك' : 'Prepare bank payment file',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: referenceController,
                maxLength: 16,
                decoration: InputDecoration(
                  labelText: arabic
                      ? 'مرجع ملف فريد (حتى 16 حرفاً/رقماً)'
                      : 'Unique file reference (up to 16 letters/numbers)',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: valueDate,
                    firstDate: DateTime(today.year, today.month, today.day),
                    lastDate: DateTime(today.year + 2),
                  );
                  if (picked != null) setDialogState(() => valueDate = picked);
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  '${arabic ? 'تاريخ الصرف' : 'Value date'}: ${valueDate.year}-${valueDate.month.toString().padLeft(2, '0')}-${valueDate.day.toString().padLeft(2, '0')}',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(arabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, (
                referenceController.text.trim(),
                valueDate,
              )),
              child: Text(arabic ? 'إنشاء وتنزيل' : 'Generate and download'),
            ),
          ],
        ),
      ),
    );
    referenceController.dispose();
    if (values == null || !context.mounted) return;
    try {
      if (!RegExp(r'^[A-Za-z0-9]{1,16}$').hasMatch(values.$1)) {
        throw StateError('Invalid WPS reference');
      }
      final result = await generateWpsFile(values.$1, values.$2);
      final content = result['content'];
      final fileName = result['file_name'];
      if (content is! String || content.isEmpty || fileName is! String) {
        throw StateError('Invalid WPS response');
      }
      await FilePicker.saveFile(
        dialogTitle: arabic
            ? 'حفظ ملف تعليمات البنك'
            : 'Save bank payment file',
        fileName: fileName,
        bytes: Uint8List.fromList(utf8.encode(content)),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              arabic
                  ? 'هذا ملف تعليمات للمصرف؛ لا يؤكد تنفيذ التحويل أو رفع مدد.'
                  : 'Bank instructions only; this does not confirm payment or Mudad submission.',
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              arabic
                  ? 'تعذر إنشاء ملف حماية الأجور. تحقق من الصلاحيات والمرجع الفريد والملف المعتمد.'
                  : 'Could not create the WPS file. Check access, unique reference, and approved payroll status.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportStatements(BuildContext context, bool arabic) async {
    final year = (detail['period_year'] as num?)?.toInt() ?? 0;
    final month = (detail['period_month'] as num?)?.toInt() ?? 0;
    try {
      final fresh = await fetchExport();
      if (!context.mounted) return;
      final statements = hrJsonList(fresh['statements']);
      if (fresh['run_id'] != detail['run_id'] ||
          statements.isEmpty ||
          fresh['period_year'] != year ||
          fresh['period_month'] != month) {
        throw StateError('Invalid export');
      }
      await FilePicker.saveFile(
        dialogTitle: arabic ? 'تصدير كشف الرواتب' : 'Export payroll statements',
        fileName: 'payroll-$year-${month.toString().padLeft(2, '0')}.csv',
        bytes: HrPayrollCsv.encode(
          year: year,
          month: month,
          statements: statements,
          arabic: arabic,
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              arabic
                  ? 'تعذر تصدير كشف الرواتب.'
                  : 'Could not export payroll statements.',
            ),
          ),
        );
      }
    }
  }

  static String _money(Object? value) =>
      '${localizeDigits(formatAmount((value as num?)?.toDouble() ?? 0))} ${AppLocale.instance.isArabic ? 'ر.س' : 'SAR'}';
  static String _month(bool ar, int month) {
    const en = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const aa = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    if (month < 1 || month > 12) return '$month';
    return ar ? aa[month - 1] : en[month - 1];
  }

  static String _status(bool ar, String value) => switch (value) {
    'draft' => ar ? 'مسودة' : 'Draft',
    'calculated' => ar ? 'محسوب' : 'Calculated',
    'approved' => ar ? 'معتمد' : 'Approved',
    'paid' => ar ? 'مدفوع' : 'Paid',
    'cancelled' => ar ? 'ملغى' : 'Cancelled',
    _ => value,
  };
}

class _PayrollNoteDialog extends StatefulWidget {
  const _PayrollNoteDialog({
    required this.title,
    required this.required,
    this.payment = false,
    this.message,
    this.minLength = 1,
  });
  final String title;
  final bool required;
  final bool payment;
  final String? message;
  final int minLength;
  static Future<String?> ask(
    BuildContext context, {
    required String title,
    required bool required,
    bool payment = false,
    String? message,
    int minLength = 1,
  }) => showDialog<String>(
    context: context,
    builder: (_) => _PayrollNoteDialog(
      title: title,
      required: required,
      payment: payment,
      message: message,
      minLength: minLength,
    ),
  );
  @override
  State<_PayrollNoteDialog> createState() => _PayrollNoteDialogState();
}

class _PayrollNoteDialogState extends State<_PayrollNoteDialog> {
  final _controller = TextEditingController();
  bool _invalid = false;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppLocale.instance.isArabic;
    return AlertDialog(
      title: Text(widget.title),
      content: adminDialogFormContent(
        width: AppDimensions.dialogPanelWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.payment)
              Text(
                ar
                    ? 'سجّل مرجع التحويل الخارجي أو إثبات الدفع. هذا الإجراء لا يحوّل الأموال.'
                    : 'Enter the external transfer reference or proof. This action does not move money.',
              ),
            if (widget.message != null) Text(widget.message!),
            TextField(
              controller: _controller,
              maxLength: 500,
              minLines: widget.required ? 2 : 1,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: widget.required
                    ? (ar
                          ? 'السبب أو المرجع مطلوب'
                          : 'Reason or reference required')
                    : (ar ? 'ملاحظة اختيارية' : 'Optional note'),
                errorText: _invalid
                    ? (ar
                          ? 'أدخل ${widget.minLength} أحرف على الأقل'
                          : 'Enter at least ${widget.minLength} characters')
                    : null,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ar ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (widget.required &&
                _controller.text.trim().length < widget.minLength) {
              setState(() => _invalid = true);
              return;
            }
            Navigator.pop(context, _controller.text.trim());
          },
          child: Text(ar ? 'متابعة' : 'Continue'),
        ),
      ],
    );
  }
}

class _PayrollCorrectionDraft {
  const _PayrollCorrectionDraft(
    this.kind,
    this.amount,
    this.reason,
    this.effectiveDate,
  );
  final String kind;
  final double amount;
  final String reason;
  final DateTime effectiveDate;
}

class _PayrollCorrectionDialog extends StatefulWidget {
  const _PayrollCorrectionDialog({
    required this.ar,
    required this.periodYear,
    required this.periodMonth,
  });
  final bool ar;
  final int periodYear;
  final int periodMonth;
  static Future<_PayrollCorrectionDraft?> ask(
    BuildContext context, {
    required bool ar,
    required int periodYear,
    required int periodMonth,
  }) => showDialog<_PayrollCorrectionDraft>(
    context: context,
    builder: (_) => _PayrollCorrectionDialog(
      ar: ar,
      periodYear: periodYear,
      periodMonth: periodMonth,
    ),
  );
  @override
  State<_PayrollCorrectionDialog> createState() =>
      _PayrollCorrectionDialogState();
}

class _PayrollCorrectionDialogState extends State<_PayrollCorrectionDialog> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  String _kind = 'allowance';
  late DateTime _effectiveDate;
  String? _error;
  @override
  void initState() {
    super.initState();
    _effectiveDate = DateTime(widget.periodYear, widget.periodMonth + 1, 1);
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.ar;
    return AlertDialog(
      title: Text(ar ? 'تسوية على كشف الراتب' : 'Payroll statement correction'),
      content: SizedBox(
        width: AppDimensions.dialogPickerWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _kind,
              decoration: InputDecoration(
                labelText: ar ? 'نوع التسوية' : 'Correction type',
              ),
              items: [
                DropdownMenuItem(
                  value: 'allowance',
                  child: Text(ar ? 'بدل' : 'Allowance'),
                ),
                DropdownMenuItem(
                  value: 'bonus',
                  child: Text(ar ? 'مكافأة' : 'Bonus'),
                ),
                DropdownMenuItem(
                  value: 'commission',
                  child: Text(ar ? 'عمولة' : 'Commission'),
                ),
                DropdownMenuItem(
                  value: 'overtime',
                  child: Text(ar ? 'عمل إضافي' : 'Overtime'),
                ),
                DropdownMenuItem(
                  value: 'deduction',
                  child: Text(ar ? 'خصم' : 'Deduction'),
                ),
              ],
              onChanged: (value) => setState(() => _kind = value ?? _kind),
            ),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: ar ? 'المبلغ' : 'Amount'),
            ),
            TextField(
              controller: _reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 3,
              decoration: InputDecoration(labelText: ar ? 'السبب' : 'Reason'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(ar ? 'تاريخ السريان' : 'Effective date'),
              subtitle: Text(
                '${_effectiveDate.year}-${_effectiveDate.month.toString().padLeft(2, '0')}-${_effectiveDate.day.toString().padLeft(2, '0')}',
              ),
              trailing: IconButton(
                tooltip: ar ? 'اختيار التاريخ' : 'Choose date',
                icon: const AppIcon(AppIcons.calendar01),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _effectiveDate,
                    firstDate: DateTime(
                      widget.periodYear,
                      widget.periodMonth,
                      2,
                    ),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => _effectiveDate = picked);
                },
              ),
            ),
            if (_error != null) AdminInlineError(message: _error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ar ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(_amount.text.trim());
            if (amount == null || amount <= 0 || _reason.text.trim().isEmpty) {
              setState(
                () => _error = ar
                    ? 'أدخل مبلغًا موجبًا وسببًا للتسوية'
                    : 'Enter a positive amount and a reason',
              );
              return;
            }
            Navigator.pop(
              context,
              _PayrollCorrectionDraft(
                _kind,
                amount,
                _reason.text.trim(),
                _effectiveDate,
              ),
            );
          },
          child: Text(ar ? 'إرسال للتسوية' : 'Submit correction'),
        ),
      ],
    );
  }
}
