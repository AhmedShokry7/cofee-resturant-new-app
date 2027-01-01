import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';
import 'package:admin_app/features/pos/data/pos_device_identity.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class ZatcaWorkspacePanel extends StatefulWidget {
  const ZatcaWorkspacePanel({
    super.key,
    required this.canManage,
    this.canApprovePolicies = false,
    this.repository,
  });
  final bool canManage;
  final bool canApprovePolicies;
  final TaxInvoiceRepository? repository;

  @override
  State<ZatcaWorkspacePanel> createState() => _ZatcaWorkspacePanelState();
}

class _ZatcaWorkspacePanelState extends State<ZatcaWorkspacePanel> {
  late final _repository = widget.repository ?? TaxInvoiceRepository();
  List<Map<String, dynamic>> _branches = [];
  String? _branchId;
  String? _status;
  bool _loading = true;
  Map<String, dynamic> _subscriptionFiscal = const {};
  bool _subscriptionLoading = false;
  String? _subscriptionError;

  Map<String, dynamic>? get _branch {
    for (final branch in _branches) {
      if (branch['id'] == _branchId) return branch;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final values = await _repository.loadZatcaWorkspace(branchId: _branchId);
      if (!mounted) return;
      setState(() {
        _branches = values;
        _branchId ??= values.isEmpty ? null : values.first['id'] as String?;
        if (_branchId != null && !values.any((x) => x['id'] == _branchId)) {
          _branchId = values.isEmpty ? null : values.first['id'] as String?;
        }
      });
      await _loadSubscriptionFiscalWorkspace(_branchId);
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaLoadFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSubscriptionFiscalWorkspace(String? branchId) async {
    if (branchId == null || branchId.isEmpty) return;
    setState(() {
      _subscriptionLoading = true;
      _subscriptionError = null;
    });
    try {
      final workspace = await _repository.loadSubscriptionFiscalWorkspace(
        branchId,
      );
      if (!mounted || branchId != _branchId) return;
      setState(() => _subscriptionFiscal = workspace);
    } catch (_) {
      if (mounted && branchId == _branchId) {
        setState(() => _subscriptionError = S.zatcaSubscriptionLoadFailed);
      }
    } finally {
      if (mounted && branchId == _branchId) {
        setState(() => _subscriptionLoading = false);
      }
    }
  }

  Future<void> _selectBranch(String? branchId) async {
    if (branchId == null || branchId == _branchId) return;
    setState(() {
      _branchId = branchId;
      _subscriptionFiscal = const {};
    });
    await _loadSubscriptionFiscalWorkspace(branchId);
  }

  @override
  Widget build(BuildContext context) {
    final branch = _branch;
    if (_loading && branch == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_status != null && branch == null) {
      return AdminInlineError(message: _status!, onRetry: _load);
    }
    if (branch == null) return Center(child: Text(S.zatcaNoBranches));
    final units = (branch['units'] as List? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (units.isEmpty && branch['unit'] is Map) {
      units.add(Map<String, dynamic>.from(branch['unit'] as Map));
    }
    final unit = units.cast<Map<String, dynamic>?>().firstWhere(
      (item) => item?['is_default'] == true,
      orElse: () => units.isEmpty ? null : units.first,
    );
    final counts = branch['invoice_counts'] is Map
        ? Map<String, dynamic>.from(branch['invoice_counts'] as Map)
        : <String, dynamic>{};
    final invoices = (branch['invoices'] as List? ?? const [])
        .whereType<Map>()
        .map((x) => Map<String, dynamic>.from(x))
        .toList();
    final audit = (branch['audit'] as List? ?? const [])
        .whereType<Map>()
        .map((x) => Map<String, dynamic>.from(x))
        .toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        S.zatcaTitle,
                        style: TextStyle(
                          color: adminHeadingColor(Theme.of(context)),
                          fontSize: AppFontSizes.size20,
                          fontWeight: AppFontWeights.bold,
                        ),
                      ),
                      Text(
                        S.zatcaSubtitle,
                        style: TextStyle(
                          color: adminMutedColor(Theme.of(context)),
                          fontSize: AppFontSizes.size11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: S.refresh,
                  onPressed: _load,
                  icon: const AppIcon(AppIcons.refresh, size: AppSizes.px18),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _card(
              child: DropdownButtonFormField<String>(
                key: const Key('zatca-branch'),
                initialValue: _branchId,
                decoration: InputDecoration(
                  labelText: S.zatcaBranch,
                  border: InputBorder.none,
                ),
                items: [
                  for (final item in _branches)
                    DropdownMenuItem(
                      value: item['id'] as String,
                      child: Text(
                        item[AppLocale.instance.language == AppLanguage.arabic
                                    ? 'name_ar'
                                    : 'name_en']
                                ?.toString() ??
                            item['code'].toString(),
                      ),
                    ),
                ],
                onChanged: _selectBranch,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _readiness(branch, unit),
            const SizedBox(height: AppSpacing.md),
            _summary(counts),
            if ((branch['alerts'] as num? ?? 0) > 0) ...[
              const SizedBox(height: AppSpacing.sm),
              _alerts(branch['alert_details'] as List? ?? const []),
            ],
            const SizedBox(height: AppSpacing.md),
            _profile(branch),
            const SizedBox(height: AppSpacing.md),
            _units(branch, units),
            const SizedBox(height: AppSpacing.md),
            _subscriptionFiscalSection(),
            const SizedBox(height: AppSpacing.md),
            _invoiceList(invoices),
            const SizedBox(height: AppSpacing.md),
            _auditList(audit),
          ],
        ),
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
    padding: const EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: adminCardBorderColor(Theme.of(context))),
    ),
    child: child,
  );

  Widget _readiness(Map<String, dynamic> branch, Map<String, dynamic>? unit) {
    final nationalAddress = branch['national_address'] is Map
        ? branch['national_address'] as Map
        : const {};
    final profileReady =
        [
          'legal_name',
          'vat_number',
          'commercial_registration_number',
          'business_activity',
        ].every(
          (key) =>
              branch[key] != null && branch[key].toString().trim().isNotEmpty,
        );
    final addressReady =
        [
          'street',
          'district',
          'city',
          'buildingNumber',
          'additionalNumber',
          'postalCode',
        ].every(
          (key) => nationalAddress[key]?.toString().trim().isNotEmpty == true,
        );
    final ready = profileReady && addressReady;
    final active = unit?['active'] == true;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  S.zatcaReadiness,
                  style: TextStyle(
                    fontSize: AppFontSizes.size14,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              AdminStatusBadge(
                label: active && unit?['environment'] == 'simulation'
                    ? S.zatcaSimulationReady
                    : active
                    ? S.zatcaConnected
                    : ready
                    ? S.zatcaReady
                    : S.zatcaSetupRequired,
                color: active
                    ? AppColor.adminAccent
                    : profileReady
                    ? AppColor.adminWarning
                    : AppColor.errorColor,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LinearProgressIndicator(
            value: active
                ? 1
                : ready
                ? .75
                : .25,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            active && unit?['environment'] == 'simulation'
                ? S.zatcaSimulationOwnerOnly
                : active
                ? S.zatcaReadyDetails
                : S.zatcaCompleteProfile,
          ),
          if (widget.canManage && unit?['environment'] != 'production')
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const Key('zatca-onboard'),
                onPressed: () => _wizard(branch, unit),
                icon: const AppIcon(AppIcons.arrowRight01, size: AppSizes.px16),
                label: Text(
                  unit?['onboarding_status'] == 'onboarded'
                      ? S.zatcaRenew
                      : S.zatcaStart,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summary(Map<String, dynamic> counts) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth < AppDimensions.formMaxWidth
          ? (constraints.maxWidth - AppSpacing.sm) / 2
          : (constraints.maxWidth - AppSpacing.sm * 3) / 4;
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          _count(
            width,
            S.zatcaPending,
            counts['pending'],
            AppColor.adminWarning,
          ),
          _count(
            width,
            S.zatcaReported,
            counts['reported'],
            AppColor.adminAccent,
          ),
          _count(
            width,
            S.zatcaCleared,
            counts['cleared'],
            AppColor.adminAccent,
          ),
          _count(
            width,
            S.zatcaNeedsReview,
            (counts['review'] ?? 0) + (counts['rejected'] ?? 0),
            AppColor.errorColor,
          ),
        ],
      );
    },
  );

  Widget _count(double width, String label, Object? count, Color color) =>
      SizedBox(
        width: width,
        child: _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count?.toString() ?? '0',
                style: TextStyle(
                  fontSize: AppFontSizes.size20,
                  fontWeight: AppFontWeights.bold,
                  color: color,
                ),
              ),
              Text(label, style: TextStyle(fontSize: AppFontSizes.size10_5)),
            ],
          ),
        ),
      );

  List<Map<String, dynamic>> _maps(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : const [];

  Widget _subscriptionFiscalSection() {
    final policies = _maps(_subscriptionFiscal['policies']);
    final events = _maps(_subscriptionFiscal['events']);
    final plans = _maps(_subscriptionFiscal['plans']);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(S.zatcaSubscriptionsTitle),
          const SizedBox(height: AppSpacing.xs),
          Text(S.zatcaSubscriptionsHelp),
          if (_subscriptionLoading) ...[
            const SizedBox(height: AppSpacing.md),
            const LinearProgressIndicator(),
          ],
          if (_subscriptionError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AdminInlineError(
              message: _subscriptionError!,
              onRetry: () => _loadSubscriptionFiscalWorkspace(_branchId),
            ),
          ],
          if (widget.canManage && plans.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                key: const Key('zatca-subscription-add-policy'),
                onPressed: _subscriptionLoading
                    ? null
                    : _createSubscriptionPolicy,
                icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
                label: Text(S.zatcaSubscriptionAddPolicy),
              ),
            ),
          ],
          if (plans.isEmpty && !_subscriptionLoading)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Text(S.zatcaSubscriptionNoPlans),
            ),
          for (final policy in policies) ...[
            const Divider(height: AppSpacing.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocale.instance.language == AppLanguage.arabic
                            ? '${policy['plan_name_ar'] ?? policy['plan_name_en'] ?? ''}'
                            : '${policy['plan_name_en'] ?? policy['plan_name_ar'] ?? ''}',
                        style: TextStyle(fontWeight: AppFontWeights.bold),
                      ),
                      Text(
                        '${policy['environment']} · ${policy['event_kind']} · '
                        '${policy['category_code']} ${policy['rate']}% · '
                        '${policy['tax_included'] == true ? S.zatcaSubscriptionIncluded : S.zatcaSubscriptionExclusive}',
                      ),
                    ],
                  ),
                ),
                AdminStatusBadge(
                  label: '${policy['approval_status'] ?? ''}',
                  color: policy['approval_status'] == 'approved'
                      ? AppColor.adminAccent
                      : AppColor.adminWarning,
                ),
              ],
            ),
            if (policy['approval_status'] == 'draft') ...[
              const SizedBox(height: AppSpacing.xs),
              Text(S.zatcaSubscriptionApprovalNeeded),
              if (widget.canApprovePolicies)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    key: Key('zatca-subscription-approve-${policy['id']}'),
                    onPressed: () =>
                        _approveSubscriptionPolicy('${policy['id']}'),
                    icon: const AppIcon(
                      AppIcons.checkmarkBadge01,
                      size: AppSizes.px16,
                    ),
                    label: Text(S.zatcaSubscriptionApprove),
                  ),
                ),
            ],
          ],
          if (events.isNotEmpty) ...[
            const Divider(height: AppSpacing.xl),
            _heading(S.zatcaSubscriptionEvents),
            for (final event in events)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${event['event_kind'] ?? ''} · ${event['status'] ?? ''}',
                  style: TextStyle(fontWeight: AppFontWeights.bold),
                ),
                subtitle: Text(
                  [
                        event['environment'],
                        event['error_code'],
                        event['paid_amount'],
                      ]
                      .where((value) => value != null && '$value'.isNotEmpty)
                      .join(' · '),
                ),
                trailing:
                    widget.canManage &&
                        [
                          'policy_pending',
                          'route_pending',
                          'seller_pending',
                          'buyer_pending',
                        ].contains(event['status'])
                    ? TextButton(
                        key: Key('zatca-subscription-retry-${event['id']}'),
                        onPressed: () =>
                            _retrySubscriptionEvent('${event['id']}'),
                        child: Text(S.zatcaSubscriptionRetry),
                      )
                    : null,
              ),
          ],
        ],
      ),
    );
  }

  Future<Map<String, dynamic>?> _subscriptionPolicyInput(
    List<Map<String, dynamic>> plans,
  ) => showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _SubscriptionPolicyDialog(plans: plans),
  );

  Future<void> _createSubscriptionPolicy() async {
    final branchId = _branchId;
    final plans = _maps(_subscriptionFiscal['plans']);
    if (branchId == null || plans.isEmpty) return;
    final input = await _subscriptionPolicyInput(plans);
    if (input == null || !mounted) return;
    try {
      await _repository.saveSubscriptionTaxPolicy(
        planId: input['plan_id'] as String,
        branchId: branchId,
        environment: input['environment'] as String,
        eventKind: input['event_kind'] as String,
        categoryCode: input['category_code'] as String,
        rate: input['rate'] as double,
        reasonCode: (input['reason_code'] as String).isEmpty
            ? null
            : input['reason_code'] as String,
        reasonText: (input['reason_text'] as String).isEmpty
            ? null
            : input['reason_text'] as String,
        taxIncluded: input['tax_included'] as bool,
      );
      await _loadSubscriptionFiscalWorkspace(branchId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.zatcaSubscriptionActionFailed)),
        );
      }
    }
  }

  Future<void> _approveSubscriptionPolicy(String policyId) async {
    try {
      final value = await showDialog<String>(
        context: context,
        builder: (_) => const _SubscriptionPolicyApprovalDialog(),
      );
      if (value == null || !mounted) return;
      await _repository.approveSubscriptionTaxPolicy(
        policyId: policyId,
        advisorApprovalReference: value,
      );
      await _loadSubscriptionFiscalWorkspace(_branchId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.zatcaSubscriptionActionFailed)),
        );
      }
    }
  }

  Future<void> _retrySubscriptionEvent(String eventId) async {
    final branchId = _branchId;
    if (branchId == null) return;
    try {
      await _repository.retrySubscriptionFiscalEvent(eventId);
      await _loadSubscriptionFiscalWorkspace(branchId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(S.zatcaSubscriptionActionFailed)),
        );
      }
    }
  }

  Widget _profile(Map<String, dynamic> branch) {
    final address = branch['national_address'] is Map
        ? Map<String, dynamic>.from(branch['national_address'] as Map)
        : <String, dynamic>{};
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(S.zatcaEstablishment),
          _detail(S.companyName, branch['legal_name']),
          _detail(S.zatcaVat, branch['vat_number']),
          _detail(
            S.zatcaCommercialRegistration,
            branch['commercial_registration_number'],
          ),
          _detail(
            S.companyAddress,
            address.isEmpty
                ? branch['address']
                : [
                    address['street'],
                    address['district'],
                    address['city'],
                    address['buildingNumber'],
                    address['additionalNumber'],
                    address['postalCode'],
                  ].whereType<String>().join(' · '),
          ),
          _detail(S.zatcaBusinessActivity, branch['business_activity']),
          if (widget.canManage)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                key: const Key('zatca-profile'),
                onPressed: () => _editProfile(branch),
                icon: const AppIcon(AppIcons.settings01, size: AppSizes.px16),
                label: Text(S.edit),
              ),
            ),
        ],
      ),
    );
  }

  Widget _units(
    Map<String, dynamic> branch,
    List<Map<String, dynamic>> units,
  ) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _heading(S.zatcaSolutionUnit)),
            if (widget.canManage)
              TextButton.icon(
                key: const Key('zatca-register-unit'),
                onPressed: () => _wizard(branch, null),
                icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
                label: Text(S.zatcaRegisterUnit),
              ),
          ],
        ),
        if (units.isEmpty) Text(S.zatcaNoUnit),
        for (final unit in units) ...[
          if (units.length > 1) const Divider(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AdminStatusBadge(
                label: unit['onboarding_status'].toString(),
                color: AppColor.adminAccent,
              ),
              AdminStatusBadge(
                label: unit['environment'].toString().toUpperCase(),
                color: unit['environment'] == 'production'
                    ? AppColor.errorColor
                    : AppColor.adminAccent,
              ),
            ],
          ),
          _detail(S.zatcaCommonName, unit['common_name']),
          _detail(S.zatcaSerialNumber, unit['serial_number']),
          _detail(S.zatcaCertificateExpiry, unit['certificate_expires_at']),
          _detail(
            S.zatcaCompliance,
            unit['certificate_status'] == 'valid'
                ? S.zatcaCertificateValid
                : unit['certificate_status'] == 'expiring'
                ? S.zatcaCertificateExpiring
                : unit['certificate_status'] == 'expired'
                ? S.zatcaCertificateExpired
                : S.zatcaCertificateMissing,
          ),
          _detail(S.zatcaLastCommunication, unit['last_communication_at']),
          _detail(S.zatcaCounter, unit['counter']),
          _detail(
            S.zatcaDevices,
            (unit['device_bindings'] as List? ?? const []).length,
          ),
          Text(S.zatcaDeviceBindingHelp),
          if (widget.canManage && unit['environment'] != 'production')
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                TextButton.icon(
                  key: Key('zatca-bind-device-${unit['id']}'),
                  onPressed: () => _bindDevice(unit['id'].toString()),
                  icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
                  label: Text(S.zatcaBindDevice),
                ),
                if (unit['active'] == true && unit['is_default'] != true)
                  TextButton(
                    key: Key('zatca-default-${unit['id']}'),
                    onPressed: () => _setDefault(unit['id'].toString()),
                    child: Text(S.zatcaSetDefault),
                  ),
                if (unit['onboarding_status'] == 'onboarded')
                  TextButton(
                    key: Key('zatca-renew-${unit['id']}'),
                    onPressed: () => _wizard(branch, unit),
                    child: Text(S.zatcaRenew),
                  ),
                if (unit['active'] == true &&
                    unit['certificate_status'] != 'revoked')
                  TextButton(
                    key: Key('zatca-revoke-${unit['id']}'),
                    onPressed: () => _markRevoked(unit['id'].toString()),
                    child: Text(S.zatcaRecordRevocation),
                  ),
              ],
            ),
          if (unit['environment'] == 'production')
            Text(S.zatcaProductionBlocked),
        ],
      ],
    ),
  );

  Widget _invoiceList(List<Map<String, dynamic>> invoices) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(S.zatcaInvoiceManagement),
        for (final invoice in invoices)
          ListTile(
            key: ValueKey('zatca-invoice-${invoice['id']}'),
            contentPadding: EdgeInsets.zero,
            title: Text(invoice['number'].toString()),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_documentType(invoice['type'].toString())} · ${invoice['issued_at']}',
                ),
                for (final warning in invoice['warnings'] as List? ?? const [])
                  Text(
                    '${S.zatcaWarning}: ${warning is Map ? warning['message'] : warning}',
                  ),
                for (final error in invoice['errors'] as List? ?? const [])
                  Text(
                    '${S.zatcaErrors}: ${error is Map ? error['message'] : error}',
                    style: TextStyle(color: AppColor.errorColor),
                  ),
              ],
            ),
            trailing: Wrap(
              spacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AdminStatusBadge(
                  label: _invoiceStatus(invoice['status'].toString()),
                  color: invoice['status'] == 'rejected'
                      ? AppColor.errorColor
                      : AppColor.adminAccent,
                ),
                if (invoice['safe_retry'] == true && widget.canManage)
                  IconButton(
                    key: Key('zatca-retry-${invoice['id']}'),
                    tooltip: S.zatcaRetry,
                    onPressed: () => _retry(invoice['id'].toString()),
                    icon: const AppIcon(AppIcons.refresh, size: AppSizes.px16),
                  ),
                if (invoice['has_signed_xml'] == true ||
                    invoice['has_cleared_xml'] == true)
                  IconButton(
                    key: Key('zatca-xml-${invoice['id']}'),
                    tooltip: S.zatcaOpenXml,
                    onPressed: () => _openXml(invoice),
                    icon: const AppIcon(
                      AppIcons.invoice01,
                      size: AppSizes.px16,
                    ),
                  ),
                if (invoice['document_status'] == 'ready')
                  IconButton(
                    key: Key('zatca-pdf-${invoice['id']}'),
                    tooltip: S.zatcaDownloadPdf,
                    onPressed: () => _openPdf(
                      (invoice['document_id'] ?? invoice['id']).toString(),
                      adjustment: invoice['document_kind'] == 'adjustment',
                    ),
                    icon: const AppIcon(
                      AppIcons.download01,
                      size: AppSizes.px16,
                    ),
                  ),
                if (widget.canManage &&
                    (invoice['type'] == 'standard' ||
                        invoice['type'] == 'simplified') &&
                    ((invoice['type'] == 'standard' &&
                            invoice['status'] == 'cleared') ||
                        (invoice['type'] == 'simplified' &&
                            invoice['status'] == 'reported')))
                  IconButton(
                    key: Key('zatca-debit-${invoice['id']}'),
                    tooltip: S.zatcaIssueDebitNote,
                    onPressed: () => _issueDebitNote(invoice),
                    icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
                  ),
              ],
            ),
            isThreeLine: true,
          ),
        if (invoices.isEmpty) Text(S.zatcaNoInvoices),
      ],
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(
      text,
      style: TextStyle(
        fontSize: AppFontSizes.size14,
        fontWeight: AppFontWeights.bold,
      ),
    ),
  );

  String _invoiceStatus(String value) => switch (value) {
    'pending' || 'sending' => S.zatcaPending,
    'reported' => S.zatcaReported,
    'cleared' => S.zatcaCleared,
    'review' => S.zatcaReview,
    'rejected' => S.zatcaRejected,
    _ => S.zatcaNotConfigured,
  };

  String _documentType(String value) => switch (value) {
    'standard' => S.zatcaStandardInvoice,
    'simplified' => S.posTaxInvoiceTitle,
    'credit_note' => S.zatcaCreditNote,
    'debit_note' => S.zatcaDebitNote,
    _ => value,
  };

  String _alertLabel(String value) => switch (value) {
    'pending' || 'sending' => S.zatcaPending,
    'reported' => S.zatcaReported,
    'cleared' => S.zatcaCleared,
    'review' => S.zatcaReview,
    'rejected' => S.zatcaRejected,
    'certificate_expiring' => S.zatcaCertificateExpiring,
    'certificate_expired' => S.zatcaCertificateExpired,
    _ => S.zatcaNeedsReview,
  };

  Widget _alerts(List<dynamic> alerts) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(S.zatcaNeedsReview),
        for (final alert in alerts.whereType<Map>())
          Text(
            '${_alertLabel(alert['type']?.toString() ?? '')} · ${alert['deadline'] ?? ''}',
          ),
      ],
    ),
  );

  Widget _auditList(List<Map<String, dynamic>> events) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(S.zatcaHistory),
        if (events.isEmpty) Text(S.zatcaNoHistory),
        for (final event in events)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${event['event'] ?? S.zatcaAuditEvent} · ${event['next'] ?? ''}',
            ),
            subtitle: Text(event['at']?.toString() ?? ''),
          ),
      ],
    ),
  );

  Future<void> _retry(String id) async {
    try {
      await _repository.retryZatcaDocument(id);
      await _load();
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaLoadFailed);
    }
  }

  Future<void> _openPdf(String id, {bool adjustment = false}) async {
    try {
      final url = await _repository.signedZatcaDocument(
        id,
        adjustment: adjustment,
      );
      final uri = url == null ? null : Uri.tryParse(url);
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('unavailable');
      }
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaLoadFailed);
    }
  }

  Future<void> _openXml(Map<String, dynamic> invoice) async {
    try {
      final variant = invoice['has_cleared_xml'] == true ? 'cleared' : 'signed';
      final archived = await _repository.zatcaDocument(
        jobId: invoice['job_id'].toString(),
        variant: variant,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${S.zatcaOpenXml} · ${invoice['number']}'),
          content: SizedBox(
            width: AppDimensions.dialogWideWidth,
            height: MediaQuery.sizeOf(context).height * 0.65,
            child: SingleChildScrollView(
              child: SelectableText(
                archived['xml'].toString(),
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: AppFontSizes.size10_5),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.close),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaXmlUnavailable);
    }
  }

  Future<void> _bindDevice(String unitId) async {
    final deviceReference = await PosDeviceIdentity.current();
    if (!mounted) return;
    final values = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _DeviceDialog(initialReference: deviceReference),
    );
    if (!mounted || values == null) return;
    try {
      await _repository.bindZatcaDevice(
        unitId: unitId,
        reference: values.$1,
        label: values.$2,
      );
      await _load();
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaSaveFailed);
    }
  }

  Future<void> _setDefault(String unitId) async {
    try {
      await _repository.setDefaultZatcaUnit(unitId);
      await _load();
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaSaveFailed);
    }
  }

  Future<void> _markRevoked(String unitId) async {
    final input = await showDialog<(String, String)?>(
      context: context,
      builder: (_) => const _RevocationDialog(),
    );
    if (input == null) return;
    try {
      await _repository.markZatcaUnitRevoked(unitId: unitId, reason: input.$2);
      await _load();
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaSaveFailed);
    }
  }

  Future<void> _issueDebitNote(Map<String, dynamic> invoice) async {
    final input = await showDialog<_DebitNoteInput>(
      context: context,
      builder: (_) => const _DebitNoteDialog(),
    );
    if (input == null) return;
    try {
      final result = await _repository.issueZatcaDebitNote(
        invoiceId: invoice['invoice_id'].toString(),
        amount: input.amount,
        vatAmount: input.vatAmount,
        reason: input.reason,
      );
      if (result['id'] == null) throw StateError('debit_note_not_created');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${S.zatcaDebitNoteIssued} · ${result['adjustment_number']}',
          ),
        ),
      );
      await _load();
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaSaveFailed);
    }
  }

  Widget _detail(String label, Object? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
    child: Row(
      children: [
        Flexible(
          flex: 2,
          child: Text(label, style: TextStyle(fontSize: AppFontSizes.size11)),
        ),
        Flexible(
          flex: 3,
          child: Text(
            value?.toString() ?? S.zatcaMissing,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );

  Future<void> _editProfile(Map<String, dynamic> branch) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BranchProfileDialog(
        branch: branch,
        save: _repository.saveZatcaBranchProfile,
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _wizard(
    Map<String, dynamic> branch,
    Map<String, dynamic>? unit,
  ) async {
    final input = await showDialog<_UnitInput>(
      context: context,
      builder: (_) => _UnitDialog(branch: branch, unit: unit),
    );
    if (input == null) return;
    if (input.environment == 'production') return;
    try {
      final id = await _repository.registerZatcaUnit(
        branchId: branch['id'].toString(),
        environment: input.environment,
        commonName: input.commonName,
        serialNumber: input.serial,
        organizationUnit: input.organizationUnit,
        businessActivity: input.activity,
      );
      if (!mounted) return;
      final otp = await showDialog<String>(
        context: context,
        builder: (_) => _OtpDialog(environment: input.environment),
      );
      if (otp == null || !mounted) return;
      final result = await _repository.onboardZatcaUnit(
        unitId: id,
        environment: input.environment == 'developer'
            ? 'sandbox'
            : input.environment,
        otp: otp,
        renew:
            unit?['onboarding_status'] == 'onboarded' &&
            unit?['environment'] ==
                (input.environment == 'developer'
                    ? 'sandbox'
                    : input.environment),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${S.zatcaOnboarded} · ${result['environment']}'),
        ),
      );
      await _load();
    } catch (_) {
      if (mounted) setState(() => _status = S.zatcaOnboardingFailed);
    }
  }
}

class _UnitInput {
  const _UnitInput(
    this.environment,
    this.commonName,
    this.serial,
    this.organizationUnit,
    this.activity,
  );
  final String environment;
  final String commonName;
  final String serial;
  final String organizationUnit;
  final String activity;
}

class _UnitDialog extends StatefulWidget {
  const _UnitDialog({required this.branch, required this.unit});
  final Map<String, dynamic> branch;
  final Map<String, dynamic>? unit;
  @override
  State<_UnitDialog> createState() => _UnitDialogState();
}

class _UnitDialogState extends State<_UnitDialog> {
  final _form = GlobalKey<FormState>();
  late String _environment = switch (widget.unit?['environment']) {
    'sandbox' => 'developer',
    'simulation' => 'simulation',
    _ => 'developer',
  };
  late final _common = TextEditingController(
    text: (widget.unit?['common_name'] ?? widget.branch['code']).toString(),
  );
  late final _serial = TextEditingController(
    text: (widget.unit?['serial_number'] ?? '').toString(),
  );
  late final _org = TextEditingController(
    text: (widget.unit?['organization_unit'] ?? widget.branch['code'])
        .toString(),
  );
  late final _activity = TextEditingController(
    text:
        (widget.unit?['business_activity'] ??
                widget.branch['business_activity'] ??
                '')
            .toString(),
  );
  @override
  void dispose() {
    _common.dispose();
    _serial.dispose();
    _org.dispose();
    _activity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(S.zatcaStart),
    content: SizedBox(
      width: AppDimensions.dialogPanelWidth,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _environment,
              decoration: InputDecoration(labelText: S.zatcaEnvironment),
              items: [
                DropdownMenuItem(
                  value: 'developer',
                  child: Text(S.zatcaDeveloper),
                ),
                DropdownMenuItem(
                  value: 'simulation',
                  child: Text(S.zatcaSimulation),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _environment = value ?? 'simulation'),
            ),
            _text(_common, S.zatcaCommonName),
            _text(_serial, S.zatcaSerialNumber, serial: true),
            Text(S.zatcaSerialHelp),
            _text(_org, S.zatcaOrganizationUnit),
            _text(_activity, S.zatcaBusinessActivity),
            Text(S.zatcaProductionBlocked),
            if (_environment == 'simulation') Text(S.zatcaSimulationOwnerOnly),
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
        key: const Key('zatca-unit-save'),
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            _UnitInput(
              _environment,
              _common.text.trim(),
              _serial.text.trim(),
              _org.text.trim(),
              _activity.text.trim(),
            ),
          );
        },
        child: Text(S.nextPage),
      ),
    ],
  );

  Widget _text(
    TextEditingController controller,
    String label, {
    bool serial = false,
  }) => TextFormField(
    key: serial ? const Key('zatca-serial') : null,
    controller: controller,
    decoration: InputDecoration(labelText: label),
    validator: (value) {
      if (value == null || value.trim().isEmpty) return S.companyRequired;
      if (serial &&
          !RegExp(r'^1-[^|]+\|2-[^|]+\|3-[^|]+$').hasMatch(value.trim())) {
        return S.zatcaSerialHelp;
      }
      return null;
    },
  );
}

