import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_cost_repository.dart';

String _t(String ar, String en) => AppLocale.instance.isArabic ? ar : en;

class HrCostPage extends StatefulWidget {
  const HrCostPage({super.key, this.repository});
  final HrCostRepository? repository;
  @override
  State<HrCostPage> createState() => _HrCostPageState();
}

class _HrCostPageState extends State<HrCostPage> {
  late final HrCostRepository _repository =
      widget.repository ?? SupabaseHrCostRepository();
  List<Map<String, dynamic>>? _rows;
  bool _busy = false;
  String? _error;
  DateTime _asOf = DateTime.now();
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await _repository.load(_asOf);
      if (mounted) setState(() => _rows = rows);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _t(
            'تعذر تحميل تكلفة الموظفين',
            'Could not load employee costs',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _asOf,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    setState(() => _asOf = date);
    await _load();
  }

  String _money(Object? raw, {String currency = 'SAR'}) {
    final value = num.tryParse('$raw');
    if (value == null) return '—';
    final displayCurrency = currency.toUpperCase() == 'SAR'
        ? _t('ر.س', 'SAR')
        : currency.toUpperCase();
    return '${formatAmount(value)} $displayCurrency';
  }

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    child: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AdminPageHeader(
            title: _t('تكلفة الموظفين', 'Employee costs'),
            subtitle: _t(
              'تقدير للتخطيط يجمع الراتب والسكن وإهلاك العهدة المسندة ومخصص التجديدات. يظهر الراتب بعملته المسجلة، ويُحسب الإجمالي بالريال فقط. ليس مسيرًا أو قيدًا محاسبيًا.',
              'Planning estimate of salary, housing, assigned asset depreciation and upcoming renewals. Salaries keep their recorded currency; combined totals are available only in SAR. It is not a payslip or accounting entry.',
            ),
            subtitleColor: Theme.of(context).brightness == Brightness.dark
                ? AppColor.darkTextSecondary
                : AppColor.greyColor,
            actions: [
              Tooltip(
                message: _t('اختيار تاريخ التكلفة', 'Choose cost date'),
                child: TextButton.icon(
                  onPressed: _busy ? null : _chooseDate,
                  style: TextButton.styleFrom(
                    foregroundColor:
                        Theme.of(context).brightness == Brightness.dark
                        ? AppColor.darkText
                        : AppColor.primaryColor,
                  ),
                  icon: const Icon(Icons.calendar_today),
                  label: Text(_asOf.toIso8601String().substring(0, 10)),
                ),
              ),
              IconButton(
                onPressed: _busy ? null : _load,
                tooltip: _t('تحديث', 'Refresh'),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
        if (_busy && _rows == null)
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
                icon: AppIcons.money01,
                message: _t(
                  'لا توجد بيانات تكلفة متاحة',
                  'No cost data available',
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
              final complete = row['complete'] == true;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row['staff_name']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (!complete)
                        Text(
                          _t(
                            'الراتب غير مكتمل أو العملة ليست الريال السعودي',
                            'Salary is missing or currency is not SAR',
                          ),
                        ),
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.sm,
                        children: [
                          _line(
                            _t('الراتب الأساسي', 'Basic salary'),
                            _money(
                              row['basic_salary'],
                              currency: '${row['currency_code'] ?? 'SAR'}',
                            ),
                          ),
                          _line(
                            _t('البدلات', 'Allowances'),
                            _money(
                              row['allowances'],
                              currency: '${row['currency_code'] ?? 'SAR'}',
                            ),
                          ),
                          _line(
                            _t('حصة إيجار السكن', 'Housing rent share'),
                            _money(row['housing_rent_share']),
                          ),
                          _line(
                            _t('إهلاك العهدة المسندة', 'Assigned asset depreciation'),
                            _money(row['asset_monthly_depreciation']),
                          ),
                          _line(
                            _t('مخصص التجديدات', 'Renewal reserve'),
                            _money(row['upcoming_renewals_monthly_reserve']),
                          ),
                          _line(
                            _t(
                              'إجمالي التخطيط الشهري',
                              'Monthly planning total',
                            ),
                            _money(row['monthly_planning_total']),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
  Widget _line(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Text(value, style: Theme.of(context).textTheme.titleSmall),
    ],
  );
}
