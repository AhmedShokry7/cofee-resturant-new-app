import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/features/delivery/domain/delivery_handover.dart';
import 'package:admin_app/features/delivery/presentation/delivery_handover_panel.dart';
import 'package:admin_app/features/delivery/presentation/delivery_cash_collection_control.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class DeliveryManagementPage extends StatefulWidget {
  const DeliveryManagementPage({super.key, required this.searchController});
  final AdminSearchController searchController;
  @override
  State<DeliveryManagementPage> createState() => _DeliveryManagementPageState();
}

class _DeliveryManagementPageState extends State<DeliveryManagementPage> {
  final _repository = DeliveryRepository();
  late Future<
    ({
      List<DeliveryOrder> orders,
      List<DeliveryRepresentative> representatives,
      List<DeliveryBranchSetting> settings,
    })
  >
  _data;
  List<DeliveryStaffCandidate> _candidates = const [];
  List<DeliveryRepresentative> _representativeCache = const [];
  int _tab = 0;
  String _query = '';
  @override
  void initState() {
    super.initState();
    _data = _repository.load();
    widget.searchController.bind(
      (value) => setState(() => _query = value.trim().toLowerCase()),
    );
  }

  @override
  void didUpdateWidget(covariant DeliveryManagementPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(
      (value) => setState(() => _query = value.trim().toLowerCase()),
    );
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    super.dispose();
  }

