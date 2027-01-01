import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_talent_repository.dart';

String _t(String ar, String en) => AppLocale.instance.isArabic ? ar : en;
List<Map<String, dynamic>> _rows(Object? raw) => raw is List
    ? raw.whereType<Map>().map(Map<String, dynamic>.from).toList()
    : const [];

const _stages = <String>['applied', 'screening', 'interview', 'offer', 'hired'];
String _stageLabel(String stage) => switch (stage) {
  'applied' => _t('جديد', 'New'),
  'screening' => _t('فرز', 'Screening'),
  'interview' => _t('مقابلة', 'Interview'),
  'offer' => _t('عرض وظيفي', 'Offer'),
  'hired' => _t('تم التعيين', 'Hired'),
  'rejected' => _t('مرفوض', 'Rejected'),
  'withdrawn' => _t('منسحب', 'Withdrawn'),
  _ => stage,
};

class HrTalentPage extends StatefulWidget {
  const HrTalentPage({
    super.key,
    required this.canReadRecruitment,
    required this.canManageRecruitment,
    required this.canApproveRecruitment,
    required this.canReadOnboarding,
    required this.canManageOnboarding,
    this.canReadOrganization = false,
    this.canManageOrganization = false,
    this.repository,
  });
  final bool canReadRecruitment;
  final bool canManageRecruitment;
  final bool canApproveRecruitment;
  final bool canReadOnboarding;
  final bool canManageOnboarding;
  final bool canReadOrganization;
  final bool canManageOrganization;
  final HrTalentRepository? repository;
  @override
  State<HrTalentPage> createState() => _HrTalentPageState();
}

