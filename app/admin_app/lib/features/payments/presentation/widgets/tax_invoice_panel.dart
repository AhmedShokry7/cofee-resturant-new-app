import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/core/services/excel_report_saver.dart';
import 'package:admin_app/features/payments/data/models/tax_configuration.dart';
import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/product_tax_assignment_dialog.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';

/// Invoice history, period VAT totals, and the brand VAT configuration.
class TaxInvoicePanel extends StatefulWidget {
  const TaxInvoicePanel({
    super.key,
    required this.canConfigureTax,
    this.repository,
  });

  final bool canConfigureTax;
  final TaxInvoiceRepository? repository;

  @override
  State<TaxInvoicePanel> createState() => _TaxInvoicePanelState();
}

class _TaxInvoicePanelState extends State<TaxInvoicePanel> {
  late final TaxInvoiceRepository _repo;
  final _search = TextEditingController();
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _until = DateTime.now();
  String? _branchId;
  int _tab = 0;
  bool _busy = false;
  String _status = 'unconfigured';
  double _rate = 0;
  bool _included = true;
  bool _deliveryTaxable = false;
  List<Map<String, dynamic>> _branches = [];
  List<Map<String, dynamic>> _invoices = [];
  Map<String, dynamic> _report = {};
  Map<String, dynamic> _configuration = {};
  Map<String, dynamic> _productTaxWorkspace = {};
  String? _error;
  int _loadSequence = 0;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? TaxInvoiceRepository();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final sequence = ++_loadSequence;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final values = await Future.wait<Object>([
        _repo.loadBranches(),
        _repo.loadInvoices(
          from: _from,
          until: DateTime(_until.year, _until.month, _until.day + 1),
          branchId: _branchId,
          search: _search.text.trim().isEmpty ? null : _search.text.trim(),
        ),
        _repo.loadTaxReport(
          from: _from,
          until: DateTime(_until.year, _until.month, _until.day + 1),
          branchId: _branchId,
        ),
        _repo.loadConfiguration(),
        _loadProductTaxWorkspaceSafely(),
      ]);
      if (!mounted || sequence != _loadSequence) return;
      setState(() {
        _branches = values[0] as List<Map<String, dynamic>>;
        _invoices = values[1] as List<Map<String, dynamic>>;
        _report = values[2] as Map<String, dynamic>;
        _configuration = values[3] as Map<String, dynamic>;
        _productTaxWorkspace = values[4] as Map<String, dynamic>;
        final configuration = TaxConfiguration.fromJson(_configuration);
        _status = configuration.registrationStatus;
        _rate = configuration.taxRate;
        _included = configuration.taxIncluded;
        _deliveryTaxable = configuration.deliveryFeeTaxable;
      });
    } catch (_) {
      if (mounted && sequence == _loadSequence) {
        setState(() => _error = S.financeLoadFailed);
      }
    } finally {
      if (mounted && sequence == _loadSequence) {
        setState(() => _busy = false);
      }
    }
  }

  Future<Map<String, dynamic>> _loadProductTaxWorkspaceSafely() async {
    try {
      return await _repo.loadProductTaxWorkspace();
    } catch (_) {
      // Older deployments can continue to show invoice history and the
      // existing tax settings until the product-tax migration is released.
      return const {};
    }
  }

  Future<void> _editProductTaxAssignments() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          ProductTaxAssignmentDialog(repository: _repo, standardRate: _rate),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.taxAssignmentSaved)));
      await _load();
    }
  }

  Future<void> _chooseDate(bool start) async {
    final value = await showDatePicker(
      context: context,
      initialDate: start ? _from : _until,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (value == null) return;
    setState(() {
      if (start) {
        _from = DateTime(value.year, value.month, value.day);
        if (_from.isAfter(_until)) _until = _from;
      } else {
        _until = DateTime(value.year, value.month, value.day);
        if (_until.isBefore(_from)) _from = _until;
      }
    });
    _load();
  }

  Future<void> _save() async {
    final controller = TextEditingController(text: _rate.toString());
    var dialogStatus = _status;
    var dialogIncluded = _included;
    var dialogDeliveryTaxable = _deliveryTaxable;
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.financeTaxSettings),
        content: StatefulBuilder(
          builder: (context, refresh) => SizedBox(
            width: AppDimensions.dialogFormWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: dialogStatus,
                  items: [
                    DropdownMenuItem(
                      value: 'unconfigured',
                      child: Text(S.financeUnconfigured),
                    ),
                    DropdownMenuItem(
                      value: 'unregistered',
                      child: Text(S.financeNotRegistered),
                    ),
                    DropdownMenuItem(
                      value: 'registered',
                      child: Text(S.financeRegistered),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      refresh(() => dialogStatus = value);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: S.financeRegistrationStatus,
                  ),
                ),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: S.financeTaxRate),
                ),
                CheckboxListTile(
                  value: dialogIncluded,
                  onChanged: (v) => refresh(() => dialogIncluded = v ?? false),
                  title: Text(S.financeTaxIncluded),
                ),
                CheckboxListTile(
                  value: dialogDeliveryTaxable,
                  onChanged: (v) =>
                      refresh(() => dialogDeliveryTaxable = v ?? false),
                  title: Text(S.financeDeliveryTaxable),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: double.tryParse(controller.text.trim()) == null
                ? null
                : () => Navigator.pop(context, {
                    'registration_status': dialogStatus,
                    'tax_rate': double.parse(controller.text.trim()),
                    'tax_included': dialogIncluded,
                    'delivery_fee_taxable': dialogDeliveryTaxable,
                  }),
            child: Text(S.financeSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (values == null) return;
    try {
      await _repo.saveConfiguration(
        registrationStatus: '${values['registration_status']}',
        taxRate: values['tax_rate'] as double,
        taxIncluded: values['tax_included'] as bool,
        deliveryFeeTaxable: values['delivery_fee_taxable'] as bool,
      );
      if (mounted) {
        setState(() {
          _status = '${values['registration_status']}';
          _rate = values['tax_rate'] as double;
          _included = values['tax_included'] as bool;
          _deliveryTaxable = values['delivery_fee_taxable'] as bool;
        });
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.financeSaved)));
      }
      _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.financeLoadFailed)));
      }
    }
  }

  Future<void> _export() async {
    final rows = <List<String>>[
      [S.financeBranch, S.financeSubtotal, S.financeVat, S.financeTotal],
      ..._branchTotals().map(
        (row) => [
          _branchName('${row['branch_id'] ?? ''}'),
          '${row['subtotal'] ?? row['taxable_base'] ?? ''}',
          '${row['vat_amount'] ?? row['tax_amount'] ?? ''}',
          '${row['total'] ?? row['gross_total'] ?? ''}',
        ],
      ),
    ];
    await ExcelReportSaver.save(
      dialogTitle: S.financeExport,
      baseName: 'vat-summary',
      rows: rows,
    );
  }

  Future<void> _exportInvoices() async {
    final rows = <List<String>>[
      [
        S.financeInvoiceNumber,
        S.financeOrderNumber,
        S.financeBranch,
        S.financeDate,
        S.financeInvoiceType,
        S.financeSubtotal,
        S.financeVat,
        S.financeTotal,
        S.financeDocument,
      ],
      ..._invoices.map((invoice) {
        final snapshot = _invoiceSnapshot(invoice);
        return [
          _invoiceNumber(invoice),
          _orderNumber(invoice),
          _invoiceBranch(invoice),
          _dateLabel(invoice['issued_at']),
          _invoiceType(invoice),
          _money(snapshot['subtotal']),
          _money(snapshot['vat_amount']),
          _money(snapshot['grand_total']),
          _documentStatusLabel(invoice['document_status']),
        ];
      }),
    ];
    await ExcelReportSaver.save(
      dialogTitle: S.financeInvoiceExport,
      baseName: 'invoices',
      rows: rows,
    );
  }

  Map<String, dynamic> _asMap(Object? value) => value is Map
      ? Map<String, dynamic>.from(value)
      : const <String, dynamic>{};

  Map<String, dynamic> _invoiceSnapshot(Map<String, dynamic> invoice) =>
      _asMap(invoice['snapshot']);

  String _invoiceNumber(Map<String, dynamic> invoice) {
    final number = '${invoice['invoice_number'] ?? ''}'.trim();
    if (number.isNotEmpty) return number;
    return '${invoice['invoice_id'] ?? invoice['id'] ?? '—'}';
  }

  String _orderNumber(Map<String, dynamic> invoice) {
    final source = _asMap(_invoiceSnapshot(invoice)['source']);
    final number = '${source['order_number'] ?? ''}'.trim();
    return number.isNotEmpty ? number : '—';
  }

  String _invoiceBranch(Map<String, dynamic> invoice) {
    final snapshot = _invoiceSnapshot(invoice);
    final branch = _asMap(snapshot['branch']);
    final arabic = AppLocale.instance.isArabic;
    final name =
        branch[arabic ? 'name_ar' : 'name_en'] ??
        branch[arabic ? 'name_en' : 'name_ar'];
    final text = '$name'.trim();
    if (text.isNotEmpty && text != 'null') return text;
    return _branchName('${invoice['branch_id'] ?? ''}');
  }

  String _invoiceType(Map<String, dynamic> invoice) {
    final type = '${invoice['invoice_type'] ?? ''}';
    return switch (type) {
      'simplified' => S.financeSimplifiedInvoice,
      'standard' => S.companyInvoice,
      'receipt' => S.financeReceiptInvoice,
      _ => type.isEmpty ? S.financeInvoiceType : type,
    };
  }

  String _documentStatusLabel(Object? value) => switch ('$value') {
    'ready' => S.financeDocumentReady,
    'failed' => S.financeDocumentFailed,
    _ => S.financeDocumentPending,
  };

  Color _documentStatusColor(Object? value) => switch ('$value') {
    'ready' => AppColor.primaryColor,
    'failed' => AppColor.errorColor,
    _ => AppColor.adminWarning,
  };

  String _dateLabel(Object? value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '—';
    return localizeDigits(formatDateTime(date));
  }

  String _dateOnlyLabel(DateTime value) => localizeDigits(
    '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}',
  );

  String _money(Object? value) {
    final amount = value is num ? value : num.tryParse('$value') ?? 0;
    return localizeDigits(formatAmount(amount));
  }

  num _amount(Map<String, dynamic> invoice, String field) {
    final value = _invoiceSnapshot(invoice)[field];
    return value is num ? value : num.tryParse('$value') ?? 0;
  }

  Future<void> _downloadInvoice(Map<String, dynamic> invoice) async {
    final id = '${invoice['invoice_id'] ?? ''}'.trim();
    if (id.isEmpty || '${invoice['document_status']}' != 'ready') return;
    try {
      final url = await _repo.signedInvoiceDocument(id);
      final uri = url == null ? null : Uri.tryParse(url);
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('invoice document unavailable');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.financeInvoiceUnavailable)));
      }
    }
  }

  Future<void> _downloadInvoiceXml(Map<String, dynamic> invoice) async {
    final id = '${invoice['invoice_id'] ?? ''}'.trim();
    if (id.isEmpty || '${invoice['document_status']}' != 'ready') return;
    try {
      final url = await _repo.signedInvoiceXmlDocument(id);
      final uri = url == null ? null : Uri.tryParse(url);
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('invoice XML unavailable');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.financeInvoiceUnavailable)));
      }
    }
  }

  List<Map<String, dynamic>> _branchTotals() {
    final raw =
        _report['branches'] ?? _report['branch_totals'] ?? _report['totals'];
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (_report.isNotEmpty) return [_report];
    return const [];
  }

  String _branchName(String id) {
    Map<String, dynamic>? row;
    for (final branch in _branches) {
      if ('${branch['id']}' == id) {
        row = branch;
        break;
      }
    }
    return '${row?['name_ar'] ?? row?['name_en'] ?? id}';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          ChoiceChip(
            label: Text(S.financeInvoiceRegister),
            selected: _tab == 0,
            onSelected: (_) => setState(() => _tab = 0),
          ),
          ChoiceChip(
            label: Text(S.financeTaxSummary),
            selected: _tab == 1,
            onSelected: (_) => setState(() => _tab = 1),
          ),
          if (widget.canConfigureTax)
            ChoiceChip(
              label: Text(S.financeTaxSettings),
              selected: _tab == 2,
              onSelected: (_) => setState(() => _tab = 2),
            ),
        ],
      ),
      if (_tab < 2) ...[
        const SizedBox(height: AppSpacing.sm),
        _filters(showSearch: _tab == 0),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AdminInlineError(message: _error!, onRetry: _load),
        ],
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: AppSpacing.sm),
        if (_tab == 0) ...[
          _invoiceSummary(),
          const SizedBox(height: AppSpacing.sm),
          Flexible(fit: FlexFit.loose, child: _invoiceList()),
        ] else
          Expanded(child: _reportView()),
      ] else
        Expanded(child: _settingsView()),
    ],
  );

  Widget _filters({required bool showSearch}) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth - AppSpacing.xxl;
      final searchWidth = (width * .27).clamp(280.0, 440.0).toDouble();
      final branchWidth = (width * .20).clamp(200.0, 330.0).toDouble();
      final dateWidth = (width * .16).clamp(160.0, 270.0).toDouble();
      final exportWidth = (width * .14).clamp(140.0, 220.0).toDouble();

      final controls = <Widget>[
        if (showSearch)
          SizedBox(
            width: searchWidth,
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                labelText: S.financeSearch,
                prefixIcon: const Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: AppIcon(AppIcons.search01, size: 18),
                ),
                suffixIcon: IconButton(
                  tooltip: S.financeSearch,
                  onPressed: _load,
                  icon: const AppIcon(AppIcons.search01, size: 18),
                ),
              ),
            ),
          ),
        SizedBox(
          width: branchWidth,
          child: DropdownButtonFormField<String?>(
            initialValue: _branchId,
            isExpanded: true,
            decoration: InputDecoration(labelText: S.financeBranch),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(S.financeAllBranches),
              ),
              ..._branches.map(
                (branch) => DropdownMenuItem<String?>(
                  value: '${branch['id']}',
                  child: Text(
                    '${branch['name_ar'] ?? branch['name_en'] ?? ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _branchId = value);
              _load();
            },
          ),
        ),
        SizedBox(
          width: dateWidth,
          child: OutlinedButton.icon(
            onPressed: () => _chooseDate(true),
            icon: const AppIcon(AppIcons.calendar01, size: 17),
            label: Text(
              '${S.financeFromDate}: ${_dateOnlyLabel(_from)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        SizedBox(
          width: dateWidth,
          child: OutlinedButton.icon(
            onPressed: () => _chooseDate(false),
            icon: const AppIcon(AppIcons.calendar01, size: 17),
            label: Text(
              '${S.financeUntilDate}: ${_dateOnlyLabel(_until)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        SizedBox(
          width: exportWidth,
          child: OutlinedButton.icon(
            onPressed: showSearch
                ? (_invoices.isEmpty ? null : _exportInvoices)
                : _export,
            icon: const AppIcon(AppIcons.download01, size: 17),
            label: Text(
              showSearch ? S.financeInvoiceExport : S.financeExport,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        IconButton(
          tooltip: S.refresh,
          onPressed: _busy ? null : _load,
          icon: const AppIcon(AppIcons.refresh, size: 18),
        ),
      ];

      return AdminDirectoryPanel(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < controls.length; index++)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: index == controls.length - 1 ? 0 : AppSpacing.sm,
                  ),
                  child: controls[index],
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _invoiceSummary() {
    final invoiceCount = _invoices.length;
    final grossTotal = _invoices.fold<num>(
      0,
      (sum, invoice) => sum + _amount(invoice, 'grand_total'),
    );
    final vatTotal = _invoices.fold<num>(
      0,
      (sum, invoice) => sum + _amount(invoice, 'vat_amount'),
    );
    final readyCount = _invoices
        .where((invoice) => '${invoice['document_status']}' == 'ready')
        .length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 700 ? 2 : 4;
        const spacing = AppSpacing.sm;
        final width =
            (constraints.maxWidth - (columns - 1) * spacing) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            SizedBox(
              width: width,
              child: _InvoiceMetricCard(
                icon: AppIcons.invoice01,
                label: S.financeInvoiceCount,
                value: localizeDigits(formatCount(invoiceCount)),
              ),
            ),
            SizedBox(
              width: width,
              child: _InvoiceMetricCard(
                icon: AppIcons.money01,
                label: S.financeInvoiceGrossTotal,
                value: _money(grossTotal),
                money: true,
              ),
            ),
            SizedBox(
              width: width,
              child: _InvoiceMetricCard(
                icon: AppIcons.percent,
                label: S.financeInvoiceVatTotal,
                value: _money(vatTotal),
                money: true,
              ),
            ),
            SizedBox(
              width: width,
              child: _InvoiceMetricCard(
                icon: AppIcons.checkmarkBadge01,
                label: S.financeInvoiceDocumentsReady,
                value:
                    '${localizeDigits(formatCount(readyCount))} / ${localizeDigits(formatCount(invoiceCount))}',
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _invoiceList() {
    if (_invoices.isEmpty) {
      if (_busy) return const AdminLoadingView();
      final searching = _search.text.trim().isNotEmpty;
      return AdminDirectoryPanel(
        child: AdminEmptyState(
          icon: searching ? AppIcons.search01 : AppIcons.invoice01,
          message: searching ? S.financeNoInvoiceMatches : S.financeNoInvoices,
          action: searching
              ? TextButton(
                  onPressed: () {
                    _search.clear();
                    _load();
                  },
                  child: Text(S.clearFilters),
                )
              : null,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 900) {
          return ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: _invoices.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) => _invoiceCard(_invoices[index]),
          );
        }
        return AdminDirectoryPanel(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: constraints.maxWidth,
              child: DataTable(
                showCheckboxColumn: false,
                columnSpacing: AppDimensions.tableColumnSpacing,
                headingRowHeight: AppSizes.px48,
                dataRowMinHeight: AppSizes.px64,
                dataRowMaxHeight: AppSizes.px64,
                columns: [
                  DataColumn(label: Text(S.financeInvoiceNumber)),
                  DataColumn(label: Text(S.financeOrderNumber)),
                  DataColumn(label: Text(S.financeBranch)),
                  DataColumn(label: Text(S.financeDate)),
                  DataColumn(label: Text(S.financeTotal)),
                  DataColumn(label: Text(S.financeDocument)),
                  const DataColumn(label: SizedBox.shrink()),
                ],
                rows: [
                  for (final invoice in _invoices)
                    DataRow(
                      cells: [
                        DataCell(
                          TextButton(
                            onPressed: () => _showInvoice(invoice),
                            child: Text(_invoiceNumber(invoice)),
                          ),
                        ),
                        DataCell(Text(_orderNumber(invoice))),
                        DataCell(Text(_invoiceBranch(invoice))),
                        DataCell(Text(_dateLabel(invoice['issued_at']))),
                        DataCell(_moneyCell(_amount(invoice, 'grand_total'))),
                        DataCell(_documentBadge(invoice)),
                        DataCell(_invoiceActions(invoice)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _moneyCell(num value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(_money(value)),
      const SizedBox(width: AppSpacing.xs),
      const CurrencyIcon(size: 14),
    ],
  );

  Widget _documentBadge(Map<String, dynamic> invoice) => AdminStatusBadge(
    label: _documentStatusLabel(invoice['document_status']),
    color: _documentStatusColor(invoice['document_status']),
  );

  Widget _invoiceActions(Map<String, dynamic> invoice) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: S.financeInvoiceDetails,
        onPressed: () => _showInvoice(invoice),
        icon: const AppIcon(AppIcons.eyeIcon, size: 18),
      ),
      IconButton(
        tooltip: S.financeDownloadInvoice,
        onPressed: '${invoice['document_status']}' == 'ready'
            ? () => _downloadInvoice(invoice)
            : null,
        icon: const AppIcon(AppIcons.download02, size: 18),
      ),
    ],
  );

  Widget _invoiceCard(Map<String, dynamic> invoice) {
    final snapshot = _invoiceSnapshot(invoice);
    final canDownload = '${invoice['document_status']}' == 'ready';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => _showInvoice(invoice),
                    style: TextButton.styleFrom(
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    child: Text(
                      _invoiceNumber(invoice),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                _documentBadge(invoice),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('${S.financeOrderNumber}: ${_orderNumber(invoice)}'),
            Text('${S.financeBranch}: ${_invoiceBranch(invoice)}'),
            Text('${S.financeDate}: ${_dateLabel(invoice['issued_at'])}'),
            const Divider(height: AppSizes.px24),
            Wrap(
              spacing: AppSpacing.xl,
              runSpacing: AppSpacing.sm,
              children: [
                _InvoiceCardAmount(
                  label: S.financeTotal,
                  amount: _money(snapshot['grand_total']),
                ),
                _InvoiceCardAmount(
                  label: S.financeVat,
                  amount: _money(snapshot['vat_amount']),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  TextButton.icon(
                    onPressed: () => _showInvoice(invoice),
                    icon: const AppIcon(AppIcons.eyeIcon, size: 16),
                    label: Text(S.financeInvoiceDetails),
                  ),
                  IconButton(
                    tooltip: S.financeDownloadInvoice,
                    onPressed: canDownload
                        ? () => _downloadInvoice(invoice)
                        : null,
                    icon: const AppIcon(AppIcons.download02, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showInvoice(Map<String, dynamic> invoice) async {
    final orderId = '${invoice['order_id'] ?? invoice['orderId'] ?? ''}';
    final detail = <String, dynamic>{...invoice};
    if (orderId.isNotEmpty) {
      try {
        detail.addAll(await _repo.loadInvoiceDetail(orderId));
      } catch (_) {}
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _InvoiceDetailsDialog(
        invoice: detail,
        invoiceNumber: _invoiceNumber(detail),
        dateLabel: _dateLabel(detail['issued_at']),
        branchName: _invoiceBranch(detail),
        invoiceType: _invoiceType(detail),
        documentStatusLabel: _documentStatusLabel(detail['document_status']),
        documentStatusColor: _documentStatusColor(detail['document_status']),
        formatMoney: _money,
        onDownload: '${detail['document_status']}' == 'ready'
            ? () => _downloadInvoice(detail)
            : null,
        onDownloadXml: '${detail['document_status']}' == 'ready' &&
                (detail['invoice_type'] == 'standard' ||
                    detail['invoice_type'] == 'simplified')
            ? () => _downloadInvoiceXml(detail)
            : null,
      ),
    );
  }

  Widget _reportView() {
    final totals = _branchTotals();
    final reconciliation = _report['reconciliation'] is Map
        ? Map<String, dynamic>.from(_report['reconciliation'] as Map)
        : const <String, dynamic>{};
    final orders = reconciliation['orders'] is Map
        ? Map<String, dynamic>.from(reconciliation['orders'] as Map)
        : const <String, dynamic>{};
    final payments = reconciliation['refunds'] is Map
        ? Map<String, dynamic>.from(reconciliation['refunds'] as Map)
        : const <String, dynamic>{};
    final adjustments = reconciliation['adjustments'] is Map
        ? Map<String, dynamic>.from(reconciliation['adjustments'] as Map)
        : const <String, dynamic>{};
    final netSales = reconciliation['net_sales'] is Map
        ? Map<String, dynamic>.from(reconciliation['net_sales'] as Map)
        : const <String, dynamic>{};
    final documents = reconciliation['invoice_documents'] is Map
        ? Map<String, dynamic>.from(reconciliation['invoice_documents'] as Map)
        : const <String, dynamic>{};
    final mismatches = reconciliation['payment_invoice_mismatches'] is List
        ? reconciliation['payment_invoice_mismatches'] as List
        : const [];
    final treatments = reconciliation['vat_by_treatment'] is List
        ? reconciliation['vat_by_treatment'] as List
        : const [];
    final invoiceCount = totals.fold<num>(
      0,
      (sum, row) => sum + _number(row['invoice_count']),
    );
    final grossSales = totals.fold<num>(
      0,
      (sum, row) =>
          sum + _firstNumber(row, ['gross_sales', 'total', 'gross_total']),
    );
    final taxableBase = totals.fold<num>(
      0,
      (sum, row) => sum + _number(row['taxable_base']),
    );
    final vatTotal = totals.fold<num>(
      0,
      (sum, row) => sum + _firstNumber(row, ['vat_amount', 'tax_amount']),
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        AdminDirectoryPanel(
          child: Row(
            children: [
              Container(
                width: AppSizes.px44,
                height: AppSizes.px44,
                decoration: BoxDecoration(
                  color: AppColor.primaryColor.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                alignment: Alignment.center,
                child: const AppIcon(
                  AppIcons.chartLineData01,
                  size: 20,
                  color: AppColor.primaryColor,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.financeTaxSummary,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      S.financeTaxSummaryDescription,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _metricGrid([
          _summaryMetric(
            AppIcons.invoice01,
            S.financeInvoiceCount,
            invoiceCount,
          ),
          _summaryMetric(
            AppIcons.money01,
            S.financeGrossSales,
            grossSales,
            money: true,
          ),
          _summaryMetric(
            AppIcons.coins01,
            S.financeTaxableBase,
            taxableBase,
            money: true,
          ),
          _summaryMetric(AppIcons.percent, S.financeVat, vatTotal, money: true),
        ]),
        const SizedBox(height: AppSpacing.md),
        _sectionHeading(S.financeInvoicesByBranch, AppIcons.location01),
        const SizedBox(height: AppSpacing.xs),
        if (totals.isEmpty)
          AdminDirectoryPanel(
            child: AdminEmptyState(
              icon: AppIcons.invoice01,
              message: S.financeNoInvoices,
            ),
          )
        else
          for (final row in totals) _branchSummaryCard(row),
        if (reconciliation.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _sectionHeading(S.financeReconciliation, AppIcons.checkmarkBadge01),
          const SizedBox(height: AppSpacing.xs),
          _metricGrid([
            _summaryMetric(
              AppIcons.checkmarkBadge01,
              S.financePaidOrders,
              orders['paid_count'],
            ),
            _summaryMetric(
              AppIcons.money01,
              S.financePaidOrderValue,
              orders['paid_total'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.alert01,
              S.financeMissingInvoices,
              orders['missing_invoice_count'],
            ),
            _summaryMetric(
              AppIcons.note01,
              S.financeDocumentsUnavailable,
              documents['not_ready_count'],
            ),
            _summaryMetric(
              AppIcons.exchange01,
              S.financePaymentMismatches,
              mismatches.length,
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          _sectionHeading(S.financeRefundReconciliation, AppIcons.cash01),
          const SizedBox(height: AppSpacing.xs),
          _metricGrid([
            _summaryMetric(
              AppIcons.cash01,
              S.financeRefundRequested,
              payments['requested_amount'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.checkmarkBadge01,
              S.financeRefundConfirmed,
              payments['confirmed_amount'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.loading03,
              S.financeRefundPending,
              payments['pending_count'],
            ),
            _summaryMetric(
              AppIcons.alert01,
              S.financeRefundFailed,
              payments['failed_count'],
            ),
            _summaryMetric(
              AppIcons.checkmarkCircle01,
              S.financeFullRefunds,
              payments['fully_refunded_payment_count'],
            ),
            _summaryMetric(
              AppIcons.exchange01,
              S.financePartialRefunds,
              payments['partially_refunded_payment_count'],
            ),
            _summaryMetric(
              AppIcons.money01,
              S.financeRefundable,
              payments['remaining_refundable_balance'],
              money: true,
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          _sectionHeading(S.financeAdjustments, AppIcons.note01),
          const SizedBox(height: AppSpacing.xs),
          _metricGrid([
            _summaryMetric(
              AppIcons.arrowDownLeft01,
              S.financeCreditNotes,
              adjustments['credit_note_amount'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.percent,
              '${S.financeCreditNotes} · ${S.financeVat}',
              adjustments['credit_note_vat'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.arrowUpRight01,
              S.financeDebitNotes,
              adjustments['debit_note_amount'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.percent,
              '${S.financeDebitNotes} · ${S.financeVat}',
              adjustments['debit_note_vat'],
              money: true,
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          _sectionHeading(S.financeNetSales, AppIcons.chartLineData01),
          const SizedBox(height: AppSpacing.xs),
          _metricGrid([
            _summaryMetric(
              AppIcons.money01,
              S.financeInvoiceGrossTotal,
              netSales['invoice_gross'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.coins01,
              S.financeTaxableBase,
              netSales['net_taxable_sales'],
              money: true,
            ),
            _summaryMetric(
              AppIcons.percent,
              S.financeVat,
              netSales['net_vat'],
              money: true,
            ),
          ]),
          if (treatments.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _sectionHeading(S.financeTaxTreatment, AppIcons.percent),
            const SizedBox(height: AppSpacing.xs),
            _metricGrid([
              for (final treatment in treatments)
                if (treatment is Map)
                  _summaryMetric(
                    AppIcons.invoice01,
                    _taxTreatmentLabel('${treatment['tax_treatment'] ?? ''}'),
                    treatment['invoice_count'],
                  ),
              for (final treatment in treatments)
                if (treatment is Map)
                  _summaryMetric(
                    AppIcons.coins01,
                    '${_taxTreatmentLabel('${treatment['tax_treatment'] ?? ''}')} · ${S.financeTaxableBase}',
                    treatment['taxable_base'],
                    money: true,
                  ),
              for (final treatment in treatments)
                if (treatment is Map)
                  _summaryMetric(
                    AppIcons.percent,
                    '${_taxTreatmentLabel('${treatment['tax_treatment'] ?? ''}')} · ${S.financeVat}',
                    treatment['vat_amount'],
                    money: true,
                  ),
            ]),
          ],
        ],
      ],
    );
  }

  num _number(Object? value) =>
      value is num ? value : num.tryParse('$value') ?? 0;

  num _firstNumber(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      if (row[key] != null) return _number(row[key]);
    }
    return 0;
  }

  Widget _summaryMetric(
    IconData icon,
    String label,
    Object? value, {
    bool money = false,
  }) => _InvoiceMetricCard(
    icon: icon,
    label: label,
    value: money
        ? _money(value)
        : localizeDigits(formatCount(_number(value).round())),
    money: money,
  );

  Widget _metricGrid(List<Widget> metrics) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 1200
          ? 4
          : constraints.maxWidth >= 700
          ? 2
          : 1;
      const spacing = AppSpacing.sm;
      final width = (constraints.maxWidth - (columns - 1) * spacing) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final metric in metrics) SizedBox(width: width, child: metric),
        ],
      );
    },
  );

  Widget _sectionHeading(String title, IconData icon) => Padding(
    padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
    child: Row(
      children: [
        AppIcon(icon, size: 18, color: AppColor.primaryColor),
        const SizedBox(width: AppSpacing.xs),
        Text(title, style: Theme.of(context).textTheme.titleSmall),
      ],
    ),
  );

  Widget _branchSummaryCard(Map<String, dynamic> row) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _branchName('${row['branch_id'] ?? ''}'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              AdminStatusBadge(
                label:
                    '${localizeDigits(formatCount(_number(row['invoice_count']).round()))} ${S.financeInvoices}',
                color: AppColor.primaryColor,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.sm,
            children: [
              _SummaryAmount(
                label: S.financeGrossSales,
                amount: _firstNumber(row, [
                  'gross_sales',
                  'total',
                  'gross_total',
                ]),
                formatMoney: _money,
              ),
              _SummaryAmount(
                label: S.financeTaxableBase,
                amount: row['taxable_base'],
                formatMoney: _money,
              ),
              _SummaryAmount(
                label: S.financeVat,
                amount: _firstNumber(row, ['vat_amount', 'tax_amount']),
                formatMoney: _money,
              ),
              _SummaryAmount(
                label: S.financeAdjustments,
                amount: row['adjustment_amount'],
                formatMoney: _money,
              ),
              _SummaryAmount(
                label: S.financeSuccessfulRefunds,
                amount: row['successful_refunds'],
                formatMoney: _money,
              ),
              _SummaryAmount(
                label: S.financeNetSales,
                amount: row['net_after_adjustments'],
                formatMoney: _money,
                emphasized: true,
              ),
            ],
          ),
        ],
      ),
    ),
  );

  String _taxTreatmentLabel(String treatment) => switch (treatment) {
    'registered' => S.financeRegistered,
    'unregistered' => S.financeNotRegistered,
    'unconfigured' => S.financeUnconfigured,
    '' => S.financeTaxTreatment,
    _ => treatment,
  };

  Widget _settingsView() => ListView(
    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
    children: [
      AdminDirectoryPanel(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final icon = Container(
              width: AppSizes.px44,
              height: AppSizes.px44,
              decoration: BoxDecoration(
                color: AppColor.primaryColor.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              alignment: Alignment.center,
              child: const AppIcon(
                AppIcons.shield01,
                size: 20,
                color: AppColor.primaryColor,
              ),
            );
            final title = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.financeTaxSettings,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  S.financeTaxSettingsDescription,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
            final editButton = OutlinedButton.icon(
              onPressed: _save,
              icon: const AppIcon(AppIcons.edit01, size: 17),
              label: Text(S.financeEditTaxSettings),
            );

            if (constraints.maxWidth < 700) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      icon,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: title),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: editButton,
                  ),
                ],
              );
            }

            return Row(
              children: [
                icon,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: title),
                const SizedBox(width: AppSpacing.sm),
                editButton,
              ],
            );
          },
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      _metricGrid([
        _InvoiceMetricCard(
          icon: AppIcons.shield01,
          label: S.financeRegistrationStatus,
          value: switch (_status) {
            'registered' => S.financeRegistered,
            'unregistered' => S.financeNotRegistered,
            _ => S.financeUnconfigured,
          },
        ),
        _InvoiceMetricCard(
          icon: AppIcons.percent,
          label: S.financeTaxRate,
          value: '${localizeDigits(formatAmount(_rate))}%',
        ),
        _InvoiceMetricCard(
          icon: AppIcons.money01,
          label: S.financeTaxIncluded,
          value: _included ? S.yes : S.no,
        ),
        _InvoiceMetricCard(
          icon: AppIcons.deliveryTruck01,
          label: S.financeDeliveryTaxable,
          value: _deliveryTaxable ? S.yes : S.no,
        ),
      ]),
      const SizedBox(height: AppSpacing.sm),
      AdminDirectoryPanel(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final description = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.taxProductAssignments,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  _productTaxWorkspace.isEmpty
                      ? S.taxProductsUnavailable
                      : S.taxProductAssignmentsDescription,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
            final action = OutlinedButton.icon(
              key: const Key('tax-product-classifications'),
              onPressed: _editProductTaxAssignments,
              icon: const AppIcon(AppIcons.percent, size: 17),
              label: Text(S.taxProductAssignments),
            );
            if (constraints.maxWidth < 700) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  description,
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: action,
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: description),
                const SizedBox(width: AppSpacing.sm),
                action,
              ],
            );
          },
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      AdminDirectoryPanel(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(AppIcons.shield01, color: AppColor.adminWarning),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    S.taxSubscriptionInvoicingTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    S.taxSubscriptionInvoicingBlocked,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _InvoiceMetricCard extends StatelessWidget {
  const _InvoiceMetricCard({
    required this.icon,
    required this.label,
    required this.value,
    this.money = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool money;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: AppSizes.px40,
              height: AppSizes.px40,
              decoration: BoxDecoration(
                color: AppColor.primaryColor.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              alignment: Alignment.center,
              child: AppIcon(icon, size: 19, color: AppColor.primaryColor),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        ),
                      ),
                      if (money) ...[
                        const SizedBox(width: AppSpacing.xs),
                        const CurrencyIcon(size: 14),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryAmount extends StatelessWidget {
  const _SummaryAmount({
    required this.label,
    required this.amount,
    required this.formatMoney,
    this.emphasized = false,
  });

  final String label;
  final Object? amount;
  final String Function(Object?) formatMoney;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 150,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xxs),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                formatMoney(amount),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: emphasized
                    ? Theme.of(context).textTheme.titleSmall
                    : Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const CurrencyIcon(size: 14),
          ],
        ),
      ],
    ),
  );
}

class _InvoiceCardAmount extends StatelessWidget {
  const _InvoiceCardAmount({required this.label, required this.amount});
  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: AppSpacing.xxs),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(amount, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(width: AppSpacing.xs),
          const CurrencyIcon(size: 13),
        ],
      ),
    ],
  );
}

class _InvoiceDetailsDialog extends StatelessWidget {
  const _InvoiceDetailsDialog({
    required this.invoice,
    required this.invoiceNumber,
    required this.dateLabel,
    required this.branchName,
    required this.invoiceType,
    required this.documentStatusLabel,
    required this.documentStatusColor,
    required this.formatMoney,
    required this.onDownload,
    required this.onDownloadXml,
  });

  final Map<String, dynamic> invoice;
  final String invoiceNumber;
  final String dateLabel;
  final String branchName;
  final String invoiceType;
  final String documentStatusLabel;
  final Color documentStatusColor;
  final String Function(Object?) formatMoney;
  final VoidCallback? onDownload;
  final VoidCallback? onDownloadXml;

  Map<String, dynamic> _map(Object? value) => value is Map
      ? Map<String, dynamic>.from(value)
      : const <String, dynamic>{};

  Widget _info(String label, String value, BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        end: AppSpacing.sm,
        bottom: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value.isEmpty ? '—' : value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    ),
  );

  Widget _party(
    String title,
    Map<String, dynamic> party,
    BuildContext context,
  ) {
    final name =
        '${party['name'] ?? party['name_ar'] ?? party['name_en'] ?? '—'}';
    final details = [party['email'], party['phone']]
        .where((value) => value != null && '$value'.trim().isNotEmpty)
        .map((value) => '$value')
        .join(' · ');
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(name, style: Theme.of(context).textTheme.bodyMedium),
              if (details.isNotEmpty)
                Text(details, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _map(invoice['snapshot']);
    final buyer = _map(snapshot['buyer']);
    final seller = _map(snapshot['seller']);
    final lines = snapshot['lines'] is List
        ? snapshot['lines'] as List
        : const [];
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * .82;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      actionsPadding: const EdgeInsets.all(AppSpacing.md),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(S.financeInvoiceDetails),
                const SizedBox(height: AppSpacing.xxs),
                Text(invoiceNumber, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          AdminStatusBadge(
            label: documentStatusLabel,
            color: documentStatusColor,
          ),
        ],
      ),
      content: SizedBox(
        width: 900,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminDirectoryPanel(
                  child: Wrap(
                    children: [
                      _info(S.financeDate, dateLabel, context),
                      _info(S.financeBranch, branchName, context),
                      _info(S.financeInvoiceType, invoiceType, context),
                      _info(
                        S.financeOrderNumber,
                        '${_map(snapshot['source'])['order_number'] ?? '—'}',
                        context,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _party(S.financeSeller, seller, context),
                    const SizedBox(width: AppSpacing.sm),
                    _party(S.financeBuyer, buyer, context),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(S.financeItems, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                AdminDirectoryPanel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Text(
                                S.productName,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                S.financeQuantity,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                S.financeUnitPrice,
                                textAlign: TextAlign.end,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                S.financeLineTotal,
                                textAlign: TextAlign.end,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      for (final raw in lines)
                        if (raw is Map)
                          _InvoiceLineRow(
                            line: Map<String, dynamic>.from(raw),
                            formatMoney: formatMoney,
                          ),
                      if (lines.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text(S.financeNoInvoices),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SizedBox(
                    width: 360,
                    child: Column(
                      children: [
                        _InvoiceAmountRow(
                          label: S.financeSubtotal,
                          amount: snapshot['subtotal'],
                          formatMoney: formatMoney,
                        ),
                        _InvoiceAmountRow(
                          label: S.financeDiscountTotal,
                          amount: snapshot['discount_total'],
                          formatMoney: formatMoney,
                        ),
                        _InvoiceAmountRow(
                          label: S.financeDeliveryFee,
                          amount: snapshot['delivery_fee'],
                          formatMoney: formatMoney,
                        ),
                        _InvoiceAmountRow(
                          label: S.financeTaxableBase,
                          amount: snapshot['taxable_base'],
                          formatMoney: formatMoney,
                        ),
                        _InvoiceAmountRow(
                          label: S.financeVat,
                          amount: snapshot['vat_amount'],
                          formatMoney: formatMoney,
                        ),
                        const Divider(),
                        _InvoiceAmountRow(
                          label: S.financeTotal,
                          amount: snapshot['grand_total'],
                          formatMoney: formatMoney,
                          emphasized: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.close),
            ),
            if (onDownloadXml != null)
              OutlinedButton.icon(
                onPressed: onDownloadXml,
                icon: const AppIcon(AppIcons.download01, size: 17),
                label: Text(S.financeDownloadXml),
              ),
            FilledButton.icon(
              onPressed: onDownload,
              icon: const AppIcon(AppIcons.download01, size: 17),
              label: Text(S.financeDownloadInvoice),
            ),
          ],
        ),
      ],
    );
  }
}

class _InvoiceLineRow extends StatelessWidget {
  const _InvoiceLineRow({required this.line, required this.formatMoney});
  final Map<String, dynamic> line;
  final String Function(Object?) formatMoney;

  @override
  Widget build(BuildContext context) {
    final arabic = AppLocale.instance.isArabic;
    final name =
        '${line[arabic ? 'name_ar' : 'name_en'] ?? line[arabic ? 'name_en' : 'name_ar'] ?? line['product_name'] ?? line['name'] ?? '—'}';
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            child: Text(
              '${S.financeQuantity}: ${line['quantity'] ?? 1}',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              formatMoney(line['unit_price']),
              textAlign: TextAlign.end,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              formatMoney(line['line_total']),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _InvoiceAmountRow extends StatelessWidget {
  const _InvoiceAmountRow({
    required this.label,
    required this.amount,
    required this.formatMoney,
    this.emphasized = false,
  });
  final String label;
  final Object? amount;
  final String Function(Object?) formatMoney;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasized ? Theme.of(context).textTheme.titleSmall : null,
          ),
        ),
        Text(
          formatMoney(amount),
          style: emphasized ? Theme.of(context).textTheme.titleSmall : null,
        ),
        const SizedBox(width: AppSpacing.xs),
        const CurrencyIcon(size: 14),
      ],
    ),
  );
}