class _DeviceDialog extends StatefulWidget {
  const _DeviceDialog({required this.initialReference});
  final String initialReference;
  @override
  State<_DeviceDialog> createState() => _DeviceDialogState();
}

class _DeviceDialogState extends State<_DeviceDialog> {
  late final _reference = TextEditingController(text: widget.initialReference);
  late final _label = TextEditingController(
    text: 'POS ${widget.initialReference.substring(0, 8)}',
  );
  @override
  void dispose() {
    _reference.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.zatcaBindDevice),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(S.zatcaDeviceBindingHelp),
        TextField(
          key: const Key('zatca-device-reference'),
          controller: _reference,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: S.zatcaDeviceReference),
        ),
        TextField(
          key: const Key('zatca-device-label'),
          controller: _label,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: S.zatcaCommonName),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: _reference.text.trim().isEmpty || _label.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, (
                _reference.text.trim(),
                _label.text.trim(),
              )),
        child: Text(S.save),
      ),
    ],
  );
}

class _DebitNoteInput {
  const _DebitNoteInput(this.amount, this.vatAmount, this.reason);
  final double amount;
  final double vatAmount;
  final String reason;
}

class _DebitNoteDialog extends StatefulWidget {
  const _DebitNoteDialog();

  @override
  State<_DebitNoteDialog> createState() => _DebitNoteDialogState();
}

