import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';

import 'hr_obligations_repository.dart';
import 'hr_obligation_summary.dart';
import 'hr_obligation_dates.dart';

String _t(String ar, String en) => AppLocale.instance.isArabic ? ar : en;

const _article40EmployerBorneKinds = <String>{
  'recruitment_fee',
  'iqama',
  'work_permit',
  'employer_delay_fine',
  'profession_change_fee',
  'service_transfer_fee',
  'exit_reentry_fee',
  'return_ticket',
};

String _kindLabel(String kind) => switch (kind) {
  'recruitment_fee' => _t('رسوم الاستقدام', 'Recruitment fees'),
  'iqama' => _t('الإقامة', 'Residency permit'),
  'work_permit' => _t('رخصة العمل', 'Work permit'),
  'employer_delay_fine' => _t(
    'غرامة تأخير بسبب صاحب العمل',
    'Employer-caused late fine',
  ),
  'profession_change_fee' => _t('تغيير المهنة', 'Profession change'),
  'service_transfer_fee' => _t('نقل الخدمات', 'Service transfer'),
  'exit_reentry_fee' => _t('الخروج والعودة', 'Exit and re-entry'),
  'return_ticket' => _t(
    'تذكرة العودة بعد انتهاء العلاقة',
    'Return ticket after employment',
  ),
  'expat_levy' => _t('المقابل المالي', 'Expatriate levy'),
  'medical_insurance' => _t('التأمين الطبي', 'Medical insurance'),
  'passport' => _t('جواز السفر', 'Passport'),
  'health_certificate' => _t('الشهادة الصحية', 'Health certificate'),
  'contract' => _t('العقد', 'Contract'),
  _ => _t('أخرى', 'Other'),
};

String _statusLabel(Object? value) => switch (value) {
  'planned' => _t('مخطط', 'Planned'),
  'invoice_pending' => _t('بانتظار الفاتورة', 'Invoice pending'),
  'approval_pending' => _t('بانتظار الاعتماد', 'Approval pending'),
  'payment_pending' => _t('بانتظار السداد', 'Payment pending'),
  'paid' => _t('مدفوع', 'Paid'),
  'verified' => _t('تم التحقق', 'Verified'),
  'cancelled' => _t('ملغى', 'Cancelled'),
  _ => '$value',
};

String _responsibilityLabel(Object? value) => switch (value) {
  'employer' => _t('على صاحب العمل', 'Employer cost'),
  _ => _t('المسؤولية قيد المراجعة', 'Responsibility under review'),
};

class HrObligationsPage extends StatefulWidget {
  const HrObligationsPage({
    super.key,
    required this.canManage,
    this.repository,
  });
  final bool canManage;
  final HrObligationsRepository? repository;
  @override
  State<HrObligationsPage> createState() => _HrObligationsPageState();
}

