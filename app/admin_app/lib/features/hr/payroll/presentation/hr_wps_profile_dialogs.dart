import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';

typedef HrWpsProfileLoader = Future<Map<String, dynamic>?> Function();

class HrWpsEmployeeProfileDialog extends StatefulWidget {
  const HrWpsEmployeeProfileDialog({
    super.key,
    required this.staffId,
    required this.load,
    required this.save,
  });
  final String staffId;
  final Future<Map<String, dynamic>?> Function(String staffId) load;
  final Future<void> Function({
    required String staffId,
    required String bankCode,
    required String bankName,
    required String iban,
    required String legalName,
    required String idKind,
    required String idNumber,
  })
  save;

  @override
  State<HrWpsEmployeeProfileDialog> createState() =>
      _HrWpsEmployeeProfileDialogState();
}

class _HrWpsEmployeeProfileDialogState
    extends State<HrWpsEmployeeProfileDialog> {
  final _form = GlobalKey<FormState>();
  final _bankCode = TextEditingController();
  final _bankName = TextEditingController();
  final _iban = TextEditingController();
  final _legalName = TextEditingController();
  final _idNumber = TextEditingController();
  String _idKind = 'national_id';
  String? _error;
  bool _loading = true;
  bool _saving = false;

  bool get _ar => AppLocale.instance.isArabic;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.load(widget.staffId);
      if (!mounted) return;
      if (profile != null) {
        _bankCode.text = '${profile['worker_bank_code'] ?? ''}';
        _bankName.text = '${profile['worker_bank_name'] ?? ''}';
        _iban.text = '${profile['worker_iban'] ?? ''}';
        _legalName.text = '${profile['worker_legal_name'] ?? ''}';
        _idKind = '${profile['worker_id_kind'] ?? 'national_id'}';
        _idNumber.text = '${profile['worker_id'] ?? ''}';
      }
      setState(() => _loading = false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = adminErrorMessage(error);
        });
      }
    }
  }

  @override
  void dispose() {
    _bankCode.dispose();
    _bankName.dispose();
    _iban.dispose();
    _legalName.dispose();
    _idNumber.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_ar ? 'بيانات حماية الأجور للموظف' : 'Employee WPS details'),
    actionsOverflowDirection: VerticalDirection.down,
    actionsOverflowButtonSpacing: AppSpacing.xs,
    content: adminDialogFormContent(
      width: 520,
      child: _loading
          ? const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          : _error != null
          ? AdminInlineError(message: _error!)
          : Form(
              key: _form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _ar
                          ? 'تُشفّر بيانات البنك والهوية في قاعدة البيانات، ولا تظهر في تصدير CSV العام.'
                          : 'Bank and identity values are encrypted in the database and excluded from general CSV exports.',
                    ),
                    const SizedBox(height: 12),
                    _field(
                      _bankCode,
                      _ar ? 'رمز بنك الموظف' : 'Employee bank code',
                      sarieCode: true,
                    ),
                    _field(_bankName, _ar ? 'اسم البنك' : 'Bank name'),
                    _field(
                      _iban,
                      _ar ? 'آيبان الموظف' : 'Employee IBAN',
                      hint: 'SA + 22 digits',
                    ),
                    _field(
                      _legalName,
                      _ar ? 'اسم الموظف حسب البنك' : 'Employee name at bank',
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _idKind,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _ar ? 'نوع الهوية' : 'Identity type',
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'national_id',
                          child: Text(_ar ? 'هوية وطنية' : 'National ID'),
                        ),
                        DropdownMenuItem(
                          value: 'iqama',
                          child: Text(_ar ? 'إقامة' : 'Iqama'),
                        ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) =>
                                setState(() => _idKind = value ?? _idKind),
                    ),
                    _field(
                      _idNumber,
                      _idKind == 'iqama'
                          ? (_ar ? 'رقم الإقامة' : 'Iqama number')
                          : (_ar ? 'رقم الهوية الوطنية' : 'National ID number'),
                      keyboard: TextInputType.number,
                    ),
                  ],
                ),
              ),
            ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: Text(_ar ? 'إلغاء' : 'Cancel'),
      ),
      if (!_loading && _error == null)
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? (_ar ? 'جارٍ الحفظ' : 'Saving')
                : (_ar ? 'حفظ البيانات' : 'Save details'),
          ),
        ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    TextInputType? keyboard,
    bool sarieCode = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      maxLength: sarieCode ? 4 : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint ?? (sarieCode ? '4-letter SARIE bank ID' : null),
        counterText: sarieCode ? '' : null,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return _ar ? 'هذا الحقل مطلوب' : 'This field is required';
        }
        if (sarieCode && !RegExp(r'^[A-Za-z]{4}$').hasMatch(value.trim())) {
          return _ar
              ? 'أدخل رمز SARIE البنكي المكوّن من أربعة أحرف.'
              : 'Enter the four-letter SARIE bank code.';
        }
        return null;
      },
    ),
  );

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(
        staffId: widget.staffId,
        bankCode: _bankCode.text.trim().toUpperCase(),
        bankName: _bankName.text.trim(),
        iban: _iban.text.replaceAll(RegExp(r'\s+'), '').toUpperCase(),
        legalName: _legalName.text.trim(),
        idKind: _idKind,
        idNumber: _idNumber.text.replaceAll(RegExp(r'\s+'), ''),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = adminErrorMessage(error);
        });
      }
    }
  }
}