class _DebitNoteDialogState extends State<_DebitNoteDialog> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _vat = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _vat.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(S.zatcaIssueDebitNote),
    content: SizedBox(
      width: AppDimensions.dialogPanelWidth,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(S.zatcaDebitNoteHelp),
            _amountField(_amount, S.zatcaGrossAmount),
            _amountField(_vat, S.zatcaVatAmount),
            TextFormField(
              controller: _reason,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: S.zatcaReason),
              validator: (value) => value == null || value.trim().length < 3
                  ? S.companyRequired
                  : null,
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
        key: const Key('zatca-debit-submit'),
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          final amount = double.parse(_amount.text.trim());
          final vat = double.parse(_vat.text.trim());
          if (vat >= amount) return;
          Navigator.pop(
            context,
            _DebitNoteInput(amount, vat, _reason.text.trim()),
          );
        },
        child: Text(S.zatcaIssueDebitNote),
      ),
    ],
  );

  Widget _amountField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        validator: (value) {
          final amount = double.tryParse(value?.trim() ?? '');
          if (amount == null ||
              !amount.isFinite ||
              amount < 0 ||
              (label == S.zatcaGrossAmount && amount == 0)) {
            return S.zatcaInvalidAmount;
          }
          if (((amount * 100).roundToDouble() - amount * 100).abs() > 1e-7) {
            return S.zatcaInvalidAmount;
          }
          return null;
        },
      );
}