  void _refresh() => setState(() => _data = _repository.load());

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        _representativeCache = snapshot.data!.representatives;
      }
      return AdminPageFrame(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminPageHeader(
                title: S.deliveryCenter,
                subtitle: S.deliveryCenterDescription,
                actions: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      _candidates = await _repository.candidates();
                      if (mounted) _showRepresentativeDialog();
                    },
                    icon: const AppIcon(AppIcons.userAdd01, size: 18),
                    label: Text(S.addRepresentative),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(48),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (snapshot.hasError)
                _MessageCard(
                  text: S.deliveryLoadFailed,
                  action: TextButton(onPressed: _refresh, child: Text(S.retry)),
                )
              else if (snapshot.hasData) ...[
                _Metrics(
                  orders: snapshot.data!.orders,
                  representatives: snapshot.data!.representatives,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: Text(S.deliveryOrdersTab),
                      selected: _tab == 0,
                      onSelected: (_) => setState(() => _tab = 0),
                    ),
                    ChoiceChip(
                      label: Text(S.deliveryRepresentativesTab),
                      selected: _tab == 1,
                      onSelected: (_) => setState(() => _tab = 1),
                    ),
                    ChoiceChip(
                      label: Text(S.deliverySettings),
                      selected: _tab == 2,
                      onSelected: (_) => setState(() => _tab = 2),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (_tab == 0)
                  _orders(snapshot.data!.orders)
                else if (_tab == 1)
                  _representatives(snapshot.data!.representatives)
                else
                  _settings(snapshot.data!.settings),
              ],
            ],
          ),
        ),
      );
    },
  );

  Widget _orders(List<DeliveryOrder> orders) {
    final visible = orders
        .where(
          (o) => [
            o.number,
            o.customer,
            o.branch,
            o.phone,
          ].join(' ').toLowerCase().contains(_query),
        )
        .toList();
    final unassigned = visible
        .where(
          (o) => !o.assigned && !['completed', 'cancelled'].contains(o.status),
        )
        .toList();
    final assigned = visible.where((o) => o.assigned).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unassigned.isNotEmpty)
          _SectionTitle(
            title: S.deliveryUnassigned,
            warning: true,
            count: unassigned.length,
          ),
        if (unassigned.isEmpty) _MessageCard(text: S.deliveryQueueEmpty),
        ...unassigned.map(
          (order) => _OrderCard(order: order, onAssign: () => _assign(order)),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionTitle(title: S.deliveryAssigned, count: assigned.length),
        if (assigned.isEmpty) _MessageCard(text: S.deliveryAssignedEmpty),
        ...assigned.map(
          (order) => _OrderCard(
            order: order,
            onAssign: () => _assign(order),
            onHandover: () => _openHandover(order),
            cashCollectionControl: DeliveryCashCollectionControl(
              order: order,
              onSaved: _refresh,
            ),
            onStatus: (status) => _changeDeliveryStatus(order, status),
          ),
        ),
      ],
    );
  }

  Widget _representatives(List<DeliveryRepresentative> reps) {
    final visible = reps
        .where(
          (r) => [
            r.name,
            r.branch,
            r.availability,
          ].join(' ').toLowerCase().contains(_query),
        )
        .toList();
    if (visible.isEmpty) return _MessageCard(text: S.deliveryNoRepresentatives);
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: visible
          .map(
            (rep) => SizedBox(
              width: 360,
              child: _RepresentativeCard(
                rep: rep,
                onEdit: () => _showRepresentativeDialog(existing: rep),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _settings(List<DeliveryBranchSetting> settings) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        S.deliveryAssignmentPolicyDescription,
        style: AppFonts.regular14(context),
      ),
      const SizedBox(height: AppSpacing.md),
      ...settings.map(
        (setting) => Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    setting.branch,
                    style: AppFonts.semiBold16(context),
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: DropdownButtonFormField<String>(
                    initialValue: setting.policy,
                    decoration: InputDecoration(
                      labelText: S.deliveryAssignmentTiming,
                    ),
                    items: _policies
                        .map(
                          (policy) => DropdownMenuItem(
                            value: policy,
                            child: Text(_policyLabel(policy)),
                          ),
                        )
                        .toList(),
                    onChanged: (policy) async {
                      if (policy == null) return;
                      try {
                        await _repository.savePolicy(setting.branchId, policy);
                        _refresh();
                      } catch (_) {
                        if (mounted) _snack(S.deliveryActionFailed);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  static const _policies = [
    'on_accept',
    'on_preparation',
    'on_ready',
    'manual',
  ];
  String _policyLabel(String value) => switch (value) {
    'on_accept' => S.deliveryPolicyOnAccept,
    'on_preparation' => S.deliveryPolicyOnPreparation,
    'on_ready' => S.deliveryPolicyOnReady,
    'manual' => S.deliveryPolicyManual,
    _ => value,
  };

  Future<void> _assign(DeliveryOrder order) async {
    try {
      _candidates = await _repository.candidates();
    } catch (_) {
      if (mounted) _snack(S.deliveryActionFailed);
      return;
    }
    if (!mounted) return;
    final eligible = _candidates
        .where(
          (c) =>
              c.branchId == '${order.json['branch_id']}' &&
              _representativeFor(c) != null &&
              _eligible(_representativeFor(c)!),
        )
        .toList();
    if (eligible.isEmpty) {
      _snack(S.deliveryNoEligible);
      return;
    }
    String? selected = eligible.first.staffId;
    final reason = TextEditingController();
    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(order.assigned ? S.deliveryReassign : S.deliveryAssign),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected,
                items: eligible.map((c) {
                  final rep = _representativeFor(c)!;
                  return DropdownMenuItem(
                    value: c.staffId,
                    child: Text(
                      '${c.name} · ${c.phone.isEmpty ? (AppLocale.instance.isArabic ? 'لا يوجد هاتف' : 'No phone') : c.phone} · ${_availabilityLabel(rep.availability)} · ${S.deliveryWorkloadCount(rep.workload, rep.capacity)}',
                    ),
                  );
                }).toList(),
                onChanged: (value) => setDialog(() => selected = value),
              ),
              if (order.assigned)
                TextField(
                  controller: reason,
                  decoration: InputDecoration(
                    labelText: S.deliveryReassignmentReason,
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (
                selected!,
                reason.text.trim().isEmpty ? null : reason.text.trim(),
              )),
              child: Text(S.save),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    try {
      await _repository.assign(order.id, result.$1, reason: result.$2);
      _refresh();
      if (mounted) await _openHandover(order);
    } catch (_) {
      if (mounted) _snack(S.deliveryActionFailed);
    }
  }

  Future<void> _openHandover(DeliveryOrder order) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        AppLocale.instance.isArabic
            ? 'إرسال بيانات التوصيل'
            : 'Delivery handover',
      ),
      content: SizedBox(
        width: 600,
        child: DeliveryHandoverPanel(orderId: order.id),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(S.close),
        ),
      ],
    ),
  );

  Future<void> _changeDeliveryStatus(DeliveryOrder order, String status) async {
    final needsReason = {
      'failed',
      'customer_unavailable',
      'customer_refused',
      'invalid_address',
      'returning_to_branch',
    }.contains(status);
    final needsConfirmation =
        status == 'delivered' || status == 'returned_to_branch';
    final reason = TextEditingController();
    final value = needsReason || needsConfirmation
        ? await showDialog<String>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(_deliveryStatusLabel(status)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (needsConfirmation)
                    Text(
                      status == 'delivered'
                          ? S.deliveryCashExplicitOnly
                          : (AppLocale.instance.isArabic
                                ? 'أكد استلام المرتجع في الفرع.'
                                : 'Confirm the returned order reached the branch.'),
                    ),
                  if (needsReason)
                    TextField(
                      controller: reason,
                      autofocus: true,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: AppLocale.instance.isArabic
                            ? 'السبب (مطلوب)'
                            : 'Reason (required)',
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(S.cancel),
                ),
                FilledButton(
                  onPressed: () => needsReason && reason.text.trim().isEmpty
                      ? null
                      : Navigator.pop(dialogContext, reason.text.trim()),
                  child: Text(S.save),
                ),
              ],
            ),
          )
        : '';
    reason.dispose();
    if ((needsReason || needsConfirmation) && value == null) return;
    try {
      await _repository.setStatus(order.id, status, reason: value);
      _refresh();
    } catch (_) {
      if (mounted) _snack(S.deliveryActionFailed);
    }
  }

  DeliveryRepresentative? _representativeFor(DeliveryStaffCandidate c) {
    for (final rep in _representativeCache) {
      if (rep.staffId == c.staffId && rep.branchId == c.branchId) return rep;
    }
    return null;
  }

  bool _eligible(DeliveryRepresentative rep) =>
      rep.active &&
      rep.availability == 'available' &&
      rep.workload < rep.capacity;

  String _availabilityLabel(String value) => switch (value) {
    'available' => S.deliveryAvailable,
    'busy' => S.deliveryBusy,
    'on_delivery' => S.deliveryOnDelivery,
    'offline' => S.deliveryOffline,
    'on_break' => S.deliveryOnBreak,
    _ => value,
  };

  String _deliveryStatusLabel(String value) => switch (value) {
    'assigned' => S.deliveryStatusAssigned,
    'picked_up' => S.deliveryStatusPickedUp,
    'out_for_delivery' => S.deliveryStatusOutForDelivery,
    'delivered' => S.deliveryStatusDelivered,
    'failed' => S.deliveryStatusFailed,
    'customer_unavailable' => S.deliveryStatusCustomerUnavailable,
    'customer_refused' => S.deliveryStatusCustomerRefused,
    'invalid_address' => S.deliveryStatusInvalidAddress,
    'returning_to_branch' => S.deliveryStatusReturningToBranch,
    'returned_to_branch' => S.deliveryStatusReturnedToBranch,
    _ => value,
  };

  Future<void> _showRepresentativeDialog({
    DeliveryRepresentative? existing,
  }) async {
    final candidateList = _candidates
        .where(
          (c) => existing == null
              ? !c.exists
              : c.staffId == existing.staffId &&
                    c.branchId == existing.branchId,
        )
        .toList();
    if (candidateList.isEmpty) {
      _snack(S.deliveryNoStaffCandidates);
      return;
    }
    String selected =
        '${existing?.branchId}|${existing?.staffId}' == 'null|null'
        ? '${candidateList.first.branchId}|${candidateList.first.staffId}'
        : '${existing!.branchId}|${existing.staffId}';
    String availability = existing?.availability ?? 'available';
    bool active = existing?.active ?? true;
    int capacity = existing?.capacity ?? 3;
    final formKey = GlobalKey<FormState>();
    final notes = TextEditingController(
      text: '${existing?.json['notes'] ?? ''}',
    );
    final result = await showDialog<(String, String, bool, int, String)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(
            existing == null ? S.addRepresentative : S.editRepresentative,
          ),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selected,
                    decoration: InputDecoration(labelText: S.deliveryStaff),
                    items: candidateList
                        .map(
                          (c) => DropdownMenuItem(
                            value: '${c.branchId}|${c.staffId}',
                            child: Text('${c.name} · ${c.branch}'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDialog(() => selected = v!),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: availability,
                    decoration: InputDecoration(
                      labelText: S.deliveryAvailability,
                    ),
                    items:
                        [
                              'available',
                              'busy',
                              'on_delivery',
                              'offline',
                              'on_break',
                            ]
                            .map(
                              (v) => DropdownMenuItem(
                                value: v,
                                child: Text(_availability(v)),
                              ),
                            )
                            .toList(),
                    onChanged: (v) => setDialog(() => availability = v!),
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: capacity,
                    decoration: InputDecoration(labelText: S.deliveryCapacity),
                    items: [1, 2, 3, 4, 5, 8, 10]
                        .map(
                          (v) => DropdownMenuItem(value: v, child: Text('$v')),
                        )
                        .toList(),
                    onChanged: (v) => setDialog(() => capacity = v!),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(S.deliveryRepresentativeActive),
                    value: active,
                    onChanged: (v) => setDialog(() => active = v),
                  ),
                  TextFormField(
                    controller: notes,
                    maxLength: 500,
                    decoration: InputDecoration(labelText: S.deliveryNotes),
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
              onPressed: () => Navigator.pop(context, (
                selected.split('|')[0],
                selected.split('|')[1],
                active,
                capacity,
                notes.text.trim(),
              )),
              child: Text(S.save),
            ),
          ],
        ),
      ),
    );
    notes.dispose();
    if (result == null) return;
    try {
      await _repository.saveRepresentative(
        branchId: result.$1,
        staffId: result.$2,
        active: result.$3,
        availability: availability,
        capacity: result.$4,
        notes: result.$5,
      );
      _refresh();
    } catch (_) {
      if (mounted) _snack(S.deliveryActionFailed);
    }
  }

  String _availability(String value) => switch (value) {
    'available' => S.deliveryAvailable,
    'busy' => S.deliveryBusy,
    'on_delivery' => S.deliveryOnDelivery,
    'offline' => S.deliveryOffline,
    'on_break' => S.deliveryOnBreak,
    _ => value,
  };
  void _snack(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.orders, required this.representatives});
  final List<DeliveryOrder> orders;
  final List<DeliveryRepresentative> representatives;
  @override
  Widget build(BuildContext context) {
    final unassigned = orders
        .where(
          (o) => !o.assigned && !['completed', 'cancelled'].contains(o.status),
        )
        .length;
    final active = orders
        .where(
          (o) =>
              o.assigned &&
              !['delivered', 'failed', 'cancelled'].contains(o.status),
        )
        .length;
    final online = representatives
        .where((r) => r.active && r.availability == 'available')
        .length;
    final delivered = orders.where((o) => o.status == 'delivered').length;
    final failed = orders.where((o) => o.status == 'failed').length;
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        _MetricCard(
          title: S.deliveryUnassigned,
          value: unassigned,
          warning: unassigned > 0,
        ),
        _MetricCard(title: S.deliveryActive, value: active),
        _MetricCard(title: S.deliveryRepresentativesTab, value: online),
        _MetricCard(title: S.deliveryDelivered, value: delivered),
        _MetricCard(
          title: S.deliveryFailed,
          value: failed,
          warning: failed > 0,
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    this.warning = false,
  });
  final String title;
  final int value;
  final bool warning;
  @override
  Widget build(BuildContext context) => Container(
    width: 210,
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      border: Border.all(color: AppColor.adminCardBorder),
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          style: AppFonts.bold24(context).copyWith(
            color: warning ? AppColor.adminWarning : AppColor.adminHeading,
          ),
        ),
        Text(title, style: AppFonts.regular14(context)),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.count,
    this.warning = false,
  });
  final String title;
  final int count;
  final bool warning;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      children: [
        if (warning)
          const AppIcon(AppIcons.alert, size: 18, color: AppColor.adminWarning),
        if (warning) const SizedBox(width: 8),
        Text('$title · $count', style: AppFonts.semiBold16(context)),
      ],
    ),
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.text, this.action});
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(child: Text(text)),
          ?action,
        ],
      ),
    ),
  );
}