class HrWpsEstablishmentProfileDialog extends StatefulWidget {
  const HrWpsEstablishmentProfileDialog({
    super.key,
    required this.load,
    required this.save,
  });
  final HrWpsProfileLoader load;
  final Future<void> Function({
    required String bankDestinationCode,
    required String establishmentBankId,
    required String molEstablishmentId,
    required String bankIban,
  })
  save;

  @override
  State<HrWpsEstablishmentProfileDialog> createState() =>
      _HrWpsEstablishmentProfileDialogState();
}

class _HrWpsEstablishmentProfileDialogState
    extends State<HrWpsEstablishmentProfileDialog> {
  final _form = GlobalKey<FormState>();
  final _destination = TextEditingController();
  final _bankId = TextEditingController();
  final _molId = TextEditingController();
  final _iban = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;
  bool get _ar => AppLocale.instance.isArabic;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.load();
      if (!mounted) return;
      if (profile != null) {
        _destination.text = '${profile['bank_destination_code'] ?? ''}';
        _bankId.text = '${profile['establishment_bank_id'] ?? ''}';
        _molId.text = '${profile['mol_establishment_id'] ?? ''}';
        _iban.text = '${profile['bank_iban'] ?? ''}';
      }
      setState(() => _loading = false);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = adminErrorMessage(error);
        });
      }
    }
  }

  @override
  void dispose() {
    _destination.dispose();
    _bankId.dispose();
    _molId.dispose();
    _iban.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      _ar ? 'بيانات منشأة حماية الأجور' : 'WPS establishment details',
    ),
    content: adminDialogFormContent(
      width: 520,
      child: _loading
          ? const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          : _error != null
          ? AdminInlineError(message: _error!)
          : Form(
              key: _form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _field(
                      _destination,
                      _ar ? 'رمز بنك التحويل' : 'Destination bank code',
                      sarieCode: true,
                    ),
                    _field(
                      _bankId,
                      _ar ? 'معرف المنشأة في البنك' : 'Establishment bank ID',
                    ),
                    _field(
                      _molId,
                      _ar ? 'الرقم الموحد للمنشأة' : 'MHRSD establishment ID',
                    ),
                    _field(
                      _iban,
                      _ar ? 'آيبان حساب المنشأة' : 'Establishment IBAN',
                      hint: 'SA + 22 digits',
                    ),
                  ],
                ),
              ),
            ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: Text(_ar ? 'إلغاء' : 'Cancel'),
      ),
      if (!_loading && _error == null)
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? (_ar ? 'جارٍ الحفظ' : 'Saving')
                : (_ar ? 'حفظ البيانات' : 'Save details'),
          ),
        ),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    bool sarieCode = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: TextFormField(
      controller: controller,
      maxLength: sarieCode ? 4 : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint ?? (sarieCode ? '4-letter SARIE bank ID' : null),
        counterText: sarieCode ? '' : null,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return _ar ? 'هذا الحقل مطلوب' : 'This field is required';
        }
        if (sarieCode && !RegExp(r'^[A-Za-z]{4}$').hasMatch(value.trim())) {
          return _ar
              ? 'أدخل رمز SARIE البنكي المكوّن من أربعة أحرف.'
              : 'Enter the four-letter SARIE bank code.';
        }
        return null;
      },
    ),
  );

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(
        bankDestinationCode: _destination.text.trim().toUpperCase(),
        establishmentBankId: _bankId.text.trim(),
        molEstablishmentId: _molId.text.trim(),
        bankIban: _iban.text.replaceAll(RegExp(r'\s+'), '').toUpperCase(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = adminErrorMessage(error);
        });
      }
    }
  }
}