class _RevocationDialog extends StatefulWidget {
  const _RevocationDialog();

  @override
  State<_RevocationDialog> createState() => _RevocationDialogState();
}

class _RevocationDialogState extends State<_RevocationDialog> {
  final _confirmation = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _confirmation.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(S.zatcaRecordRevocation),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(S.zatcaRevocationHelp),
        TextField(
          controller: _confirmation,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: S.zatcaRevocationPhrase),
        ),
        TextField(
          controller: _reason,
          minLines: 2,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: S.zatcaReason),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed:
            _confirmation.text.trim() == 'REVOKED IN FATOORA' &&
                _reason.text.trim().length >= 3
            ? () => Navigator.pop(context, (
                _confirmation.text.trim(),
                _reason.text.trim(),
              ))
            : null,
        child: Text(S.zatcaRecordRevocation),
      ),
    ],
  );
}

class _OtpDialog extends StatefulWidget {
  const _OtpDialog({required this.environment});
  final String environment;
  @override
  State<_OtpDialog> createState() => _OtpDialogState();
}

class _OtpDialogState extends State<_OtpDialog> {
  final _controller = TextEditingController();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.zatcaOtp),
    content: TextField(
      key: const Key('zatca-otp-field'),
      controller: _controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: S.zatcaOtp,
        errorText:
            _controller.text.isNotEmpty &&
                !RegExp(r'^\d{6}$').hasMatch(_controller.text)
            ? S.zatcaOtpInvalid
            : null,
        helperText: widget.environment == 'developer'
            ? S.zatcaSandboxOtpHelp
            : S.zatcaOtpHelp,
        counterText: '',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(
        key: const Key('zatca-otp-submit'),
        onPressed: RegExp(r'^\d{6}$').hasMatch(_controller.text)
            ? () => Navigator.pop(context, _controller.text)
            : null,
        child: Text(S.zatcaStart),
      ),
    ],
  );
}