class _HrObligationsPageState extends State<HrObligationsPage> {
  late final HrObligationsRepository _repository =
      widget.repository ?? SupabaseHrObligationsRepository();
  List<Map<String, dynamic>>? _rows;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _repository.load();
      if (mounted) setState(() => _rows = rows);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _t(
            'تعذر تحميل الالتزامات',
            'Could not load obligations',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? current]) async {
    try {
      final staff = await _repository.loadStaff();
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _ObligationDialog(
          repository: _repository,
          staff: staff,
          current: current,
        ),
      );
      if (saved == true) await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _t(
                'تعذر تحميل الموظفين المصرح بهم',
                'Could not load authorized staff',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _planRenewal(Map<String, dynamic> current) async {
    final dueDate = DateTime.tryParse('${current['due_on'] ?? ''}');
    if (dueDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t('تاريخ الاستحقاق غير صالح', 'The due date is invalid'),
          ),
        ),
      );
      return;
    }
    final paidDate = DateTime.tryParse('${current['paid_on'] ?? ''}');
    final months = (current['coverage_months'] as num?)?.toInt() ?? 12;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ObligationDialog(
        repository: _repository,
        staff: [
          {'staff_id': current['staff_id'], 'full_name': current['staff_name']},
        ],
        current: current,
        renewal: true,
        renewalDueDate: nextObligationDueDate(
          dueDate: dueDate,
          paidDate: paidDate,
          coverageMonths: months,
        ),
      ),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    child: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AdminPageHeader(
            title: _t('التزامات الموظفين', 'Employee obligations'),
            subtitle: _t(
              'مواعيد التجديد والمبالغ الفعلية والمتوقعة',
              'Renewal dates and actual or expected amounts',
            ),
            subtitleColor: Theme.of(context).brightness == Brightness.dark
                ? AppColor.darkTextSecondary
                : AppColor.greyColor,
            actions: [
              IconButton(
                onPressed: _loading ? null : _load,
                tooltip: _t('تحديث', 'Refresh'),
                icon: const Icon(Icons.refresh),
              ),
              if (widget.canManage)
                FilledButton.icon(
                  onPressed: _loading ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: Text(_t('إضافة التزام', 'Add obligation')),
                ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
        if (_rows != null && _rows!.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _summaryCards(),
            ),
          ),
        if (_loading && _rows == null)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: AdminLoadingView(),
          )
        else if (_error != null && _rows == null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AdminFailureView(message: _error!, onRetry: _load),
          )
        else if (_rows?.isEmpty ?? true)
          SliverToBoxAdapter(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .5,
              child: AdminEmptyState(
                icon: AppIcons.calendar01,
                message: _t(
                  'لا توجد التزامات مسجلة',
                  'No obligations recorded',
                ),
                hint: _t(
                  'أضف موعد الإقامة أو التأمين أو غيره من الالتزامات',
                  'Add residency, insurance, or other due dates',
                ),
              ),
            ),
          )
        else
          SliverList.separated(
            itemCount: _rows!.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final row = _rows![index];
              return Card(
                child: ListTile(
                  title: Text('${row['staff_name']} · ${row['title']}'),
                  subtitle: Text(
                    '${_dueDateLabel(context, row)} · ${_statusLabel(row['status'])}\n${_amountLabel(row)}\n${_responsibilityLabel(row['cost_responsibility'])}',
                  ),
                  isThreeLine: true,
                  onTap: widget.canManage ? () => _edit(row) : null,
                  trailing:
                      widget.canManage &&
                          const {'paid', 'verified'}.contains(row['status'])
                      ? IconButton(
                          tooltip: _t(
                            'تخطيط التجديد التالي',
                            'Plan next renewal',
                          ),
                          onPressed: () => _planRenewal(row),
                          icon: const Icon(Icons.event_repeat_outlined),
                        )
                      : null,
                ),
              );
            },
          ),
      ],
    ),
  );

  String _dueDateLabel(BuildContext context, Map<String, dynamic> row) {
    final due = DateTime.tryParse('${row['due_on'] ?? ''}');
    if (due == null) {
      return _t('موعد الاستحقاق غير محدد', 'Due date unavailable');
    }
    final date = localizeDigits(
      MaterialLocalizations.of(context).formatMediumDate(due),
    );
    final dueLabel = _t('الاستحقاق', 'Due');
    if (const {'paid', 'verified', 'cancelled'}.contains(row['status'])) {
      return '$dueLabel: $date';
    }
    final days = daysUntilObligation(due, DateTime.now());
    final timing = switch (days) {
      < 0 =>
        AppLocale.instance.isArabic
            ? 'متأخر منذ ${_arabicDayCount(-days)}'
            : '${formatCount(-days)} day${days == -1 ? '' : 's'} overdue',
      0 => _t('مستحق اليوم', 'Due today'),
      1 => _t('مستحق غدًا', 'Due tomorrow'),
      _ =>
        AppLocale.instance.isArabic
            ? 'خلال ${_arabicDayCount(days)}'
            : 'In ${formatCount(days)} days',
    };
    return '$dueLabel: $date · $timing';
  }

  String _arabicDayCount(int days) => switch (days) {
    1 => 'يوم واحد',
    2 => 'يومين',
    >= 3 && <= 10 => '${formatCount(days)} أيام',
    _ => '${formatCount(days)} يومًا',
  };

  String _amountLabel(Map<String, dynamic> row) {
    final confirmed = row['confirmed_amount'];
    final amount = confirmed ?? row['expected_amount'];
    if (amount == null) return _t('المبلغ غير محدد', 'Amount pending');
    final value = num.tryParse('$amount');
    if (value == null) return _t('المبلغ غير محدد', 'Amount pending');
    final label = confirmed == null
        ? _t('تقديري', 'Estimated')
        : _t('مؤكد', 'Confirmed');
    return '${formatAmount(value)} ${_t('ر.س', 'SAR')} · $label';
  }

  Widget _summaryCards() {
    final summary = HrObligationSummary.fromRows(_rows!, DateTime.now());
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _summaryCard(_t('متأخر', 'Overdue'), '${summary.overdue}'),
        _summaryCard(
          _t('خلال 30 يومًا', 'Within 30 days'),
          '${summary.next30} · ${formatAmount(summary.cents30 / 100)} ${_t('ر.س', 'SAR')}',
        ),
        _summaryCard(
          _t('خلال 90 يومًا', 'Within 90 days'),
          '${summary.next90} · ${formatAmount(summary.cents90 / 100)} ${_t('ر.س', 'SAR')}',
        ),
      ],
    );
  }

  Widget _summaryCard(String label, String value) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );
}