class _HrTalentPageState extends State<HrTalentPage>
    with SingleTickerProviderStateMixin {
  late final HrTalentRepository _repo =
      widget.repository ?? SupabaseHrTalentRepository();
  late final TabController _tabs;
  Map<String, dynamic> _data = {};
  Map<String, dynamic> _organization = {};
  String? _branchId;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> get _branches => _rows(_data['branches']);
  List<Map<String, dynamic>> get _requisitions => _rows(_data['requisitions']);
  List<Map<String, dynamic>> get _candidates => _rows(_data['candidates']);
  List<Map<String, dynamic>> get _tasks => _rows(_data['onboarding_tasks']);
  List<Map<String, dynamic>> get _employees => _rows(_data['employees']);
  List<Map<String, dynamic>> get _units => _rows(_organization['units']);
  List<Map<String, dynamic>> get _positions =>
      _rows(_organization['positions']);
  List<Map<String, dynamic>> get _assignments =>
      _rows(_organization['assignments']);
  List<Map<String, dynamic>> get _orgEmployees =>
      _rows(_organization['employees']);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: [
        widget.canReadRecruitment,
        widget.canReadOnboarding,
        widget.canReadOrganization || widget.canManageOrganization,
      ].where((v) => v).length,
      vsync: this,
    );
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final next = await _repo.load(branchId: _branchId);
      final organization =
          widget.canReadOrganization || widget.canManageOrganization
          ? await _repo.loadOrganization(branchId: _branchId)
          : <String, dynamic>{};
      if (mounted) setState(() => _data = next);
      if (mounted) setState(() => _organization = organization);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _t(
            'تعذر تحميل بيانات التوظيف',
            'Could not load people workspace',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String ar, String en) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_t(ar, en))));
  }

  Future<void> _requisitionDialog() async {
    final branches = _branches;
    if (branches.isEmpty) {
      _message('لا توجد فروع متاحة', 'No available branches');
      return;
    }
    final title = TextEditingController();
    final department = TextEditingController();
    final openings = TextEditingController(text: '1');
    var branch = _branchId ?? '${branches.first['id']}';
    var type = 'full_time';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(_t('طلب توظيف جديد', 'New job requisition')),
          content: SizedBox(
            width: AppDimensions.dialogStaffEditorWidth,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: branch,
                    decoration: InputDecoration(
                      labelText: _t('الفرع', 'Branch'),
                    ),
                    items: branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: '${b['id']}',
                            child: Text(
                              '${b[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDialog(() => branch = v ?? branch),
                  ),
                  TextField(
                    controller: title,
                    decoration: InputDecoration(
                      labelText: _t('المسمى الوظيفي', 'Job title'),
                    ),
                  ),
                  TextField(
                    controller: department,
                    decoration: InputDecoration(
                      labelText: _t('القسم', 'Department'),
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: InputDecoration(
                      labelText: _t('نوع التوظيف', 'Employment type'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'full_time',
                        child: Text(_t('دوام كامل', 'Full time')),
                      ),
                      DropdownMenuItem(
                        value: 'part_time',
                        child: Text(_t('دوام جزئي', 'Part time')),
                      ),
                      DropdownMenuItem(
                        value: 'contract',
                        child: Text(_t('عقد محدد', 'Fixed term')),
                      ),
                    ],
                    onChanged: (v) => type = v ?? type,
                  ),
                  TextField(
                    controller: openings,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _t('عدد الشواغر', 'Openings'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (title.text.trim().isEmpty ||
                    (int.tryParse(openings.text) ?? 0) < 1) {
                  return;
                }
                Navigator.pop(context, true);
              },
              child: Text(_t('حفظ كمسودة', 'Save draft')),
            ),
          ],
        ),
      ),
    );
    if (saved != true) {
      return;
    }
    try {
      await _repo.saveRequisition({
        'p_id': null,
        'p_branch_id': branch,
        'p_title': title.text.trim(),
        'p_department': department.text.trim(),
        'p_employment_type': type,
        'p_openings': int.parse(openings.text),
        'p_target_start_on': null,
        'p_description': '',
      });
      await _load();
    } catch (_) {
      _message('تعذر حفظ طلب التوظيف', 'Could not save requisition');
    }
  }

  Future<void> _candidateDialog(Map<String, dynamic> req) async {
    final name = TextEditingController(),
        email = TextEditingController(),
        phone = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('إضافة مرشح', 'Add candidate')),
        content: SizedBox(
          width: AppDimensions.dialogFormWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${req['title']}'),
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: _t('اسم المرشح', 'Candidate name'),
                ),
              ),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: _t('البريد الإلكتروني', 'Email'),
                ),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: _t('الهاتف', 'Phone')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, name.text.trim().isNotEmpty),
            child: Text(_t('إضافة', 'Add')),
          ),
        ],
      ),
    );
    if (saved != true) {
      return;
    }
    try {
      await _repo.addCandidate({
        'p_requisition_id': req['id'],
        'p_full_name': name.text.trim(),
        'p_email': email.text.trim(),
        'p_phone': phone.text.trim(),
        'p_source': 'admin',
      });
      await _load();
    } catch (_) {
      _message('تعذر إضافة المرشح', 'Could not add candidate');
    }
  }

  Future<void> _advance(Map<String, dynamic> candidate) async {
    final current = '${candidate['stage']}';
    final next = _stages.indexOf(current) + 1;
    if (next <= 0 || next >= _stages.length) return;
    final staff = _employees
        .where((e) => '${e['branch_id']}' == '${candidate['branch_id']}')
        .toList();
    String? selectedStaff;
    if (_stages[next] == 'hired') {
      if (staff.isEmpty) {
        _message(
          'أضف الموظف أولاً من ملف الموظف ثم اربط التعيين',
          'Create the employee record first, then link the hire',
        );
        return;
      }
      selectedStaff = '${staff.first['id']}';
    }
    try {
      await _repo.moveCandidate({
        'p_id': candidate['id'],
        'p_expected_stage': current,
        'p_next_stage': _stages[next],
        'p_note': '',
        'p_hired_staff_id': selectedStaff,
      });
      await _load();
    } catch (_) {
      _message('تعذر تحديث مرحلة المرشح', 'Could not update candidate stage');
    }
  }

  Future<void> _taskDialog() async {
    if (_employees.isEmpty) {
      _message(
        'لا يوجد موظفون ضمن نطاقك',
        'No employees in your authorized scope',
      );
      return;
    }
    final title = TextEditingController();
    var employee = _employees.first;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(_t('مهمة تجهيز موظف', 'Employee onboarding task')),
          content: SizedBox(
            width: AppDimensions.dialogPickerWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: employee,
                  decoration: InputDecoration(
                    labelText: _t('الموظف', 'Employee'),
                  ),
                  items: _employees
                      .map(
                        (e) => DropdownMenuItem(
                          value: e,
                          child: Text('${e['full_name']}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDialog(() => employee = v ?? employee),
                ),
                TextField(
                  controller: title,
                  decoration: InputDecoration(
                    labelText: _t('المهمة المطلوبة', 'Task'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, title.text.trim().isNotEmpty),
              child: Text(_t('إضافة', 'Add task')),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await _repo.saveOnboardingTask({
        'p_id': null,
        'p_staff_id': employee['id'],
        'p_branch_id': employee['branch_id'],
        'p_title': title.text.trim(),
        'p_category': 'general',
        'p_due_on': null,
        'p_status': 'pending',
        'p_assigned_to': null,
        'p_note': '',
      });
      await _load();
    } catch (_) {
      _message('تعذر إنشاء المهمة', 'Could not create task');
    }
  }

  Future<void> _saveUnit() async {
    if (_branches.isEmpty) return;
    final code = TextEditingController(),
        ar = TextEditingController(),
        en = TextEditingController();
    var branch = _branchId ?? '${_branches.first['id']}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(_t('وحدة تنظيمية جديدة', 'New organization unit')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: branch,
                isExpanded: true,
                decoration: InputDecoration(labelText: _t('الفرع', 'Branch')),
                items: _branches
                    .map(
                      (b) => DropdownMenuItem(
                        value: '${b['id']}',
                        child: Text(
                          '${b[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => refresh(() => branch = value ?? branch),
              ),
              TextField(
                controller: code,
                decoration: InputDecoration(labelText: _t('الرمز', 'Code')),
              ),
              TextField(
                controller: ar,
                decoration: const InputDecoration(labelText: 'الاسم بالعربية'),
              ),
              TextField(
                controller: en,
                decoration: const InputDecoration(labelText: 'Name in English'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                c,
                code.text.isNotEmpty &&
                    ar.text.isNotEmpty &&
                    en.text.isNotEmpty,
              ),
              child: Text(_t('حفظ', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _repo.saveOrganizationUnit({
        'p_id': null,
        'p_branch_id': branch,
        'p_parent_unit_id': null,
        'p_code': code.text,
        'p_name_ar': ar.text,
        'p_name_en': en.text,
        'p_status': 'active',
      });
      await _load();
    } catch (_) {
      _message('تعذر حفظ الوحدة', 'Could not save unit');
    }
  }

  Future<void> _savePosition() async {
    if (_units.isEmpty) {
      _message('أضف وحدة أولاً', 'Create a unit first');
      return;
    }
    final ar = TextEditingController(),
        en = TextEditingController(),
        count = TextEditingController(text: '1');
    var unit = _units.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(_t('منصب جديد', 'New position')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Map<String, dynamic>>(
                initialValue: unit,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _t('الوحدة التنظيمية', 'Organization unit'),
                ),
                items: _units
                    .map(
                      (u) => DropdownMenuItem(
                        value: u,
                        child: Text(
                          '${u[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => refresh(() => unit = value ?? unit),
              ),
              TextField(
                controller: ar,
                decoration: const InputDecoration(labelText: 'المسمى بالعربية'),
              ),
              TextField(
                controller: en,
                decoration: const InputDecoration(
                  labelText: 'Title in English',
                ),
              ),
              TextField(
                controller: count,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('العدد المخطط', 'Planned headcount'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                c,
                ar.text.isNotEmpty &&
                    en.text.isNotEmpty &&
                    (int.tryParse(count.text) ?? 0) > 0,
              ),
              child: Text(_t('حفظ', 'Save')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _repo.saveOrganizationPosition({
        'p_id': null,
        'p_branch_id': unit['branch_id'],
        'p_unit_id': unit['id'],
        'p_title_ar': ar.text,
        'p_title_en': en.text,
        'p_planned_headcount': int.parse(count.text),
        'p_status': 'open',
      });
      await _load();
    } catch (_) {
      _message('تعذر حفظ المنصب', 'Could not save position');
    }
  }

  Future<void> _assignPosition() async {
    if (_orgEmployees.isEmpty || _positions.isEmpty) {
      _message(
        'يلزم وجود موظف ومنصب ضمن النطاق',
        'An in-scope employee and position are required',
      );
      return;
    }
    var employee = _orgEmployees.first;
    var branchPositions = _positions
        .where(
          (p) =>
              '${p['branch_id']}' == '${employee['branch_id']}' &&
              p['status'] != 'closed',
        )
        .toList();
    if (branchPositions.isEmpty) {
      _message(
        'لا يوجد منصب مفتوح بفرع الموظف',
        'No open position in the employee branch',
      );
      return;
    }
    var position = branchPositions.first;
    final starts = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(_t('تكليف تنظيمي', 'Organization assignment')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Map<String, dynamic>>(
                initialValue: employee,
                decoration: InputDecoration(
                  labelText: _t('الموظف', 'Employee'),
                ),
                items: _orgEmployees
                    .map(
                      (e) => DropdownMenuItem(
                        value: e,
                        child: Text('${e['full_name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (value) => refresh(() {
                  employee = value ?? employee;
                  branchPositions = _positions
                      .where(
                        (p) =>
                            '${p['branch_id']}' == '${employee['branch_id']}' &&
                            p['status'] != 'closed',
                      )
                      .toList();
                  if (branchPositions.isNotEmpty) {
                    position = branchPositions.first;
                  }
                }),
              ),
              DropdownButtonFormField<Map<String, dynamic>>(
                initialValue: position,
                decoration: InputDecoration(
                  labelText: _t('المنصب', 'Position'),
                ),
                items: branchPositions
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(
                          '${p[AppLocale.instance.isArabic ? 'title_ar' : 'title_en']}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    refresh(() => position = value ?? position),
              ),
              TextField(
                controller: starts,
                decoration: InputDecoration(
                  labelText: _t(
                    'تاريخ النفاذ YYYY-MM-DD',
                    'Effective date YYYY-MM-DD',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(c, DateTime.tryParse(starts.text) != null),
              child: Text(_t('تعيين', 'Assign')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _repo.assignOrganizationPosition({
        'p_id': null,
        'p_staff_id': employee['id'],
        'p_branch_id': employee['branch_id'],
        'p_position_id': position['id'],
        'p_starts_on': starts.text,
        'p_ends_on': null,
        'p_status': 'active',
        'p_note': '',
      });
      await _load();
    } catch (_) {
      _message(
        'تعذر حفظ التكليف؛ تحقق من تداخل التواريخ',
        'Could not save assignment; check for overlapping dates',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      if (widget.canReadRecruitment)
        Tab(text: _t('الوظائف والمرشحون', 'Jobs & candidates')),
      if (widget.canReadOnboarding)
        Tab(text: _t('التجهيز الوظيفي', 'Onboarding')),
      if (widget.canReadOrganization || widget.canManageOrganization)
        Tab(text: _t('الهيكل', 'Organization')),
    ];
    return AdminPageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: _t('التوظيف وتجربة الموظف', 'Talent & employee experience'),
            subtitle: _t(
              'الطلبات، المرشحون، وخطوات تجهيز الموظف',
              'Requisitions, candidates, and employee setup',
            ),
          ),
          if (_branches.length > 1)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SizedBox(
                width: 260,
                child: DropdownButtonFormField<String?>(
                  initialValue: _branchId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: _t('الفرع', 'Branch')),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(_t('كل الفروع', 'All branches')),
                    ),
                    ..._branches.map(
                      (b) => DropdownMenuItem(
                        value: '${b['id']}',
                        child: Text(
                          '${b[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => _branchId = v);
                    _load();
                  },
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (tabs.isNotEmpty)
            TabBar(controller: _tabs, isScrollable: true, tabs: tabs),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? AdminFailureView(message: _error, onRetry: _load)
                : TabBarView(
                    controller: _tabs,
                    children: [
                      if (widget.canReadRecruitment) _recruitmentView(),
                      if (widget.canReadOnboarding) _onboardingView(),
                      if (widget.canReadOrganization ||
                          widget.canManageOrganization)
                        _organizationView(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _recruitmentView() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _metric(
            _t('طلبات مفتوحة', 'Open requisitions'),
            _requisitions.where((r) => r['status'] == 'open').length.toString(),
            Icons.work_outline,
          ),
          _metric(
            _t('مرشحون نشطون', 'Active candidates'),
            _candidates
                .where(
                  (c) =>
                      !['hired', 'rejected', 'withdrawn'].contains(c['stage']),
                )
                .length
                .toString(),
            Icons.groups_outlined,
          ),
          _metric(
            _t('عروض وظيفية', 'Offers'),
            _candidates.where((c) => c['stage'] == 'offer').length.toString(),
            Icons.mark_email_unread_outlined,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: Text(
              _t('طلبات التوظيف', 'Job requisitions'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (widget.canManageRecruitment)
            FilledButton.icon(
              onPressed: _requisitionDialog,
              icon: const Icon(Icons.add),
              label: Text(_t('طلب جديد', 'New requisition')),
            ),
        ],
      ),
      if (_requisitions.isEmpty)
        AdminEmptyState(
          message: _t('لا توجد طلبات توظيف', 'No job requisitions'),
          hint: _t(
            'أنشئ طلباً لتحديد الاحتياج والفرع والمسمى.',
            'Create a requisition to define the role and branch.',
          ),
          icon: Icons.work_outline,
        ),
      ..._requisitions.map(_requisitionCard),
      const SizedBox(height: 18),
      Text(
        _t('مسار المرشحين', 'Candidate pipeline'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      ..._candidates.map(_candidateCard),
    ],
  );

  Widget _metric(String label, String value, IconData icon) => SizedBox(
    width: 220,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: AppColor.primaryColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  Text(value, style: Theme.of(context).textTheme.headlineSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _requisitionCard(Map<String, dynamic> r) => Card(
    child: ListTile(
      leading: const Icon(Icons.work_outline),
      title: Text('${r['title']}'),
      subtitle: Text(
        '${r['department']} · ${r['candidate_count'] ?? 0} ${_t('مرشح', 'candidates')} · ${r['status']}',
      ),
      trailing: Wrap(
        spacing: 8,
        children: [
          if (widget.canManageRecruitment && r['status'] == 'open')
            OutlinedButton(
              onPressed: () => _candidateDialog(r),
              child: Text(_t('إضافة مرشح', 'Add candidate')),
            ),
          if (widget.canApproveRecruitment && r['status'] == 'draft')
            FilledButton(
              onPressed: () async {
                try {
                  await _repo.setRequisitionStatus('${r['id']}', 'open');
                  await _load();
                } catch (_) {
                  _message(
                    'تعذر اعتماد الطلب',
                    'Could not approve requisition',
                  );
                }
              },
              child: Text(_t('اعتماد وفتح', 'Approve & open')),
            ),
        ],
      ),
    ),
  );
  Widget _candidateCard(Map<String, dynamic> c) => Card(
    child: ListTile(
      leading: CircleAvatar(
        child: Text('${c['full_name'] ?? '?'}'.characters.first),
      ),
      title: Text('${c['full_name']}'),
      subtitle: Text(
        '${c['requisition_title']} · ${_stageLabel('${c['stage']}')}\n${c['email'] ?? ''} · ${c['phone'] ?? ''}',
      ),
      isThreeLine: true,
      trailing:
          widget.canManageRecruitment &&
              _stages.contains('${c['stage']}') &&
              _stages.indexOf('${c['stage']}') < _stages.length - 1
          ? IconButton(
              tooltip: _t('المرحلة التالية', 'Advance stage'),
              onPressed: () => _advance(c),
              icon: const Icon(Icons.arrow_forward),
            )
          : null,
    ),
  );

  Widget _onboardingView() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              _t('قائمة التجهيز', 'Onboarding checklist'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (widget.canManageOnboarding)
            FilledButton.icon(
              onPressed: _taskDialog,
              icon: const Icon(Icons.add),
              label: Text(_t('مهمة جديدة', 'New task')),
            ),
        ],
      ),
      if (_tasks.isEmpty)
        AdminEmptyState(
          message: _t('لا توجد مهام تجهيز', 'No onboarding tasks'),
          hint: _t(
            'أنشئ مهاماً واضحة لكل موظف جديد وتابع إكمالها.',
            'Create clear tasks for new employees and track completion.',
          ),
          icon: Icons.how_to_reg_outlined,
        ),
      ..._tasks.map(
        (t) => Card(
          child: ListTile(
            leading: Icon(
              t['status'] == 'completed'
                  ? Icons.task_alt
                  : Icons.radio_button_unchecked,
            ),
            title: Text('${t['title']}'),
            subtitle: Text('${t['staff_name']} · ${t['status']}'),
          ),
        ),
      ),
    ],
  );

  Widget _organizationView() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (widget.canManageOrganization)
            OutlinedButton.icon(
              onPressed: _saveUnit,
              icon: const Icon(Icons.add),
              label: Text(_t('وحدة تنظيمية', 'Organization unit')),
            ),
          if (widget.canManageOrganization)
            OutlinedButton.icon(
              onPressed: _savePosition,
              icon: const Icon(Icons.add),
              label: Text(_t('منصب', 'Position')),
            ),
          if (widget.canManageOrganization)
            FilledButton.icon(
              onPressed: _assignPosition,
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(_t('تكليف موظف', 'Assign employee')),
            ),
        ],
      ),
      if (_units.isEmpty)
        AdminEmptyState(
          message: _t('لا توجد وحدات تنظيمية', 'No organization units'),
          hint: _t('ابدأ بإضافة وحدة للفرع.', 'Start by adding a branch unit.'),
          icon: Icons.account_tree_outlined,
        ),
      ..._units.map(
        (u) => Card(
          child: ExpansionTile(
            title: Text(
              '${u[AppLocale.instance.isArabic ? 'name_ar' : 'name_en']}',
            ),
            subtitle: Text('${u['code']} · ${u['status']}'),
            children: _positions
                .where((p) => p['unit_id'] == u['id'])
                .map(
                  (p) => ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text(
                      '${p[AppLocale.instance.isArabic ? 'title_ar' : 'title_en']}',
                    ),
                    subtitle: Text(
                      '${p['assigned_count'] ?? 0} / ${p['planned_headcount']} ${_t('مكلف', 'assigned')} · ${p['status']}',
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        _t('التكليفات المؤرخة', 'Effective assignments'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      ..._assignments.map(
        (a) => Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(
              '${a['staff_name']} · ${AppLocale.instance.isArabic ? a['position_ar'] : a['position_en']}',
            ),
            subtitle: Text(
              '${a['starts_on']} – ${a['ends_on'] ?? _t('مستمر', 'Current')} · ${a['status']}',
            ),
          ),
        ),
      ),
    ],
  );
}