class _BranchProfileDialog extends StatefulWidget {
  const _BranchProfileDialog({required this.branch, required this.save});
  final Map<String, dynamic> branch;
  final Future<void> Function({
    required String branchId,
    required String commercialRegistration,
    required Map<String, dynamic> nationalAddress,
    required String businessActivity,
  })
  save;
  @override
  State<_BranchProfileDialog> createState() => _BranchProfileDialogState();
}

class _BranchProfileDialogState extends State<_BranchProfileDialog> {
  final _form = GlobalKey<FormState>();
  late final _cr = TextEditingController(
    text: (widget.branch['commercial_registration_number'] ?? '').toString(),
  );
  late final _activity = TextEditingController(
    text: (widget.branch['business_activity'] ?? '').toString(),
  );
  late final _address = {
    for (final field in [
      'street',
      'district',
      'city',
      'buildingNumber',
      'additionalNumber',
      'postalCode',
    ])
      field: TextEditingController(
        text: ((widget.branch['national_address'] as Map?)?[field] ?? '')
            .toString(),
      ),
  };
  @override
  void dispose() {
    _cr.dispose();
    _activity.dispose();
    for (final controller in _address.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(S.zatcaEstablishment),
    content: SizedBox(
      width: AppDimensions.dialogPanelWidth,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(
              _cr,
              S.zatcaCommercialRegistration,
              validator: (value) => RegExp(r'^\d{10}$').hasMatch(value ?? '')
                  ? null
                  : S.zatcaInvalidCr,
            ),
            _field(_activity, S.zatcaBusinessActivity),
            for (final entry in _address.entries)
              _field(entry.value, switch (entry.key) {
                'street' => S.companyStreet,
                'district' => S.companyDistrict,
                'city' => S.companyCity,
                'buildingNumber' => S.companyBuilding,
                'additionalNumber' => S.companyExtra,
                _ => S.companyPostal,
              }),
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
        key: const Key('zatca-profile-save'),
        onPressed: () async {
          if (!_form.currentState!.validate()) return;
          try {
            await widget.save(
              branchId: widget.branch['id'].toString(),
              commercialRegistration: _cr.text.trim(),
              businessActivity: _activity.text.trim(),
              nationalAddress: {
                for (final entry in _address.entries)
                  entry.key: entry.value.text.trim(),
                'country': 'SA',
              },
            );
            if (context.mounted) Navigator.pop(context, true);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(S.zatcaSaveFailed)));
            }
          }
        },
        child: Text(S.save),
      ),
    ],
  );
  Widget _field(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label),
    validator:
        validator ??
        (value) =>
            value == null || value.trim().isEmpty ? S.companyRequired : null,
  );
}

