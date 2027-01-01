import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_housing_repository.dart';

String _t(String ar, String en) => AppLocale.instance.isArabic ? ar : en;
String _day(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String _displayDate(BuildContext context, Object? raw) {
  final date = DateTime.tryParse('$raw');
  return date == null
      ? _t('غير محدد', 'Not set')
      : localizeDigits(
          MaterialLocalizations.of(context).formatMediumDate(date),
        );
}

String _rent(Object? value) {
  final n = num.tryParse('$value');
  return n == null ? '—' : '${formatAmount(n)} ${_t('ر.س', 'SAR')}';
}

List<Map<String, dynamic>> _rows(Object? raw) => raw is List
    ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
    : const [];

class HrHousingPage extends StatefulWidget {
  const HrHousingPage({super.key, required this.canManage, this.repository});
  final bool canManage;
  final HrHousingRepository? repository;
  @override
  State<HrHousingPage> createState() => _HrHousingPageState();
}

class _HrHousingPageState extends State<HrHousingPage> {
  late final HrHousingRepository _repository =
      widget.repository ?? SupabaseHrHousingRepository();
  List<Map<String, dynamic>>? _sites;
  bool _loading = false;
  String? _error;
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
      final sites = await _repository.load();
      if (mounted) setState(() => _sites = sites);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _t('تعذر تحميل السكن', 'Could not load housing'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _site([Map<String, dynamic>? current]) async {
    try {
      final branches = await _repository.branches();
      if (!mounted) return;
      final changed = await showDialog<bool>(
        context: context,
        builder: (_) => _SiteDialog(
          repository: _repository,
          branches: branches,
          current: current,
        ),
      );
      if (changed == true) await _load();
    } catch (_) {
      _message(_t('تعذر تحميل الفروع', 'Could not load branches'));
    }
  }

  Future<void> _assign(Map<String, dynamic> site) async {
    try {
      final staff = await _repository.staff();
      if (!mounted) return;
      final changed = await showDialog<bool>(
        context: context,
        builder: (_) =>
            _AssignDialog(repository: _repository, site: site, staff: staff),
      );
      if (changed == true) await _load();
    } catch (_) {
      _message(_t('تعذر تحميل الموظفين', 'Could not load employees'));
    }
  }

  Future<void> _end(Map<String, dynamic> occupancy) async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate:
          DateTime.tryParse('${occupancy['starts_on']}') ?? DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null) return;
    try {
      await _repository.end('${occupancy['id']}', date);
      await _load();
    } catch (_) {
      _message(_t('تعذر إنهاء التسكين', 'Could not end occupancy'));
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => AdminPageFrame(
    child: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AdminPageHeader(
            title: _t('سكن الموظفين', 'Employee housing'),
            subtitle: _t(
              'العقارات والإيجارات ونصيب العامل من السكن',
              'Sites, rent and staff occupancy',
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
                  onPressed: _loading ? null : () => _site(),
                  icon: const Icon(Icons.add),
                  label: Text(_t('إضافة سكن', 'Add housing')),
                ),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
        if (_loading && _sites == null)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: AdminLoadingView(),
          )
        else if (_error != null && _sites == null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AdminFailureView(message: _error!, onRetry: _load),
          )
        else if (_sites?.isEmpty ?? true)
          SliverToBoxAdapter(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .5,
              child: AdminEmptyState(
                icon: AppIcons.home01,
                message: _t(
                  'لا توجد عقارات مسجلة',
                  'No housing sites recorded',
                ),
              ),
            ),
          )
        else
          SliverList.separated(
            itemCount: _sites!.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final site = _sites![index];
              final occupants = _rows(site['occupants']);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${site['name']}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${_t('الإيجار الشهري', 'Monthly rent')} ${_rent(site['monthly_rent'])}',
                      ),
                      Text(
                        '${_t('موعد السداد', 'Rent due')}: ${_t('يوم', 'Day')} ${formatCount((site['rent_due_day'] as num?)?.toInt() ?? 1)} ${_t('من كل شهر', 'of each month')}',
                      ),
                      Text(
                        '${_t('انتهاء عقد الإيجار', 'Lease ends')}: ${site['lease_ends_on'] == null ? _t('مفتوح', 'Open-ended') : _displayDate(context, site['lease_ends_on'])}',
                      ),
                      Text(
                        '${_t('الإشغال', 'Occupancy')} ${occupants.length}/${site['capacity']}',
                      ),
                      if (widget.canManage)
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            TextButton(
                              onPressed: () => _site(site),
                              child: Text(_t('تعديل السكن', 'Edit housing')),
                            ),
                            TextButton(
                              onPressed: () => _assign(site),
                              child: Text(_t('تسكين موظف', 'Assign employee')),
                            ),
                          ],
                        ),
                      for (final occupant in occupants)
                        ListTile(
                          title: Text('${occupant['full_name']}'),
                          subtitle: Text(
                            '${_t('بداية التسكين', 'Occupancy started')}: ${_displayDate(context, occupant['starts_on'])}',
                          ),
                          trailing: widget.canManage
                              ? IconButton(
                                  onPressed: () => _end(occupant),
                                  tooltip: _t('إنهاء التسكين', 'End occupancy'),
                                  icon: const Icon(Icons.logout),
                                )
                              : null,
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
}

class _SiteDialog extends StatefulWidget {
  const _SiteDialog({
    required this.repository,
    required this.branches,
    this.current,
  });
  final HrHousingRepository repository;
  final List<Map<String, dynamic>> branches;
  final Map<String, dynamic>? current;
  @override
  State<_SiteDialog> createState() => _SiteDialogState();
}

class _SiteDialogState extends State<_SiteDialog> {
  final _form = GlobalKey<FormState>();
  late String? _branch = '${widget.current?['branch_id'] ?? ''}'.isEmpty
      ? null
      : '${widget.current?['branch_id']}';
  late final _name = TextEditingController(
    text: '${widget.current?['name'] ?? ''}',
  );
  late final _address = TextEditingController(
    text: '${widget.current?['address'] ?? ''}',
  );
  late final _rent = TextEditingController(
    text: '${widget.current?['monthly_rent'] ?? ''}',
  );
  late final _capacity = TextEditingController(
    text: '${widget.current?['capacity'] ?? ''}',
  );
  late int _dueDay = (widget.current?['rent_due_day'] as num?)?.toInt() ?? 1;
  late DateTime _start =
      DateTime.tryParse('${widget.current?['lease_starts_on'] ?? ''}') ??
      DateTime.now();
  late DateTime? _end = DateTime.tryParse(
    '${widget.current?['lease_ends_on'] ?? ''}',
  );
  bool _busy = false;
  @override
  void dispose() {
    for (final c in [_name, _address, _rent, _capacity]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await widget.repository.saveSite({
        'p_id': widget.current?['id'],
        'p_branch_id': _branch,
        'p_name': _name.text.trim(),
        'p_address': _address.text.trim(),
        'p_monthly_rent': num.parse(_rent.text.trim()),
        'p_rent_due_day': _dueDay,
        'p_lease_starts_on': _day(_start),
        'p_lease_ends_on': _end == null ? null : _day(_end!),
        'p_capacity': int.parse(_capacity.text.trim()),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('تعذر حفظ السكن', 'Could not save housing')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_t('بيانات السكن', 'Housing details')),
    content: SizedBox(
      width: AppDimensions.dialogFormWidth,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _branch,
                decoration: InputDecoration(labelText: _t('الفرع', 'Branch')),
                items: widget.branches
                    .map(
                      (b) => DropdownMenuItem(
                        value: '${b['branch_id']}',
                        child: Text(
                          '${AppLocale.instance.isArabic ? b['name_ar'] : b['name_en']}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _branch = v),
                validator: (v) =>
                    v == null ? _t('اختر الفرع', 'Choose branch') : null,
              ),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: _t('اسم السكن', 'Housing name'),
                ),
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? _t('الاسم مطلوب', 'Name required')
                    : null,
              ),
              TextFormField(
                controller: _address,
                decoration: InputDecoration(
                  labelText: _t('العنوان', 'Address'),
                ),
              ),
              TextFormField(
                controller: _rent,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('الإيجار الشهري', 'Monthly rent'),
                ),
                validator: (v) =>
                    RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(v?.trim() ?? '')
                    ? null
                    : _t('أدخل مبلغًا صحيحًا', 'Enter a valid amount'),
              ),
              TextFormField(
                controller: _capacity,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('الطاقة الاستيعابية', 'Capacity'),
                ),
                validator: (v) => (int.tryParse(v?.trim() ?? '') ?? 0) > 0
                    ? null
                    : _t('أدخل عددًا صحيحًا', 'Enter a valid count'),
              ),
              DropdownButtonFormField<int>(
                initialValue: _dueDay,
                decoration: InputDecoration(
                  labelText: _t('يوم استحقاق الإيجار', 'Rent due day'),
                ),
                items: [
                  for (var day = 1; day <= 28; day++)
                    DropdownMenuItem(value: day, child: Text('$day')),
                ],
                onChanged: (v) => setState(() => _dueDay = v!),
              ),
              ListTile(
                title: Text(_t('بداية العقد', 'Lease starts')),
                subtitle: Text(_day(_start)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _start,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => _start = d);
                },
              ),
              ListTile(
                title: Text(_t('نهاية العقد', 'Lease ends')),
                subtitle: Text(
                  _end == null ? _t('غير محددة', 'Open ended') : _day(_end!),
                ),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _end ?? _start,
                    firstDate: _start,
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => _end = d);
                },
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
}

class _AssignDialog extends StatefulWidget {
  const _AssignDialog({
    required this.repository,
    required this.site,
    required this.staff,
  });
  final HrHousingRepository repository;
  final Map<String, dynamic> site;
  final List<Map<String, dynamic>> staff;
  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<_AssignDialog> {
  String? _staff;
  DateTime _start = DateTime.now();
  bool _busy = false;
  Future<void> _save() async {
    if (_staff == null) return;
    setState(() => _busy = true);
    try {
      await widget.repository.assign({
        'p_site_id': widget.site['id'],
        'p_staff_id': _staff,
        'p_starts_on': _day(_start),
        'p_ends_on': null,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t('تعذر تسكين الموظف', 'Could not assign employee')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_t('تسكين موظف', 'Assign employee')),
    content: SizedBox(
      width: AppDimensions.dialogFormWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _staff,
            decoration: InputDecoration(labelText: _t('الموظف', 'Employee')),
            items: widget.staff
                .where((s) => s['branch_id'] == widget.site['branch_id'])
                .map(
                  (s) => DropdownMenuItem(
                    value: '${s['staff_id']}',
                    child: Text('${s['full_name']}'),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() => _staff = v),
          ),
          ListTile(
            title: Text(_t('تاريخ بداية السكن', 'Occupancy starts')),
            subtitle: Text(_day(_start)),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _start,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (d != null) setState(() => _start = d);
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: Text(_t('إلغاء', 'Cancel')),
      ),
      FilledButton(
        onPressed: _busy || _staff == null ? null : _save,
        child: Text(_t('حفظ', 'Save')),
      ),
    ],
  );
}