class _RepresentativeCard extends StatelessWidget {
  const _RepresentativeCard({required this.rep, required this.onEdit});
  final DeliveryRepresentative rep;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(rep.name, style: AppFonts.semiBold16(context)),
              ),
              IconButton(
                tooltip: S.editRepresentative,
                onPressed: onEdit,
                icon: const AppIcon(AppIcons.edit01, size: 18),
              ),
            ],
          ),
          Text(rep.branch, style: AppFonts.regular14(context)),
          const SizedBox(height: 8),
          Text(
            '${S.deliveryAvailability}: ${_availabilityLabel(rep.availability)} · ${S.deliveryWorkloadCount(rep.workload, rep.capacity)}',
            style: AppFonts.regular14(context),
          ),
          Text(
            rep.active ? S.deliveryRepresentativeActive : S.deliveryInactive,
            style: AppFonts.regular12(context),
          ),
        ],
      ),
    ),
  );
  String _availabilityLabel(String value) => switch (value) {
    'available' => S.deliveryAvailable,
    'busy' => S.deliveryBusy,
    'on_delivery' => S.deliveryOnDelivery,
    'offline' => S.deliveryOffline,
    'on_break' => S.deliveryOnBreak,
    _ => value,
  };
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onAssign,
    this.onStatus,
    this.onHandover,
    this.cashCollectionControl,
  });
  final DeliveryOrder order;
  final VoidCallback onAssign;
  final ValueChanged<String>? onStatus;
  final VoidCallback? onHandover;
  final Widget? cashCollectionControl;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('#${order.number}', style: AppFonts.semiBold16(context)),
              Text(order.branch, style: AppFonts.regular14(context)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.customer} · ${order.phone}',
            style: AppFonts.regular14(context),
          ),
          if (order.address.isNotEmpty)
            Text(order.address, style: AppFonts.regular14(context)),
          if (order.location.isNotEmpty)
            Text(
              '${S.deliveryLocation}: ${order.location}',
              style: AppFonts.regular12(context),
            ),
          Text(
            S.deliveryPaymentSummary(
              order.paymentMethod,
              order.paymentStatus,
              order.total,
            ),
            style: AppFonts.regular12(context),
          ),
          Text(
            order.json['representative_name']?.toString() ??
                S.deliveryNoRepresentative,
            style: AppFonts.regular14(context),
          ),
          Text(
            '${S.deliveryStatus}: ${_statusLabel(order.status)}',
            style: AppFonts.regular12(context),
          ),
          if (order.priorRepresentatives.isNotEmpty)
            Text(
              '${S.deliveryAssignmentHistory}: ${order.priorRepresentatives.join(' · ')}',
              style: AppFonts.regular12(context),
            ),
          if (order.cashCollection != null || order.hasCashDue)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: cashCollectionControl,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: onAssign,
                child: Text(
                  order.assigned ? S.deliveryReassign : S.deliveryAssign,
                ),
              ),
              if (onHandover != null)
                OutlinedButton.icon(
                  onPressed: onHandover,
                  icon: const Icon(Icons.send),
                  label: Text(
                    AppLocale.instance.isArabic
                        ? 'إرسال بيانات التوصيل للمندوب'
                        : 'Send to representative',
                  ),
                ),
              if (onStatus != null)
                ...deliveryNextStatuses(order.status).map(
                  (s) => TextButton(
                    onPressed: () => onStatus!(s),
                    child: Text(_statusLabel(s)),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  String _statusLabel(String s) => switch (s) {
    'unassigned' => S.deliveryNoRepresentative,
    'assigned' => S.deliveryStatusAssigned,
    'picked_up' => S.deliveryStatusPickedUp,
    'out_for_delivery' => S.deliveryStatusOutForDelivery,
    'delivered' => S.deliveryStatusDelivered,
    'failed' => S.deliveryStatusFailed,
    'customer_unavailable' => S.deliveryStatusCustomerUnavailable,
    'customer_refused' => S.deliveryStatusCustomerRefused,
    'invalid_address' => S.deliveryStatusInvalidAddress,
    'returning_to_branch' => S.deliveryStatusReturningToBranch,
    'returned_to_branch' => S.deliveryStatusReturnedToBranch,
    'cancelled' => S.cancel,
    _ => s,
  };
}
