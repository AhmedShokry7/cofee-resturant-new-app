import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_employee_operations_repository.dart';

String _opsText(String ar, String en) => AppLocale.instance.isArabic ? ar : en;
List<Map<String, dynamic>> _opsRows(Object? raw) => raw is List
    ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
    : const [];

class HrEmployeeOperationsPanel extends StatefulWidget {
  const HrEmployeeOperationsPanel({
    super.key,
    required this.staffId,
    required this.branches,
    required this.canManage,
    required this.canApproveContracts,
    this.repository,
  });
  final String staffId;
  final List<Map<String, dynamic>> branches;
  final bool canManage;
  final bool canApproveContracts;
  final HrEmployeeOperationsRepository? repository;

  @override
  State<HrEmployeeOperationsPanel> createState() =>
      _HrEmployeeOperationsPanelState();
}

class _HrEmployeeOperationsPanelState extends State<HrEmployeeOperationsPanel> {
  late final HrEmployeeOperationsRepository _repo =
      widget.repository ?? SupabaseHrEmployeeOperationsRepository();
  Map<String, dynamic> _data = {};
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> get _contracts => _opsRows(_data['contracts']);
  List<Map<String, dynamic>> get _assets => _opsRows(_data['assets']);
  List<Map<String, dynamic>> get _documents => _opsRows(_data['documents']);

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
      final data = await _repo.load(widget.staffId);
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _opsText(
            'تعذر تحميل العقود والعهد',
            'Could not load contracts and assets',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String ar, String en) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_opsText(ar, en))));

  Future<void> _newContract() async {
    if (widget.branches.isEmpty) {
      _toast(
        'لا يوجد فرع تعاقدي للموظف',
        'The employee has no contract branch',
      );
      return;
    }
    final number = TextEditingController(),
        starts = TextEditingController(
          text: DateTime.now().toIso8601String().substring(0, 10),
        ),
        ends = TextEditingController(),
        terms = TextEditingController();
    var branch = widget.branches.first;
    var type = 'fixed_term';
    String? documentId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(_opsText('إنشاء مسودة عقد', 'Create contract draft')),
          content: SizedBox(
            width: AppDimensions.dialogPickerWidth,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<Map<String, dynamic>>(
                    initialValue: branch,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: _opsText('فرع العقد', 'Contract branch'),
                    ),
                    items: widget.branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b,
                            child: Text(
                              '${b[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => refresh(() => branch = v ?? branch),
                  ),
                  TextField(
                    controller: number,
                    decoration: InputDecoration(
                      labelText: _opsText('رقم العقد', 'Contract number'),
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: InputDecoration(
                      labelText: _opsText('نوع العقد', 'Contract type'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'fixed_term',
                        child: Text(_opsText('محدد المدة', 'Fixed term')),
                      ),
                      DropdownMenuItem(
                        value: 'indefinite',
                        child: Text(_opsText('غير محدد المدة', 'Indefinite')),
                      ),
                      DropdownMenuItem(
                        value: 'part_time',
                        child: Text(_opsText('دوام جزئي', 'Part time')),
                      ),
                      DropdownMenuItem(
                        value: 'seasonal',
                        child: Text(_opsText('موسمي', 'Seasonal')),
                      ),
                    ],
                    onChanged: (v) => type = v ?? type,
                  ),
                  TextField(
                    controller: starts,
                    decoration: InputDecoration(
                      labelText: _opsText(
                        'يبدأ YYYY-MM-DD',
                        'Starts YYYY-MM-DD',
                      ),
                    ),
                  ),
                  TextField(
                    controller: ends,
                    decoration: InputDecoration(
                      labelText: _opsText(
                        'ينتهي YYYY-MM-DD (اختياري)',
                        'Ends YYYY-MM-DD (optional)',
                      ),
                    ),
                  ),
                  TextField(
                    controller: terms,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: _opsText('ملخص الشروط', 'Terms summary'),
                    ),
                  ),
                  DropdownButtonFormField<String?>(
                    initialValue: null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: _opsText(
                        'مستند العقد (اختياري)',
                        'Contract document (optional)',
                      ),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(_opsText('بدون مستند', 'No document')),
                      ),
                      ..._documents.map(
                        (d) => DropdownMenuItem(
                          value: '${d['id']}',
                          child: Text('${d['title']}'),
                        ),
                      ),
                    ],
                    onChanged: (value) => documentId = value,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(_opsText('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                c,
                number.text.trim().isNotEmpty &&
                    DateTime.tryParse(starts.text) != null &&
                    (ends.text.isEmpty || DateTime.tryParse(ends.text) != null),
              ),
              child: Text(_opsText('حفظ المسودة', 'Save draft')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _repo.createContract({
        'p_staff_id': widget.staffId,
        'p_branch_id': branch['id'],
        'p_contract_number': number.text.trim(),
        'p_contract_type': type,
        'p_starts_on': starts.text,
        'p_ends_on': ends.text.isEmpty ? null : ends.text,
        'p_probation_ends_on': null,
        'p_document_id': documentId,
        'p_terms_summary': terms.text.trim(),
      });
      await _load();
    } catch (_) {
      _toast(
        'تعذر حفظ العقد. تحقق من الرقم والتواريخ.',
        'Could not save contract. Check the number and dates.',
      );
    }
  }

  Future<void> _decide(Map<String, dynamic> contract, String decision) async {
    try {
      await _repo.decideContract('${contract['id']}', decision, '');
      await _load();
    } catch (_) {
      _toast(
        'تعذر اعتماد العقد أو رفضه',
        'Could not approve or reject contract',
      );
    }
  }

  Future<void> _newAsset() async {
    if (widget.branches.isEmpty) {
      _toast('لا يوجد فرع متاح', 'No branch available');
      return;
    }
    final tag = TextEditingController(),
        name = TextEditingController(),
        category = TextEditingController(),
        cost = TextEditingController(text: '0');
    final branch = widget.branches.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(_opsText('تسجيل عهدة', 'Register asset')),
        content: SizedBox(
          width: AppDimensions.dialogFormWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${branch[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
              ),
              TextField(
                controller: tag,
                decoration: InputDecoration(
                  labelText: _opsText('الرقم/الرمز', 'Asset tag'),
                ),
              ),
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: _opsText('اسم العهدة', 'Asset name'),
                ),
              ),
              TextField(
                controller: category,
                decoration: InputDecoration(
                  labelText: _opsText('الفئة', 'Category'),
                ),
              ),
              TextField(
                controller: cost,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _opsText('تكلفة الشراء ر.س', 'Purchase cost SAR'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(_opsText('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              c,
              tag.text.trim().isNotEmpty &&
                  name.text.trim().isNotEmpty &&
                  category.text.trim().isNotEmpty &&
                  (double.tryParse(cost.text) ?? -1) >= 0,
            ),
            child: Text(_opsText('تسجيل', 'Register')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.saveAsset({
        'p_id': null,
        'p_branch_id': branch['id'],
        'p_asset_tag': tag.text.trim(),
        'p_asset_name': name.text.trim(),
        'p_asset_category': category.text.trim(),
        'p_acquired_on': null,
        'p_purchase_cost': double.parse(cost.text),
        'p_useful_life_months': null,
        'p_status': 'available',
      });
      await _load();
    } catch (_) {
      _toast('تعذر تسجيل العهدة', 'Could not register asset');
    }
  }

  Future<void> _assign(Map<String, dynamic> asset) async {
    final branchId = '${asset['branch_id']}';
    try {
      await _repo.assignAsset({
        'p_asset_id': asset['id'],
        'p_staff_id': widget.staffId,
        'p_branch_id': branchId,
        'p_starts_on': DateTime.now().toIso8601String().substring(0, 10),
        'p_condition_note': '',
      });
      await _load();
    } catch (_) {
      _toast('تعذر تسليم العهدة', 'Could not assign asset');
    }
  }

  Future<void> _return(Map<String, dynamic> asset) async {
    try {
      await _repo.returnAsset('${asset['assignment_id']}', DateTime.now(), '');
      await _load();
    } catch (_) {
      _toast('تعذر استلام العهدة', 'Could not record asset return');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return AdminFailureView(message: _error, onRetry: _load);
    }
    final available = _assets
        .where((a) => a['status'] == 'available' && a['assignment_id'] == null)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _opsText('العقود', 'Contracts'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (widget.canManage)
              FilledButton.icon(
                onPressed: _newContract,
                icon: const Icon(Icons.add),
                label: Text(_opsText('عقد جديد', 'New contract')),
              ),
          ],
        ),
        if (_contracts.isEmpty)
          AdminEmptyState(
            message: _opsText('لا توجد عقود مسجلة', 'No contracts recorded'),
            hint: _opsText(
              'أنشئ مسودة عقد مؤرخة واربط مستندها عند رفعه.',
              'Create an effective-dated draft and attach its document after upload.',
            ),
            icon: Icons.description_outlined,
          ),
        ..._contracts.map(
          (c) => Card(
            child: ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text('${c['contract_number']} · ${c['contract_type']}'),
              subtitle: Text(
                '${c['starts_on']} – ${c['ends_on'] ?? _opsText('مستمر', 'Open ended')} · ${c['status']}\n${c['terms_summary'] ?? ''}',
              ),
              isThreeLine: true,
              trailing:
                  widget.canApproveContracts &&
                      ['draft', 'pending_approval'].contains(c['status'])
                  ? Wrap(
                      children: [
                        IconButton(
                          tooltip: _opsText('اعتماد', 'Approve'),
                          onPressed: () => _decide(c, 'approved'),
                          icon: const Icon(Icons.check_circle_outline),
                        ),
                        IconButton(
                          tooltip: _opsText('رفض', 'Reject'),
                          onPressed: () => _decide(c, 'rejected'),
                          icon: const Icon(Icons.cancel_outlined),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                _opsText('العهد والأصول', 'Assets and custody'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (widget.canManage)
              OutlinedButton.icon(
                onPressed: _newAsset,
                icon: const Icon(Icons.add),
                label: Text(_opsText('تسجيل أصل', 'Register asset')),
              ),
          ],
        ),
        if (available.isEmpty && _assets.isEmpty)
          AdminEmptyState(
            message: _opsText(
              'لا توجد عهد مرتبطة بالموظف',
              'No employee assets',
            ),
            hint: _opsText(
              'سجّل أصلاً ثم سلّمه من الفرع.',
              'Register an asset and assign it from its branch.',
            ),
            icon: Icons.inventory_2_outlined,
          ),
        ..._assets.map(
          (a) => Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text('${a['asset_tag']} · ${a['asset_name']}'),
              subtitle: Text(
                '${a['asset_category']} · ${a['status']} · ${a['purchase_cost']} ${_opsText('ر.س', 'SAR')}',
              ),
              trailing: widget.canManage && a['assignment_status'] == 'assigned'
                  ? TextButton(
                      onPressed: () => _return(a),
                      child: Text(_opsText('تسجيل الإرجاع', 'Record return')),
                    )
                  : widget.canManage && a['status'] == 'available'
                  ? TextButton(
                      onPressed: () => _assign(a),
                      child: Text(
                        _opsText('تسليم للموظف', 'Assign to employee'),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
