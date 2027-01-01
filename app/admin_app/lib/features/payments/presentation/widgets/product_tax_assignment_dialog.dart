import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';

/// A preview-first workflow for append-only product VAT classification.
///
/// The database RPC rechecks permission, legal reason and preview hash at
/// confirmation time. This dialog never writes directly to a table.
class ProductTaxAssignmentDialog extends StatefulWidget {
  const ProductTaxAssignmentDialog({
    super.key,
    required this.repository,
    required this.standardRate,
  });

  final TaxInvoiceRepository repository;
  final double standardRate;

  @override
  State<ProductTaxAssignmentDialog> createState() =>
      _ProductTaxAssignmentDialogState();
}

class _ProductTaxAssignmentDialogState
    extends State<ProductTaxAssignmentDialog> {
  final _rate = TextEditingController();
  final _reasonText = TextEditingController();
  List<Map<String, dynamic>> _products = const [];
  List<Map<String, dynamic>> _reasons = const [];
  final Set<String> _selected = {};
  String _category = 'S';
  String? _reasonCode;
  DateTime _effectiveAt = DateTime.now();
  Map<String, dynamic>? _preview;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _rate.text = widget.standardRate.toString();
    _load();
  }

  @override
  void dispose() {
    _rate.dispose();
    _reasonText.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final workspace = await widget.repository.loadProductTaxWorkspace();
      if (!mounted) return;
      setState(() {
        _products = (workspace['products'] as List? ?? const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
        _reasons = (workspace['reasons'] as List? ?? const [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
        _loading = false;
        if (_products.isEmpty) _error = S.taxProductsUnavailable;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = S.taxProductsUnavailable;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _categoryReasons => _reasons
      .where((row) => '${row['category_code']}' == _category)
      .toList(growable: false);

  String _name(Map<String, dynamic> product) {
    final arabic = AppLocale.instance.isArabic;
    return '${product[arabic ? 'name_ar' : 'name_en'] ?? product['name_en'] ?? product['name_ar'] ?? product['sku'] ?? product['id']}';
  }

  String _reasonLabel(Map<String, dynamic> reason) {
    final arabic = AppLocale.instance.isArabic;
    final label =
        reason[arabic ? 'reason_ar' : 'reason_en'] ??
        reason['reason_en'] ??
        reason['reason_ar'];
    return '${reason['code']} · $label';
  }

  String _categoryLabel(String code) => switch (code) {
    'S' => S.taxCategoryStandard,
    'Z' => S.taxCategoryZeroRated,
    'E' => S.taxCategoryExempt,
    'O' => S.taxCategoryOutOfScope,
    _ => code,
  };

  Future<void> _chooseEffectiveDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _effectiveAt.isBefore(DateTime(now.year, now.month, now.day))
          ? now
          : _effectiveAt,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) return;
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _effectiveAt =
          DateTime(
            picked.year,
            picked.month,
            picked.day,
          ).isAtSameMomentAs(today)
          ? DateTime.now()
          : DateTime(picked.year, picked.month, picked.day);
      _preview = null;
    });
  }

  bool get _valid {
    if (_selected.isEmpty) return false;
    if (_category == 'S') {
      final value = double.tryParse(_rate.text.trim());
      return value != null && value > 0 && value <= 100;
    }
    return _reasonCode != null && _reasonText.text.trim().isNotEmpty;
  }

  Future<void> _makePreview() async {
    if (!_valid) return;
    setState(() {
      _saving = true;
      _error = null;
      _preview = null;
    });
    try {
      final result = await widget.repository.previewProductTaxAssignment(
        productIds: _selected.toList()..sort(),
        categoryCode: _category,
        rate: _category == 'S' ? double.parse(_rate.text.trim()) : 0,
        reasonCode: _category == 'S' ? null : _reasonCode,
        reasonText: _category == 'S' ? null : _reasonText.text.trim(),
        effectiveAt: _effectiveAt,
      );
      if (mounted) setState(() => _preview = result);
    } catch (_) {
      if (mounted) setState(() => _error = S.taxAssignmentPreviewFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirm() async {
    final preview = _preview;
    final hash = preview?['preview_sha256']?.toString();
    if (!_valid || hash == null || hash.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final count = await widget.repository.confirmProductTaxAssignment(
        productIds: _selected.toList()..sort(),
        categoryCode: _category,
        rate: _category == 'S' ? double.parse(_rate.text.trim()) : 0,
        reasonCode: _category == 'S' ? null : _reasonCode,
        reasonText: _category == 'S' ? null : _reasonText.text.trim(),
        effectiveAt: _effectiveAt,
        previewSha256: hash,
      );
      if (mounted) Navigator.pop(context, count > 0);
    } catch (_) {
      if (mounted) {
        setState(() {
          _preview = null;
          _error = S.taxAssignmentConfirmFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.taxProductAssignments),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      height: MediaQuery.sizeOf(context).height * .68,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: InputDecoration(labelText: S.taxCategory),
                  items: ['S', 'Z', 'E', 'O']
                      .map(
                        (code) => DropdownMenuItem(
                          value: code,
                          child: Text('${_categoryLabel(code)} ($code)'),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                          _category = value ?? 'S';
                          _reasonCode = null;
                          _preview = null;
                        }),
                ),
                if (_category == 'S')
                  TextField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: S.financeTaxRate),
                    onChanged: (_) => setState(() => _preview = null),
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    initialValue: _reasonCode,
                    decoration: InputDecoration(
                      labelText: S.taxLegalReasonCode,
                    ),
                    items: _categoryReasons
                        .map(
                          (reason) => DropdownMenuItem<String>(
                            value: '${reason['code']}',
                            child: Text(
                              _reasonLabel(reason),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: _saving
                        ? null
                        : (value) => setState(() {
                            _reasonCode = value;
                            _preview = null;
                          }),
                  ),
                  TextField(
                    controller: _reasonText,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: S.taxLegalReasonDetails,
                    ),
                    onChanged: (_) => setState(() => _preview = null),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                OutlinedButton(
                  onPressed: _saving ? null : _chooseEffectiveDate,
                  child: Text(
                    '${S.taxEffectiveDate}: ${formatTaxDate(_effectiveAt)}',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.taxSelectProducts,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Expanded(
                  child: _products.isEmpty
                      ? Center(child: Text(S.taxProductsUnavailable))
                      : ListView.builder(
                          itemCount: _products.length,
                          itemBuilder: (context, index) {
                            final product = _products[index];
                            final id = '${product['id']}';
                            return CheckboxListTile(
                              dense: true,
                              value: _selected.contains(id),
                              title: Text(_name(product)),
                              subtitle: Text(
                                '${product['sku'] ?? ''} · ${product['category_code'] ?? '—'} ${product['rate'] ?? ''}%',
                              ),
                              onChanged: _saving
                                  ? null
                                  : (checked) => setState(() {
                                      if (checked == true &&
                                          _selected.length < 500) {
                                        _selected.add(id);
                                      } else {
                                        _selected.remove(id);
                                      }
                                      _preview = null;
                                    }),
                            );
                          },
                        ),
                ),
                if (_category != 'S')
                  Text(
                    S.taxOwnerApprovalWarning,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (_preview != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(S.taxPreviewReady('${_preview!['count'] ?? 0}')),
                ],
              ],
            ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      if (_preview == null)
        FilledButton(
          key: const Key('product-tax-preview'),
          onPressed: _saving || !_valid ? null : _makePreview,
          child: Text(_saving ? S.subscriptionPickupLoading : S.taxPreview),
        )
      else
        FilledButton(
          key: const Key('product-tax-confirm'),
          onPressed: _saving ? null : _confirm,
          child: Text(
            _saving ? S.subscriptionPickupLoading : S.taxConfirmAssignment,
          ),
        ),
    ],
  );
}

String formatTaxDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