class _ObligationDialog extends StatefulWidget {
  const _ObligationDialog({
    required this.repository,
    required this.staff,
    this.current,
    this.renewal = false,
    this.renewalDueDate,
  });
  final HrObligationsRepository repository;
  final List<Map<String, dynamic>> staff;
  final Map<String, dynamic>? current;
  final bool renewal;
  final DateTime? renewalDueDate;
  @override
  State<_ObligationDialog> createState() => _ObligationDialogState();
}

class _ObligationDialogState extends State<_ObligationDialog> {
  final _form = GlobalKey<FormState>();
  late String? _staffId = widget.current?['staff_id'] as String?;
  late String _kind = '${widget.current?['obligation_kind'] ?? 'iqama'}';
  late String _costResponsibility =
      '${widget.current?['cost_responsibility'] ?? 'employer'}';
  late String _status = widget.renewal
      ? 'planned'
      : '${widget.current?['status'] ?? 'planned'}';
  late DateTime _due =
      widget.renewalDueDate ??
      DateTime.tryParse('${widget.current?['due_on'] ?? ''}') ??
      DateTime.now();
  late final _title = TextEditingController(
    text: '${widget.current?['title'] ?? ''}',
  );
  late final _expected = TextEditingController(
    text: widget.renewal ? '' : '${widget.current?['expected_amount'] ?? ''}',
  );
  late final _confirmed = TextEditingController(
    text: widget.renewal ? '' : '${widget.current?['confirmed_amount'] ?? ''}',
  );
  late int _coverageMonths =
      (widget.current?['coverage_months'] as num?)?.toInt() ?? 12;
  late final _paid = TextEditingController(
    text: widget.renewal ? '' : '${widget.current?['paid_amount'] ?? ''}',
  );
  late final _invoice = TextEditingController(
    text: widget.renewal ? '' : '${widget.current?['invoice_reference'] ?? ''}',
  );
  late final _note = TextEditingController(
    text: widget.renewal ? '' : '${widget.current?['note'] ?? ''}',
  );
  late DateTime? _paidOn = DateTime.tryParse(
    '${widget.current?['paid_on'] ?? ''}',
  );
  bool _busy = false;
  @override
  void dispose() {
    for (final c in [_title, _expected, _confirmed, _paid, _invoice, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _staffId == null) return;
    setState(() => _busy = true);
    final paid = _status == 'paid' || _status == 'verified';
    try {
      await widget.repository.save({
        'p_id': widget.renewal ? null : widget.current?['id'],
        'p_staff_id': _staffId,
        'p_kind': _kind,
        'p_title': _title.text.trim(),
        'p_due_on': _due.toIso8601String().substring(0, 10),
        'p_coverage_months': _coverageMonths,
        'p_expected_amount': _number(_expected.text),
        'p_confirmed_amount': _number(_confirmed.text),
        'p_paid_amount': paid ? _number(_paid.text) : null,
        'p_status': _status,
        'p_invoice_reference': _invoice.text.trim(),
        'p_paid_on': paid
            ? (_paidOn ?? DateTime.now()).toIso8601String().substring(0, 10)
            : null,
        'p_document_id': widget.current?['document_id'],
        'p_note': _note.text.trim(),
        'p_cost_responsibility': _costResponsibility,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('تعذر حفظ الالتزام', 'Could not save obligation')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  double? _number(String text) =>
      text.trim().isEmpty ? null : double.tryParse(text.trim());
  String? _amount(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = _number(value);
    return parsed == null ||
            parsed < 0 ||
            !RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value.trim())
        ? _t('أدخل مبلغًا صحيحًا', 'Enter a valid amount')
        : null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_t('التزام موظف', 'Employee obligation')),
    content: SizedBox(
      width: AppDimensions.dialogFormWidth,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _staffId,
                decoration: InputDecoration(
                  labelText: _t('الموظف', 'Employee'),
                ),
                items: widget.staff
                    .map(
                      (s) => DropdownMenuItem(
                        value: '${s['staff_id']}',
                        child: Text('${s['full_name']}'),
                      ),
                    )
                    .toList(),
                onChanged: widget.current == null
                    ? (v) => setState(() => _staffId = v)
                    : null,
                validator: (v) =>
                    v == null ? _t('اختر الموظف', 'Choose an employee') : null,
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _kind,
                decoration: InputDecoration(
                  labelText: _t('نوع الالتزام', 'Type'),
                ),
                items:
                    [
                          'recruitment_fee',
                          'iqama',
                          'work_permit',
                          'employer_delay_fine',
                          'profession_change_fee',
                          'service_transfer_fee',
                          'exit_reentry_fee',
                          'return_ticket',
                          'expat_levy',
                          'medical_insurance',
                          'passport',
                          'health_certificate',
                          'contract',
                          'other',
                        ]
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(_kindLabel(v)),
                          ),
                        )
                        .toList(),
                onChanged: (v) => setState(() {
                  _kind = v!;
                  if (_article40EmployerBorneKinds.contains(_kind)) {
                    _costResponsibility = 'employer';
                  }
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_article40EmployerBorneKinds.contains(_kind))
                _article40EmployerCostNotice()
              else
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _costResponsibility,
                  decoration: InputDecoration(
                    labelText: _t('مسؤولية التكلفة', 'Cost responsibility'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'employer',
                      child: Text(_t('على صاحب العمل', 'Employer cost')),
                    ),
                    DropdownMenuItem(
                      value: 'pending_review',
                      child: Text(_t('قيد المراجعة', 'Under review')),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    _costResponsibility = value ?? 'pending_review';
                  }),
                ),
              if (!_article40EmployerBorneKinds.contains(_kind))
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
                  child: Text(
                    _t(
                      'تحديد المسؤولية هنا للتخطيط فقط، ولا ينشئ خصمًا من راتب العامل.',
                      'This responsibility label is for planning only; it does not create a salary deduction.',
                    ),
                  ),
                ),
              TextFormField(
                controller: _title,
                decoration: InputDecoration(
                  labelText: _t('الوصف', 'Description'),
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? _t('الوصف مطلوب', 'Description required')
                    : null,
              ),
              ListTile(
                title: Text(_t('تاريخ الاستحقاق', 'Due date')),
                subtitle: Text(_due.toIso8601String().substring(0, 10)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _due,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => _due = d);
                },
              ),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _coverageMonths,
                decoration: InputDecoration(
                  labelText: _t('فترة تغطية التكلفة', 'Cost coverage period'),
                ),
                items: <int>{3, 6, 12, 24, 36, 48, 60, _coverageMonths}
                    .map(
                      (months) => DropdownMenuItem(
                        value: months,
                        child: Text('$months ${_t('شهرًا', 'months')}'),
                      ),
                    )
                    .toList(),
                onChanged: (months) =>
                    setState(() => _coverageMonths = months!),
              ),
              if (widget.renewal)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    _t(
                      'دورة جديدة محسوبة من تاريخ السداد السابق (أو الاستحقاق عند غيابه). راجع عرض السعر الحالي وأدخله؛ لن ننسخ رسوم الدورة السابقة.',
                      'A new cycle based on the prior payment date (or due date if missing). Review and enter a current quote; the previous cycle amount is not copied.',
                    ),
                  ),
                ),
              TextFormField(
                controller: _expected,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('المبلغ المتوقع', 'Expected amount'),
                ),
                validator: _amount,
              ),
              TextFormField(
                controller: _confirmed,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('مبلغ الفاتورة', 'Invoice amount'),
                ),
                validator: _amount,
              ),
              TextFormField(
                controller: _invoice,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: _t(
                    'رقم الفاتورة أو المرجع',
                    'Invoice or payment reference',
                  ),
                ),
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _status,
                decoration: InputDecoration(labelText: _t('الحالة', 'Status')),
                items:
                    [
                          'planned',
                          'invoice_pending',
                          'approval_pending',
                          'payment_pending',
                          'paid',
                          if (widget.current?['status'] == 'verified')
                            'verified',
                          'cancelled',
                        ]
                        .map(
                          (v) => DropdownMenuItem(
                            value: v,
                            child: Text(_statusLabel(v)),
                          ),
                        )
                        .toList(),
                onChanged: (v) => setState(() => _status = v!),
              ),
              if (_status == 'paid')
                TextFormField(
                  controller: _paid,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _t('المبلغ المدفوع', 'Paid amount'),
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true)
                      ? _t('المبلغ مطلوب', 'Amount required')
                      : _amount(v),
                ),
              if (_status == 'paid' || _status == 'verified')
                ListTile(
                  title: Text(_t('تاريخ السداد', 'Payment date')),
                  subtitle: Text(
                    (_paidOn ?? DateTime.now()).toIso8601String().substring(
                      0,
                      10,
                    ),
                  ),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _paidOn ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (date != null) setState(() => _paidOn = date);
                  },
                ),
              TextFormField(
                controller: _note,
                maxLength: 1000,
                decoration: InputDecoration(labelText: _t('ملاحظات', 'Notes')),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: Text(_t('إلغاء', 'Cancel')),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_t('حفظ', 'Save')),
      ),
    ],
  );

  Widget _article40EmployerCostNotice() {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: colorScheme.onPrimaryContainer),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              _t(
                'للعامل غير السعودي، تُحمّل المادة 40 صاحب العمل هذه الرسوم عند انطباقها. سجّلها كمصروف على المنشأة، ولا تخصمها من أجر العامل.',
                'For non-Saudi workers, Article 40 assigns these applicable fees to the employer. Record them as an establishment cost; do not deduct them from the worker’s wage.',
              ),
              style: TextStyle(color: colorScheme.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