class _SubscriptionPolicyDialog extends StatefulWidget {
  const _SubscriptionPolicyDialog({required this.plans});

  final List<Map<String, dynamic>> plans;

  @override
  State<_SubscriptionPolicyDialog> createState() =>
      _SubscriptionPolicyDialogState();
}

class _SubscriptionPolicyDialogState extends State<_SubscriptionPolicyDialog> {
  late String? _planId = widget.plans.first['id']?.toString();
  String _environment = 'sandbox';
  String _eventKind = 'initial_purchase';
  String _category = 'S';
  bool _taxIncluded = false;
  final _rate = TextEditingController();
  final _reasonCode = TextEditingController();
  final _reasonText = TextEditingController();

  @override
  void dispose() {
    _rate.dispose();
    _reasonCode.dispose();
    _reasonText.dispose();
    super.dispose();
  }

  void _save() {
    final parsedRate = double.tryParse(_rate.text.trim());
    if (_planId == null ||
        parsedRate == null ||
        parsedRate < 0 ||
        parsedRate > 100) {
      return;
    }
    Navigator.of(context).pop({
      'plan_id': _planId,
      'environment': _environment,
      'event_kind': _eventKind,
      'category_code': _category,
      'rate': parsedRate,
      'reason_code': _reasonCode.text.trim(),
      'reason_text': _reasonText.text.trim(),
      'tax_included': _taxIncluded,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.zatcaSubscriptionAddPolicy),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _planId,
              decoration: InputDecoration(labelText: S.zatcaSubscriptionPlan),
              items: [
                for (final plan in widget.plans)
                  DropdownMenuItem(
                    value: plan['id'].toString(),
                    child: Text(
                      AppLocale.instance.language == AppLanguage.arabic
                          ? '${plan['name_ar'] ?? plan['name_en'] ?? ''}'
                          : '${plan['name_en'] ?? plan['name_ar'] ?? ''}',
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _planId = value),
            ),
            DropdownButtonFormField<String>(
              initialValue: _environment,
              decoration: InputDecoration(labelText: S.zatcaEnvironment),
              items: [
                for (final value in ['sandbox', 'simulation', 'production'])
                  DropdownMenuItem(value: value, child: Text(value)),
              ],
              onChanged: (value) =>
                  setState(() => _environment = value ?? _environment),
            ),
            DropdownButtonFormField<String>(
              initialValue: _eventKind,
              decoration: InputDecoration(labelText: S.zatcaSubscriptionEvent),
              items: [
                for (final value in [
                  'initial_purchase',
                  'renewal',
                  'upgrade',
                  'downgrade',
                  'price_adjustment',
                ])
                  DropdownMenuItem(value: value, child: Text(value)),
              ],
              onChanged: (value) =>
                  setState(() => _eventKind = value ?? _eventKind),
            ),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: InputDecoration(
                labelText: S.zatcaSubscriptionCategory,
              ),
              items: [
                for (final value in ['S', 'Z', 'E', 'O'])
                  DropdownMenuItem(value: value, child: Text(value)),
              ],
              onChanged: (value) =>
                  setState(() => _category = value ?? _category),
            ),
            TextField(
              controller: _rate,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: S.zatcaSubscriptionRate),
            ),
            if (_category != 'S') ...[
              TextField(
                controller: _reasonCode,
                decoration: InputDecoration(
                  labelText: S.zatcaSubscriptionReasonCode,
                ),
              ),
              TextField(
                controller: _reasonText,
                decoration: InputDecoration(
                  labelText: S.zatcaSubscriptionReasonText,
                ),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _taxIncluded,
              title: Text(S.zatcaSubscriptionIncluded),
              onChanged: (value) => setState(() => _taxIncluded = value),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(S.zatcaSubscriptionSaveDraft)),
    ],
  );
}

class _SubscriptionPolicyApprovalDialog extends StatefulWidget {
  const _SubscriptionPolicyApprovalDialog();

  @override
  State<_SubscriptionPolicyApprovalDialog> createState() =>
      _SubscriptionPolicyApprovalDialogState();
}

class _SubscriptionPolicyApprovalDialogState
    extends State<_SubscriptionPolicyApprovalDialog> {
  final _reference = TextEditingController();

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.zatcaSubscriptionApprove),
    content: TextField(
      controller: _reference,
      autofocus: true,
      decoration: InputDecoration(
        labelText: S.zatcaSubscriptionAdvisorReference,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: () {
          final text = _reference.text.trim();
          if (text.isNotEmpty) Navigator.of(context).pop(text);
        },
        child: Text(S.zatcaSubscriptionApprove),
      ),
    ],
  );
}
