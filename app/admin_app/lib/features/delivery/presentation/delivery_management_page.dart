import 'dart:async';

import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/delivery/data/services/delivery_realtime_feed.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/features/delivery/domain/delivery_handover.dart';
import 'package:admin_app/features/delivery/presentation/delivery_handover_panel.dart';
import 'package:admin_app/features/delivery/presentation/delivery_cash_collection_control.dart';
import 'package:admin_app/features/delivery/presentation/delivery_payment_summary.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/core/services/supabase_service.dart';

/// Key of the page-level scroll view; tests and integrations address it directly.
const deliveryPageScrollKey = ValueKey<String>('delivery-page-scroll');

class DeliveryManagementPage extends StatefulWidget {
  const DeliveryManagementPage({
    super.key,
    required this.searchController,
    this.repository,
    this.liveFeed,
    this.isShown = true,
  });
  final AdminSearchController searchController;
  final DeliveryRepository? repository;
  final PostgresChangesFeed? liveFeed;
  final bool isShown;
  @override
  State<DeliveryManagementPage> createState() => _DeliveryManagementPageState();
}

class _DeliveryManagementPageState extends State<DeliveryManagementPage>
    with WidgetsBindingObserver {
  late final DeliveryRepository _repository;
  late final PostgresChangesFeed? _liveFeed;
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
  String? _statusFilter;
  String? _branchFilter;
  String? _representativeFilter;
  String? _paymentFilter;
  String? _collectionFilter;
  DateTimeRange? _dateRange;
  String? _selectedOrderId;
  int _dataRevision = 0;
  final MapController _mapController = MapController();
  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? DeliveryRepository();
    _liveFeed =
        widget.liveFeed ??
        (SupabaseService.isReady ? DeliveryRealtimeFeed() : null);
    _data = widget.isShown
        ? _repository.load()
        : Future.value((
            orders: const <DeliveryOrder>[],
            representatives: const <DeliveryRepresentative>[],
            settings: const <DeliveryBranchSetting>[],
          ));
    WidgetsBinding.instance.addObserver(this);
    if (widget.isShown) _startLiveUpdates();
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
    if (widget.isShown != oldWidget.isShown) {
      if (widget.isShown) {
        _data = _repository.load();
        _dataRevision++;
        _startLiveUpdates();
      } else {
        _stopLiveUpdates();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.isShown && state == AppLifecycleState.resumed) _refresh();
  }

  void _startLiveUpdates() {
    _liveFeed?.start(_refresh);
  }

  void _stopLiveUpdates() {
    final feed = _liveFeed;
    if (feed != null) unawaited(feed.dispose());
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    WidgetsBinding.instance.removeObserver(this);
    _stopLiveUpdates();
    super.dispose();
  }

  void _refresh() {
    if (!mounted || !widget.isShown) return;
    final next = _repository.load();
    setState(() {
      _data = next;
      _dataRevision++;
    });
  }

  void _applyMetric(String value) => setState(() {
    if (value == 'history:delivered' || value == 'history:failed') {
      _tab = 3;
      _statusFilter = value.substring('history:'.length);
      _paymentFilter = null;
      _collectionFilter = null;
    } else if (value.startsWith('payment:')) {
      _tab = 0;
      _paymentFilter = value.substring('payment:'.length);
      _statusFilter = null;
      _collectionFilter = null;
    } else if (value.startsWith('cash:')) {
      _tab = 0;
      _collectionFilter = value.substring('cash:'.length);
      _statusFilter = null;
      _paymentFilter = null;
    } else {
      _tab = 0;
      _statusFilter = value;
      _paymentFilter = null;
      _collectionFilter = null;
    }
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    key: ValueKey<int>(_dataRevision),
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        _representativeCache = snapshot.data!.representatives;
      }
      return AdminPageFrame(
        child: SingleChildScrollView(
          key: deliveryPageScrollKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminPageHeader(
                title: S.deliveryCenter,
                subtitle: S.deliveryCenterDescription,
                actions: [
                  FilledButton.icon(
                    onPressed: () async {
                      _candidates = await _repository.candidates();
                      if (mounted) _showRepresentativeDialog();
                    },
                    icon: const AppIcon(AppIcons.userAdd01, size: 18),
                    label: Text(S.addRepresentative),
                  ),
                  AdminRefreshAction(
                    busy: snapshot.connectionState == ConnectionState.waiting,
                    onRefresh: _refresh,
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
                if (_tab == 0)
                  _Metrics(
                    orders: snapshot.data!.orders,
                    representatives: snapshot.data!.representatives,
                    onStatus: _applyMetric,
                    onRepresentatives: () => setState(() => _tab = 1),
                  ),
                const SizedBox(height: AppSpacing.md),
                _workspaceNavigation(),
                if (_tab == 0 || _tab == 2 || _tab == 3) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _filters(
                    snapshot.data!.orders,
                    snapshot.data!.representatives,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (_tab == 0 || _tab == 3) ...[
                  _orders(snapshot.data!.orders, history: _tab == 3),
                ] else if (_tab == 2) ...[
                  _liveMap(snapshot.data!.orders),
                ] else if (_tab == 1)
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

  Widget _workspaceNavigation() {
    final tabs = <(String, IconData, int)>[
      (S.deliveryOrdersTab, AppIcons.package, 0),
      (_label('المندوبون', 'Representatives'), AppIcons.userGroup, 1),
      (_label('الخريطة الحية', 'Delivery map'), AppIcons.mapPin, 2),
      (_label('سجل التوصيل', 'Delivery history'), AppIcons.clock01, 3),
      (S.deliverySettings, AppIcons.settings01, 4),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final theme = Theme.of(context);
        final tabsBar = Row(
          children: [
            for (var index = 0; index < tabs.length; index++) ...[
              if (index > 0) const SizedBox(width: AppSpacing.xs),
              if (constraints.maxWidth >= AppBreakpoints.wideLayout)
                Expanded(
                  child: _workspaceTab(
                    tabs[index].$1,
                    tabs[index].$2,
                    tabs[index].$3,
                  ),
                )
              else
                _workspaceTab(tabs[index].$1, tabs[index].$2, tabs[index].$3),
            ],
          ],
        );
        return Container(
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            color: adminTintedSurfaceColor(theme),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: adminCardBorderColor(theme)),
          ),
          child: constraints.maxWidth >= AppBreakpoints.wideLayout
              ? tabsBar
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: tabsBar,
                ),
        );
      },
    );
  }

  Widget _workspaceTab(String label, IconData icon, int index) {
    final selected = _tab == index;
    final theme = Theme.of(context);
    final foreground = selected ? AppColor.adminAccent : adminBodyColor(theme);

    return Semantics(
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() => _tab = index),
          child: AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.standard,
            decoration: BoxDecoration(
              color: selected ? theme.colorScheme.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? adminCardBorderColor(theme)
                    : Colors.transparent,
              ),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: AppSizes.px18, color: foreground),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  fit: FlexFit.loose,
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.medium14(context)
                        .copyWith(color: foreground),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters(
    List<DeliveryOrder> orders,
    List<DeliveryRepresentative> reps,
  ) {
    final branchIds = orders
        .map((o) => '${o.json['branch_id'] ?? ''}')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final repIds = reps.map((r) => r.staffId).toSet().toList();
    final statuses = orders
        .map((o) => o.status)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    final payments = orders.map((o) => o.paymentDisplayState).toSet().toList();
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AdminFilterButton<String?>(
              filter: _statusFilter,
              options: statuses,
              optionLabel: (value) => _deliveryStatusLabel(value ?? ''),
              filterLabel: _label('تصفية الحالة', 'Filter status'),
              buttonLabel: _statusFilter == null
                  ? _label('الحالة', 'Status')
                  : _deliveryStatusLabel(_statusFilter!),
              onFilterChanged: (value) => setState(() => _statusFilter = value),
              allLabel: _label('كل الحالات', 'All statuses'),
              allValue: null,
              hasActiveFilter: _statusFilter != null,
              onClearFilter: () => setState(() => _statusFilter = null),
            ),
            AdminFilterButton<String?>(
              filter: _branchFilter,
              options: branchIds,
              optionLabel: (id) => _branchName(orders, id),
              filterLabel: _label('تصفية الفرع', 'Filter branch'),
              buttonLabel: _branchFilter == null
                  ? _label('الفرع', 'Branch')
                  : _branchName(orders, _branchFilter),
              onFilterChanged: (value) => setState(() => _branchFilter = value),
              allLabel: _label('كل الفروع', 'All branches'),
              allValue: null,
              hasActiveFilter: _branchFilter != null,
              onClearFilter: () => setState(() => _branchFilter = null),
            ),
            AdminFilterButton<String?>(
              filter: _representativeFilter,
              options: repIds,
              optionLabel: (id) =>
                  reps.where((r) => r.staffId == id).firstOrNull?.name ??
                  _label('غير معيّن', 'Unassigned'),
              filterLabel: _label('تصفية المندوب', 'Filter representative'),
              buttonLabel: _representativeFilter == null
                  ? _label('المندوب', 'Representative')
                  : reps
                            .where((r) => r.staffId == _representativeFilter)
                            .firstOrNull
                            ?.name ??
                        _label('غير معيّن', 'Unassigned'),
              onFilterChanged: (value) =>
                  setState(() => _representativeFilter = value),
              allLabel: _label('كل المندوبين', 'All representatives'),
              allValue: null,
              hasActiveFilter: _representativeFilter != null,
              onClearFilter: () => setState(() => _representativeFilter = null),
            ),
            AdminFilterButton<String?>(
              filter: _paymentFilter,
              options: payments,
              optionLabel: (value) => deliveryPaymentLabel(value ?? ''),
              filterLabel: _label('تصفية الدفع', 'Filter payment'),
              buttonLabel: _paymentFilter == null
                  ? _label('الدفع', 'Payment')
                  : deliveryPaymentLabel(_paymentFilter!),
              onFilterChanged: (value) =>
                  setState(() => _paymentFilter = value),
              allLabel: _label('كل المدفوعات', 'All payments'),
              allValue: null,
              hasActiveFilter:
                  _paymentFilter != null || _collectionFilter != null,
              onClearFilter: () => setState(() {
                _paymentFilter = null;
                _collectionFilter = null;
              }),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                  initialDateRange: _dateRange,
                );
                if (range != null && mounted) {
                  setState(() => _dateRange = range);
                }
              },
              icon: const AppIcon(AppIcons.calendar01, size: AppSizes.px18),
              label: Text(
                _dateRange == null
                    ? _label('التاريخ', 'Date')
                    : '${_dateRange!.start.toString().substring(0, 10)} – ${_dateRange!.end.toString().substring(0, 10)}',
              ),
            ),
            if (_statusFilter != null ||
                _branchFilter != null ||
                _representativeFilter != null ||
                _paymentFilter != null ||
                _collectionFilter != null ||
                _dateRange != null)
              TextButton(
                onPressed: () => setState(() {
                  _statusFilter = null;
                  _branchFilter = null;
                  _representativeFilter = null;
                  _paymentFilter = null;
                  _collectionFilter = null;
                  _dateRange = null;
                }),
                child: Text(S.clearFilters),
              ),
          ],
        ),
      ),
    );
  }

  String _branchName(List<DeliveryOrder> orders, String? id) =>
      orders
          .where((o) => '${o.json['branch_id'] ?? ''}' == id)
          .firstOrNull
          ?.branch ??
      '';

  List<DeliveryOrder> _filteredOrders(
    List<DeliveryOrder> orders, {
    required bool history,
  }) => orders
      .where((o) {
        final terminal = _terminalDeliveryStatuses.contains(o.status);
        if (history != terminal) {
          return false;
        }
        if (![
          o.number,
          o.customer,
          o.branch,
          o.phone,
          o.address,
          o.representativeName,
        ].join(' ').toLowerCase().contains(_query)) {
          return false;
        }
        if (_statusFilter != null && o.status != _statusFilter) {
          return false;
        }
        if (_branchFilter != null &&
            '${o.json['branch_id'] ?? ''}' != _branchFilter) {
          return false;
        }
        if (_representativeFilter != null &&
            o.representativeId != _representativeFilter) {
          return false;
        }
        if (_paymentFilter != null && o.paymentDisplayState != _paymentFilter) {
          return false;
        }
        if (_collectionFilter == 'due' && !o.cashCollectionRequired) {
          return false;
        }
        if (_collectionFilter == 'confirmed' &&
            o.cashCollectionStatus != 'confirmed') {
          return false;
        }
        final placed = DateTime.tryParse('${o.json['placed_at'] ?? ''}')
            ?.toLocal();
        final rangeEnd = _dateRange == null
            ? null
            : DateTime(
                _dateRange!.end.year,
                _dateRange!.end.month,
                _dateRange!.end.day,
                23,
                59,
                59,
                999,
              );
        if (_dateRange != null &&
            (placed == null ||
                placed.isBefore(_dateRange!.start) ||
                placed.isAfter(rangeEnd!))) {
          return false;
        }
        return true;
      })
      .toList(growable: false);

  Widget _orders(List<DeliveryOrder> orders, {bool history = false}) {
    final visible = _filteredOrders(orders, history: history);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.xs,
            end: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  history
                      ? _label('سجل التوصيل', 'Delivery history')
                      : _label('قائمة الطلبات', 'Order queue'),
                  style: AppFonts.semiBold16(context),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: adminTintedSurfaceColor(Theme.of(context)),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  _label('${visible.length} طلب', '${visible.length} orders'),
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size9_5,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (visible.isEmpty)
          AdminEmptyState(
            icon: AppIcons.deliveryTruck01,
            message: history
                ? _label('لا توجد طلبات سابقة', 'No delivery history')
                : S.deliveryQueueEmpty,
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= AppBreakpoints.wideLayout) {
                return _desktopOrders(visible, history: history);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: visible
                    .map(
                      (order) => _OrderCard(
                        order: order,
                        statusLabel: _deliveryStatusLabel(order.status),
                        statusColor: _deliveryColor(order.status),
                        onAssign: () => _assign(order),
                        onDetails: () => _showOrderDetails(order),
                        onHandover: order.assigned
                            ? () => _openHandover(order)
                            : null,
                        cashCollectionControl: DeliveryCashCollectionControl(
                          order: order,
                          onSaved: _refresh,
                          repository: _repository,
                        ),
                        onStatus: history
                            ? null
                            : (status) => _changeDeliveryStatus(order, status),
                      ),
                    )
                    .toList(),
              );
            },
          ),
      ],
    );
  }

  static const double _tableCellPadding = AppSpacing.sm;
  static const List<double> _tableColumnWidths = [145, 245, 130, 165, 180, 190];

  Widget _desktopOrders(List<DeliveryOrder> orders, {required bool history}) {
    final headers = [
      _label('الطلب / الوقت', 'Order / time'),
      _label('العميل والعنوان', 'Customer / address'),
      _label('الفرع', 'Branch'),
      _label('الدفع', 'Payment'),
      _label('المندوب والحالة', 'Representative / status'),
      S.actions,
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final widths = _fitTableColumnWidths(constraints.maxWidth);
          final tableWidth =
              widths.fold<double>(0, (sum, width) => sum + width) +
              _tableCellPadding * 2 * widths.length;

          Widget cell(int index, Widget child) => Padding(
            padding: const EdgeInsets.all(_tableCellPadding),
            child: SizedBox(width: widths[index], child: child),
          );

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: adminTintedSurfaceColor(Theme.of(context)),
                    child: Row(
                      children: [
                        for (var i = 0; i < headers.length; i++)
                          cell(
                            i,
                            Text(
                              headers[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.semiBold12(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final o in orders)
                    InkWell(
                      onTap: () => _showOrderDetails(o),
                      child: Column(
                        children: [
                          const Divider(height: 1),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              cell(
                                0,
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '#${o.number}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      _dateText(o),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.regular12(context),
                                    ),
                                  ],
                                ),
                              ),
                              cell(
                                1,
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      o.customer,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      o.phone,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.regular12(context),
                                    ),
                                    Text(
                                      o.address.isEmpty
                                          ? _label(
                                              'لا يوجد عنوان',
                                              'No address',
                                            )
                                          : o.address,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.regular12(context),
                                    ),
                                  ],
                                ),
                              ),
                              cell(
                                2,
                                Text(
                                  o.branch,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              cell(
                                3,
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    DeliveryPaymentSummary(
                                      order: o,
                                      compact: true,
                                    ),
                                  ],
                                ),
                              ),
                              cell(
                                4,
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      o.representativeName.isEmpty
                                          ? S.deliveryNoRepresentative
                                          : o.representativeName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    AdminStatusBadge(
                                      label: _deliveryStatusLabel(o.status),
                                      color: _deliveryColor(o.status),
                                    ),
                                  ],
                                ),
                              ),
                              cell(
                                5,
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    IconButton(
                                      tooltip: o.mapsUrl == null
                                          ? _label(
                                              'لا توجد إحداثيات لهذا العنوان',
                                              'No coordinates for this address',
                                            )
                                          : _label(
                                              'فتح موقع التسليم في الخرائط',
                                              'Open delivery location in Maps',
                                            ),
                                      onPressed: o.mapsUrl == null
                                          ? null
                                          : () => _openMaps(o.mapsUrl!),
                                      icon: const AppIcon(
                                        AppIcons.mapPin,
                                        size: AppSizes.px18,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: _label('التفاصيل', 'Details'),
                                      onPressed: () => _showOrderDetails(o),
                                      icon: const AppIcon(
                                        AppIcons.eyeIcon,
                                        size: AppSizes.px18,
                                      ),
                                    ),
                                    if (!history)
                                      IconButton(
                                        tooltip: o.assigned
                                            ? S.deliveryReassign
                                            : S.deliveryAssign,
                                        onPressed: () => _assign(o),
                                        icon: const AppIcon(
                                          AppIcons.userAdd01,
                                          size: AppSizes.px18,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Distributes any spare width across the columns so the table fills the
  /// card instead of leaving an empty gap when the viewport is wider.
  List<double> _fitTableColumnWidths(double available) {
    final columnsWidth = _tableColumnWidths.fold<double>(
      0,
      (sum, width) => sum + width,
    );
    final baseWidth =
        columnsWidth + _tableCellPadding * 2 * _tableColumnWidths.length;
    if (!available.isFinite || available <= 0) return _tableColumnWidths;
    final contentWidth =
        (available - _tableCellPadding * 2 * _tableColumnWidths.length)
            .clamp(0.0, double.infinity)
            .toDouble();
    if (contentWidth <= columnsWidth) {
      final scale = contentWidth / columnsWidth;
      return [for (final width in _tableColumnWidths) width * scale];
    }
    final extra = available - baseWidth;
    if (extra <= 0) return _tableColumnWidths;
    return [
      for (final width in _tableColumnWidths)
        width + extra * width / columnsWidth,
    ];
  }

  Widget _liveMap(List<DeliveryOrder> orders) {
    final located = _filteredOrders(orders, history: false)
        .where(
          (o) =>
              _coordinates(o) != null &&
              !_terminalDeliveryStatuses.contains(o.status),
        )
        .toList();
    final selected = located.where((o) => o.id == _selectedOrderId).firstOrNull;
    if (located.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.mapPin,
        message: _label(
          'لا توجد طلبات نشطة بإحداثيات محفوظة للعرض على الخريطة.',
          'No active orders have saved coordinates to show on the map.',
        ),
      );
    }
    final first = _coordinates(located.first)!;
    final mapPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: AppDimensions.deliveryOperationsMapHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: LatLng(first.$1, first.$2),
                initialZoom: 11,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'admin_app',
                ),
                MarkerLayer(
                  markers: located.map((o) {
                    final p = _coordinates(o)!;
                    return Marker(
                      point: LatLng(p.$1, p.$2),
                      width: AppSizes.px48,
                      height: AppSizes.px48,
                      child: IconButton(
                        tooltip: '#${o.number}',
                        onPressed: () =>
                            setState(() => _selectedOrderId = o.id),
                        icon: AppIcon(
                          AppIcons.mapPin,
                          color: o.id == _selectedOrderId
                              ? AppColor.errorColor
                              : AppColor.adminAccent,
                          size: AppSizes.px36,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                SafeArea(
                  child: SimpleAttributionLayer(
                    builder: (_) => const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('flutter_map | © '),
                        Text('OpenStreetMap contributors'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Wrap(
            spacing: AppSpacing.xs,
            children: [
              IconButton(
                tooltip: _label('تكبير', 'Zoom in'),
                onPressed: () => _mapController.move(
                  _mapController.camera.center,
                  _mapController.camera.zoom + 1,
                ),
                icon: const AppIcon(AppIcons.zoomInArea),
              ),
              IconButton(
                tooltip: _label('تصغير', 'Zoom out'),
                onPressed: () => _mapController.move(
                  _mapController.camera.center,
                  _mapController.camera.zoom - 1,
                ),
                icon: const AppIcon(AppIcons.zoomOutArea),
              ),
              IconButton(
                tooltip: _label('عرض كل الطلبات', 'Fit all orders'),
                onPressed: () {
                  if (located.length == 1) {
                    _mapController.move(LatLng(first.$1, first.$2), 14);
                  } else {
                    final points = located.map((o) {
                      final p = _coordinates(o)!;
                      return LatLng(p.$1, p.$2);
                    }).toList();
                    _mapController.fitCamera(
                      CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(points),
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                      ),
                    );
                  }
                },
                icon: const AppIcon(AppIcons.gridView),
              ),
            ],
          ),
        ),
      ],
    );
    final selectedPanel = selected == null
        ? _MessageCard(
            text: _label(
              'اختر موقعًا على الخريطة لعرض الطلب المرتبط به.',
              'Select a map marker to inspect its delivery.',
            ),
          )
        : _OrderCard(
            order: selected,
            statusLabel: _deliveryStatusLabel(selected.status),
            statusColor: _deliveryColor(selected.status),
            onAssign: () => _assign(selected),
            onDetails: () => _showOrderDetails(selected),
            onHandover: selected.assigned
                ? () => _openHandover(selected)
                : null,
            onStatus: (status) => _changeDeliveryStatus(selected, status),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _label(
            'تُعرض مواقع التسليم المسجلة فقط. لا يتوفر موقع حي للمندوب أو إحداثيات الفرع في بيانات المركز الحالية.',
            'Only saved delivery locations are shown. Live representative locations and branch coordinates are not present in the current center data.',
          ),
          style: AppFonts.regular12(context),
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < AppBreakpoints.wideLayout) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  mapPanel,
                  if (selected != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    selectedPanel,
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: mapPanel),
                const SizedBox(width: AppSpacing.md),
                Expanded(flex: 2, child: selectedPanel),
              ],
            );
          },
        ),
      ],
    );
  }

  (double, double)? _coordinates(DeliveryOrder order) {
    final address = order.json['address'];
    if (address is! Map) return null;
    final lat = double.tryParse('${address['latitude'] ?? ''}');
    final lon = double.tryParse('${address['longitude'] ?? ''}');
    if (lat == null ||
        lon == null ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return null;
    }
    return (lat, lon);
  }

  Future<void> _showOrderDetails(DeliveryOrder order) async {
    final coordinates = _coordinates(order);
    final handovers = order.json['handover_history'];
    final cashStatus = order.cashCollectionStatus.isEmpty
        ? _label('غير مسجل', 'Not recorded')
        : order.cashCollectionStatus;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final availableWidth = MediaQuery.sizeOf(dialogContext).width;
        final point = coordinates;
        final contentWidth = (availableWidth - AppSpacing.xxxl * 2)
            .clamp(0.0, AppBreakpoints.dialogPadding)
            .toDouble();

        Widget infoLine(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  label,
                  style: AppFonts.regular12(
                    dialogContext,
                  ).copyWith(color: adminMutedColor(Theme.of(dialogContext))),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: AppFonts.medium14(dialogContext),
                ),
              ),
            ],
          ),
        );

        Widget historyLine(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
                child: Icon(
                  AppIcons.clock01,
                  size: AppSizes.px16,
                  color: adminMutedColor(Theme.of(dialogContext)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(text, style: AppFonts.regular12(dialogContext)),
              ),
            ],
          ),
        );

        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_label('الطلب', 'Order')} #${order.number}',
                style: AppFonts.semiBold20(dialogContext),
              ),
              const SizedBox(height: AppSpacing.sm),
              AdminStatusBadge(
                label: _deliveryStatusLabel(order.status),
                color: _deliveryColor(order.status),
              ),
            ],
          ),
          content: SizedBox(
            width: contentWidth,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdminSectionCard(
                    title: _label('بيانات العميل', 'Customer'),
                    leading: const AppIcon(
                      AppIcons.user,
                      size: AppSizes.px18,
                      color: AppColor.adminAccent,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.customer,
                          style: AppFonts.semiBold16(dialogContext),
                        ),
                        if (order.phone.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            order.phone,
                            style: AppFonts.regular14(dialogContext),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AdminSectionCard(
                    title: _label('تفاصيل التوصيل', 'Delivery details'),
                    leading: const AppIcon(
                      AppIcons.deliveryTruck01,
                      size: AppSizes.px18,
                      color: AppColor.adminAccent,
                    ),
                    child: Column(
                      children: [
                        infoLine(_label('الفرع', 'Branch'), order.branch),
                        infoLine(
                          _label('العنوان', 'Address'),
                          order.address.isEmpty
                              ? _label('غير متاح', 'Unavailable')
                              : order.address,
                        ),
                        infoLine(
                          _label('المندوب', 'Representative'),
                          order.representativeName.isEmpty
                              ? S.deliveryNoRepresentative
                              : order.representativeName,
                        ),
                        infoLine(
                          _label('التحصيل النقدي', 'Cash collection'),
                          '$cashStatus${order.cashCollection == null ? '' : ' · ${deliveryAmountText(order.cashCollectedAmount)}'}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AdminSectionCard(
                    title: _label('ملخص الدفع', 'Payment summary'),
                    leading: const AppIcon(
                      AppIcons.wallet01,
                      size: AppSizes.px18,
                      color: AppColor.adminAccent,
                    ),
                    child: DeliveryPaymentSummary(order: order),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AdminSectionCard(
                    title: _label('الأصناف', 'Items'),
                    leading: const AppIcon(
                      AppIcons.package,
                      size: AppSizes.px18,
                      color: AppColor.adminAccent,
                    ),
                    child: Text(
                      _label(
                        'تفاصيل الأصناف غير متاحة في بيانات مركز التوصيل.',
                        'Order items are not available in the delivery center data.',
                      ),
                      style: AppFonts.regular12(dialogContext),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AdminSectionCard(
                    title: _label('موقع التسليم', 'Delivery location'),
                    leading: const AppIcon(
                      AppIcons.mapPin,
                      size: AppSizes.px18,
                      color: AppColor.adminAccent,
                    ),
                    child: point == null
                        ? Text(
                            _label(
                              'إحداثيات موقع التسليم غير متاحة.',
                              'Delivery coordinates are unavailable.',
                            ),
                            style: AppFonts.regular14(dialogContext),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                child: SizedBox(
                                  height:
                                      AppDimensions.deliveryDetailsMapHeight,
                                  child: FlutterMap(
                                    options: MapOptions(
                                      initialCenter: LatLng(point.$1, point.$2),
                                      initialZoom: 14,
                                    ),
                                    children: [
                                      TileLayer(
                                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                        userAgentPackageName: 'admin_app',
                                      ),
                                      MarkerLayer(
                                        markers: [
                                          Marker(
                                            point: LatLng(point.$1, point.$2),
                                            child: const AppIcon(
                                              AppIcons.mapPin,
                                              color: AppColor.adminAccent,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SafeArea(
                                        child: SimpleAttributionLayer(
                                          builder: (_) => const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('flutter_map | © '),
                                              Text(
                                                'OpenStreetMap contributors',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  TextButton.icon(
                                    onPressed: () => Clipboard.setData(
                                      ClipboardData(
                                        text: '${point.$1}, ${point.$2}',
                                      ),
                                    ),
                                    icon: const AppIcon(
                                      AppIcons.copy01,
                                      size: AppSizes.px16,
                                    ),
                                    label: Text(
                                      _label(
                                        'نسخ الإحداثيات',
                                        'Copy coordinates',
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => launchUrl(
                                      Uri.parse(
                                        'https://www.google.com/maps/search/?api=1&query=${point.$1}%2C${point.$2}',
                                      ),
                                    ),
                                    icon: const AppIcon(
                                      AppIcons.location01,
                                      size: AppSizes.px16,
                                    ),
                                    label: Text(
                                      _label(
                                        'افتح في خرائط Google',
                                        'Open in Google Maps',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                  ),
                  if (order.deliveryEvents.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    AdminSectionCard(
                      title: _label('سجل الحالة', 'Status timeline'),
                      leading: const AppIcon(
                        AppIcons.clock01,
                        size: AppSizes.px18,
                        color: AppColor.adminAccent,
                      ),
                      child: Column(
                        children: [
                          for (final event in order.deliveryEvents)
                            historyLine(
                              '${_eventLabel('${event['event_type'] ?? ''}')} · ${event['created_at'] ?? ''}${'${event['reason'] ?? ''}'.trim().isEmpty ? '' : ' · ${event['reason']}'}',
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (order.priorRepresentatives.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    AdminSectionCard(
                      title: _label('سجل الإسناد', 'Assignment history'),
                      leading: const AppIcon(
                        AppIcons.userGroup,
                        size: AppSizes.px18,
                        color: AppColor.adminAccent,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final name in order.priorRepresentatives)
                            historyLine(name),
                        ],
                      ),
                    ),
                  ],
                  if (handovers is List && handovers.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    AdminSectionCard(
                      title: _label('سجل التسليم للمندوب', 'Handover history'),
                      leading: const AppIcon(
                        AppIcons.sent,
                        size: AppSizes.px18,
                        color: AppColor.adminAccent,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final handover in handovers.whereType<Map>())
                            historyLine(
                              '${handover['channel'] ?? ''} · ${handover['action'] ?? ''} · ${handover['created_at'] ?? ''}',
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(S.close),
            ),
            if (order.phone.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () =>
                    launchUrl(Uri(scheme: 'tel', path: order.phone)),
                icon: const AppIcon(AppIcons.call02, size: AppSizes.px16),
                label: Text(_label('اتصال', 'Call')),
              ),
            if (order.address.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: order.address)),
                icon: const AppIcon(AppIcons.copy01, size: AppSizes.px16),
                label: Text(_label('نسخ العنوان', 'Copy address')),
              ),
            if (order.assigned)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _openHandover(order);
                },
                icon: const AppIcon(AppIcons.sent, size: AppSizes.px16),
                label: Text(_label('إرسال للمندوب', 'Handover')),
              ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _assign(order);
              },
              icon: const AppIcon(AppIcons.userAdd01, size: AppSizes.px16),
              label: Text(
                order.assigned ? S.deliveryReassign : S.deliveryAssign,
              ),
            ),
          ],
        );
      },
    );
  }

  String _dateText(DeliveryOrder order) {
    final placed = DateTime.tryParse('${order.json['placed_at'] ?? ''}')
        ?.toLocal();
    if (placed == null) return _label('وقت غير متاح', 'Time unavailable');
    final elapsed = DateTime.now().difference(placed);
    final waiting = elapsed.inHours >= 24
        ? _label('${elapsed.inDays} يوم انتظار', '${elapsed.inDays}d waiting')
        : elapsed.inHours > 0
        ? _label('${elapsed.inHours} س انتظار', '${elapsed.inHours}h waiting')
        : _label(
            '${elapsed.inMinutes.clamp(0, 59)} د انتظار',
            '${elapsed.inMinutes.clamp(0, 59)}m waiting',
          );
    return '${placed.toString().substring(0, 16)} · $waiting';
  }

  String _label(String ar, String en) => AppLocale.instance.isArabic ? ar : en;
  Future<void> _openMaps(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  String _eventLabel(String type) => switch (type) {
    'assigned' => _label('أُسند للمندوب', 'Assigned'),
    'reassigned' => _label('أُعيد إسناده', 'Reassigned'),
    'status_changed' => _label('تغيرت حالة التوصيل', 'Delivery status changed'),
    'order_cancelled' => _label('أُلغي الطلب', 'Order cancelled'),
    'cash_collection_recorded' => _label(
      'سُجل التحصيل النقدي',
      'Cash collection recorded',
    ),
    _ => type,
  };
  Color _deliveryColor(String state) => switch (state) {
    'delivered' => AppColor.primaryColor,
    'failed' || 'customer_refused' || 'invalid_address' => AppColor.errorColor,
    'out_for_delivery' || 'picked_up' => AppColor.statusAmber,
    _ => AppColor.greyColor,
  };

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
    if (visible.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.userGroup,
        message: S.deliveryNoRepresentatives,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = AppDimensions.deliveryRepCardWidth;
        final columns = constraints.maxWidth >= AppBreakpoints.wideLayout
            ? (constraints.maxWidth / cardWidth)
                  .floor()
                  .clamp(1, visible.length)
                  .toInt()
            : constraints.maxWidth >= AppBreakpoints.pageCanvas
            ? 2
            : 1;
        final width =
            columns == 1 && constraints.maxWidth < AppBreakpoints.pageCanvas
            ? constraints.maxWidth
            : ((constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns)
                  .clamp(0.0, cardWidth)
                  .toDouble();
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: visible
              .map(
                (rep) => SizedBox(
                  width: width,
                  child: _RepresentativeCard(
                    rep: rep,
                    onEdit: () => _showRepresentativeDialog(existing: rep),
                  ),
                ),
              )
              .toList(),
        );
      },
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
            child: LayoutBuilder(
              builder: (context, constraints) {
                final control = DropdownButtonFormField<String>(
                  initialValue: setting.policy,
                  decoration: InputDecoration(
                    labelText: S.deliveryAssignmentTiming,
                  ),
                  items: _policies
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(_policyLabel(value)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) async {
                    if (value == null) return;
                    try {
                      await _repository.savePolicy(setting.branchId, value);
                      _refresh();
                    } catch (_) {
                      _refresh();
                      if (mounted) _snack(S.deliveryActionFailed);
                    }
                  },
                );
                if (constraints.maxWidth < AppBreakpoints.wideLayout) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(setting.branch, style: AppFonts.semiBold16(context)),
                      const SizedBox(height: AppSpacing.sm),
                      control,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        setting.branch,
                        style: AppFonts.semiBold16(context),
                      ),
                    ),
                    SizedBox(
                      width: AppDimensions.deliverySettingsControlWidth,
                      child: control,
                    ),
                  ],
                );
              },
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

  static const _terminalDeliveryStatuses = {
    'delivered',
    'failed',
    'customer_unavailable',
    'customer_refused',
    'invalid_address',
    'returned_to_branch',
    'cancelled',
  };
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
      _refresh();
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
    String reason = '';
    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(order.assigned ? S.deliveryReassign : S.deliveryAssign),
          content: adminDialogFormContent(
            width: AppDimensions.dialogPanelWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  items: eligible.map((c) {
                    final rep = _representativeFor(c)!;
                    return DropdownMenuItem(
                      value: c.staffId,
                      child: Text(
                        '${c.name} · ${c.phone.isEmpty ? (AppLocale.instance.isArabic ? 'لا يوجد هاتف' : 'No phone') : c.phone} · ${_availabilityLabel(rep.availability)} · ${S.deliveryWorkloadCount(rep.workload, rep.capacity)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) => setDialog(() => selected = value),
                ),
                if (order.assigned)
                  TextField(
                    onChanged: (value) => reason = value,
                    decoration: InputDecoration(
                      labelText: S.deliveryReassignmentReason,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (
                selected!,
                reason.trim().isEmpty ? null : reason.trim(),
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
      _refresh();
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
        child: DeliveryHandoverPanel(
          orderId: order.id,
          repository: _repository,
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
    String reason = '';
    final value = needsReason || needsConfirmation
        ? await showDialog<String>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(_deliveryStatusLabel(status)),
              content: adminDialogFormContent(
                child: Column(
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
                        onChanged: (value) => reason = value,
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
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(S.cancel),
                ),
                FilledButton(
                  onPressed: () => needsReason && reason.trim().isEmpty
                      ? null
                      : Navigator.pop(dialogContext, reason.trim()),
                  child: Text(S.save),
                ),
              ],
            ),
          )
        : '';
    if ((needsReason || needsConfirmation) && value == null) return;
    try {
      await _repository.setStatus(order.id, status, reason: value);
      _refresh();
    } catch (_) {
      _refresh();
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
            width: AppDimensions.dialogStaffEditorWidth,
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
          .showAppToast(SnackBar(content: Text(message)));
}

class _Metrics extends StatelessWidget {
  const _Metrics({
    required this.orders,
    required this.representatives,
    required this.onStatus,
    required this.onRepresentatives,
  });
  final List<DeliveryOrder> orders;
  final List<DeliveryRepresentative> representatives;
  final ValueChanged<String> onStatus;
  final VoidCallback onRepresentatives;

  @override
  Widget build(BuildContext context) {
    final unassigned = orders
        .where(
          (o) => !o.assigned && !['completed', 'cancelled'].contains(o.status),
        )
        .length;
    final online = representatives
        .where((r) => r.active && r.availability == 'available')
        .length;
    final active = representatives.where((r) => r.active).length;
    final assigned = orders
        .where(
          (o) =>
              o.assigned &&
              !_DeliveryManagementPageState._terminalDeliveryStatuses.contains(
                o.status,
              ),
        )
        .length;
    final delivered = orders.where((o) => o.status == 'delivered').length;
    final failed = orders
        .where(
          (o) => {
            'failed',
            'customer_unavailable',
            'customer_refused',
            'invalid_address',
            'returned_to_branch',
          }.contains(o.status),
        )
        .length;
    final waiting = orders.where((o) => o.status == 'assigned').length;
    final out = orders.where((o) => o.status == 'out_for_delivery').length;
    final pickup = orders.where((o) => o.status == 'picked_up').length;
    final cod = orders
        .where((o) => o.cashCollectionRequired)
        .fold<double>(0, (sum, o) => sum + o.cashDueAmount);
    final collected = orders
        .where((o) => o.cashCollectionStatus == 'confirmed')
        .fold<double>(0, (sum, o) => sum + o.cashCollectedAmount);
    final flow = <_DeliveryFlowStageData>[
      _DeliveryFlowStageData(
        label: S.deliveryUnassigned,
        value: '$unassigned',
        icon: AppIcons.alert,
        color: AppColor.adminWarning,
        onTap: () => onStatus('unassigned'),
      ),
      _DeliveryFlowStageData(
        label: _labelStatic(context, 'بانتظار الاستلام', 'Awaiting pickup'),
        value: '$waiting',
        icon: AppIcons.package,
        onTap: () => onStatus('assigned'),
      ),
      _DeliveryFlowStageData(
        label: _labelStatic(context, 'تم الاستلام', 'Picked up'),
        value: '$pickup',
        icon: AppIcons.package02,
        onTap: () => onStatus('picked_up'),
      ),
      _DeliveryFlowStageData(
        label: _labelStatic(context, 'في الطريق', 'Out for delivery'),
        value: '$out',
        icon: AppIcons.deliveryTruck01,
        onTap: () => onStatus('out_for_delivery'),
      ),
    ];

    Widget metricGroup({
      required String title,
      required List<Widget> metrics,
    }) => AdminSectionCard(
      title: title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < AppDimensions.deliveryRepCardWidth) {
            return Column(
              children: [
                for (var index = 0; index < metrics.length; index++) ...[
                  if (index > 0) const SizedBox(height: AppSpacing.sm),
                  metrics[index],
                ],
              ],
            );
          }
          return Row(
            children: [
              for (var index = 0; index < metrics.length; index++) ...[
                if (index > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(child: metrics[index]),
              ],
            ],
          );
        },
      ),
    );

    Widget metric(
      String label,
      String value,
      IconData icon,
      VoidCallback action, {
      bool money = false,
      Color color = AppColor.adminAccent,
    }) => InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: AdminMetricCard(
        label: label,
        value: value,
        icon: icon,
        iconBackground: AppColor.adminAccentSurface,
        iconColor: color,
        isMoney: money,
        compact: true,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wideFlow = constraints.maxWidth >= AppBreakpoints.wideLayout;
        final flowContent = wideFlow
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (var index = 0; index < flow.length; index++) ...[
                    if (index > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                        child: AppIcon(
                          Directionality.of(context) == TextDirection.rtl
                              ? AppIcons.arrowLeft01
                              : AppIcons.arrowRight01,
                          size: 16,
                          color: adminMutedColor(Theme.of(context)),
                        ),
                      ),
                    Expanded(
                      child: _DeliveryFlowStage(
                        data: flow[index],
                        horizontal: false,
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    child: AppIcon(
                      Directionality.of(context) == TextDirection.rtl
                          ? AppIcons.arrowLeft01
                          : AppIcons.arrowRight01,
                      size: 16,
                      color: adminMutedColor(Theme.of(context)),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _DeliveryFlowOutcome(
                          label: S.deliveryDelivered,
                          value: '$delivered',
                          icon: AppIcons.checkmarkBadge01,
                          color: AppColor.trendPositive,
                          surface: AppColor.trendPositiveSurface,
                          onTap: () => onStatus('history:delivered'),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _DeliveryFlowOutcome(
                          label: S.deliveryFailed,
                          value: '$failed',
                          icon: AppIcons.alert01,
                          color: AppColor.errorColor,
                          surface: AppColor.trendNegativeSurface,
                          onTap: () => onStatus('history:failed'),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  for (var index = 0; index < flow.length; index++) ...[
                    if (index > 0)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 10),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            width: 1,
                            height: AppSizes.px10,
                            color: adminCardBorderColor(Theme.of(context)),
                          ),
                        ),
                      ),
                    _DeliveryFlowStage(data: flow[index], horizontal: true),
                  ],
                ],
              );

        final operations = metricGroup(
          title: _labelStatic(context, 'ملخص التشغيل', 'Operations'),
          metrics: [
            metric(
              _labelStatic(context, 'الطلبات المسندة', 'Assigned orders'),
              '$assigned',
              AppIcons.userGroup,
              () => onStatus('assigned'),
            ),
            metric(
              _labelStatic(context, 'مندوبون متاحون', 'Available reps'),
              '$online / $active',
              AppIcons.userGroup,
              onRepresentatives,
            ),
          ],
        );
        final cash = metricGroup(
          title: _labelStatic(context, 'التحصيل النقدي', 'Cash collection'),
          metrics: [
            metric(
              _labelStatic(context, 'مستحق عند الاستلام', 'COD due'),
              deliveryAmountText(cod),
              AppIcons.cash01,
              () => onStatus('cash:due'),
              money: true,
              color: AppColor.adminWarning,
            ),
            metric(
              _labelStatic(context, 'تم تحصيله', 'Collected'),
              deliveryAmountText(collected),
              AppIcons.coins01,
              () => onStatus('cash:confirmed'),
              money: true,
            ),
          ],
        );

        final supportingMetrics =
            constraints.maxWidth < AppBreakpoints.pageCanvas
            ? Material(
                color: Theme.of(context).colorScheme.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  side: BorderSide(
                    color: adminCardBorderColor(Theme.of(context)),
                  ),
                ),
                child: ExpansionTile(
                  leading: const AppIcon(
                    AppIcons.coins01,
                    size: AppSizes.px18,
                    color: AppColor.adminAccent,
                  ),
                  title: Text(
                    _labelStatic(
                      context,
                      'المندوبون والتحصيل',
                      'Team and collections',
                    ),
                    style: AppFonts.semiBold14(context),
                  ),
                  childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.sm,
                    0,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  children: [
                    operations,
                    const SizedBox(height: AppSpacing.sm),
                    cash,
                  ],
                ),
              )
            : constraints.maxWidth >= AppBreakpoints.wideLayout
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: operations),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: cash),
                ],
              )
            : Column(
                children: [
                  operations,
                  const SizedBox(height: AppSpacing.md),
                  cash,
                ],
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminSectionCard(
              title: _labelStatic(context, 'مسار الطلبات', 'Order flow'),
              subtitle: _labelStatic(
                context,
                'تابع الطلبات من التعيين حتى الخروج للتوصيل.',
                'Follow orders from assignment through dispatch.',
              ),
              child: Column(
                children: [
                  flowContent,
                  if (!wideFlow) ...[
                    const SizedBox(height: AppSpacing.md),
                    Divider(
                      height: AppSizes.px1,
                      color: adminRowBorderColor(Theme.of(context)),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: _DeliveryFlowOutcome(
                            label: S.deliveryDelivered,
                            value: '$delivered',
                            icon: AppIcons.checkmarkBadge01,
                            color: AppColor.trendPositive,
                            surface: AppColor.trendPositiveSurface,
                            onTap: () => onStatus('history:delivered'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _DeliveryFlowOutcome(
                            label: S.deliveryFailed,
                            value: '$failed',
                            icon: AppIcons.alert01,
                            color: AppColor.errorColor,
                            surface: AppColor.trendNegativeSurface,
                            onTap: () => onStatus('history:failed'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            supportingMetrics,
          ],
        );
      },
    );
  }
}

class _DeliveryFlowStageData {
  const _DeliveryFlowStageData({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.color = AppColor.adminAccent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _DeliveryFlowStage extends StatelessWidget {
  const _DeliveryFlowStage({required this.data, required this.horizontal});

  final _DeliveryFlowStageData data;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = Text(
      data.value,
      style: TextStyle(
        color: adminHeadingColor(theme),
        fontSize: AppFontSizes.size18,
        fontWeight: AppFontWeights.bold,
        height: AppTextHeights.line1_4,
      ),
    );
    final label = Text(
      data.label,
      maxLines: horizontal ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      textAlign: horizontal ? TextAlign.start : TextAlign.center,
      style: TextStyle(
        color: adminMutedColor(theme),
        fontSize: AppFontSizes.size9_5,
        fontWeight: AppFontWeights.medium,
        height: AppTextHeights.line1_5,
      ),
    );
    return Semantics(
      button: true,
      label: data.label,
      value: data.value,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: data.onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: horizontal
                ? Row(
                    children: [
                      AppIcon(data.icon, size: 16, color: data.color),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(child: label),
                      const SizedBox(width: AppSpacing.sm),
                      value,
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(data.icon, size: 17, color: data.color),
                      const SizedBox(height: AppSpacing.xs),
                      label,
                      const SizedBox(height: AppSpacing.xs),
                      value,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _DeliveryFlowOutcome extends StatelessWidget {
  const _DeliveryFlowOutcome({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.surface,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color surface;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      value: value,
      child: Material(
        color: adminFlagBackground(theme, color, surface),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                AppIcon(icon, size: 16, color: color),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminFlagForeground(theme, color),
                      fontSize: AppFontSizes.size9_5,
                      fontWeight: AppFontWeights.semiBold,
                      height: AppTextHeights.line1_5,
                    ),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: adminFlagForeground(theme, color),
                    fontSize: AppFontSizes.size16,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _labelStatic(BuildContext context, String ar, String en) =>
    AppLocale.instance.isArabic ? ar : en;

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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = !rep.active
        ? AppColor.greyColor
        : rep.availability == 'available'
        ? AppColor.primaryColor
        : rep.availability == 'busy' || rep.availability == 'on_delivery'
        ? AppColor.adminWarning
        : AppColor.greyColor;
    final capacity = rep.capacity > 0 ? rep.capacity : 1;
    final progress = (rep.workload / capacity).clamp(0.0, 1.0);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rep.name, style: AppFonts.semiBold16(context)),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(rep.branch, style: AppFonts.regular12(context)),
                      if (rep.phone.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(rep.phone, style: AppFonts.regular12(context)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AdminStatusBadge(
                      label:
                          '${_availabilityLabel(rep.availability)} · ${rep.active ? S.deliveryRepresentativeActive : S.deliveryInactive}',
                      color: activeColor,
                    ),
                    IconButton(
                      tooltip: S.editRepresentative,
                      onPressed: onEdit,
                      icon: const AppIcon(AppIcons.edit01, size: AppSizes.px18),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _labelStatic(
                      context,
                      'الطلبات النشطة',
                      'Active deliveries',
                    ),
                    style: AppFonts.regular14(context)
                        .copyWith(color: adminMutedColor(theme)),
                  ),
                ),
                Text(
                  S.deliveryWorkloadCount(rep.workload, rep.capacity),
                  style: AppFonts.semiBold14(context),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xs),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: AppSizes.px6,
                backgroundColor: adminTintedSurfaceColor(theme),
                valueColor: AlwaysStoppedAnimation<Color>(activeColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
    required this.statusLabel,
    required this.statusColor,
    required this.onAssign,
    this.onDetails,
    this.onStatus,
    this.onHandover,
    this.cashCollectionControl,
  });
  final DeliveryOrder order;
  final String statusLabel;
  final Color statusColor;
  final VoidCallback onAssign;
  final VoidCallback? onDetails;
  final ValueChanged<String>? onStatus;
  final VoidCallback? onHandover;
  final Widget? cashCollectionControl;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(order.customer, style: AppFonts.semiBold16(context)),
          const SizedBox(height: AppSpacing.xxs),
          Text(order.phone, style: AppFonts.regular14(context)),
          if (order.address.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: AppSpacing.xxs,
                  ),
                  child: AppIcon(
                    AppIcons.mapPin,
                    size: AppSizes.px16,
                    color: adminMutedColor(Theme.of(context)),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    order.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.regular14(context),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              AppIcon(
                AppIcons.userGroup,
                size: AppSizes.px16,
                color: adminMutedColor(Theme.of(context)),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  order.representativeName.isEmpty
                      ? S.deliveryNoRepresentative
                      : order.representativeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.regular14(context),
                ),
              ),
            ],
          ),
          if (order.priorRepresentatives.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${S.deliveryAssignmentHistory}: ${order.priorRepresentatives.join(' · ')}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.regular12(context),
            ),
          ],
        ],
      );

      final payment = DeliveryPaymentSummary(order: order);
      final wide = constraints.maxWidth >= AppBreakpoints.wideLayout;

      return Card(
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '#${order.number}',
                        style: AppFonts.semiBold16(context),
                      ),
                      AdminStatusBadge(label: statusLabel, color: statusColor),
                    ],
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppDimensions.formMaxWidth,
                    ),
                    child: Text(
                      order.branch,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.regular14(context)
                          .copyWith(color: adminMutedColor(Theme.of(context))),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: details),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 2, child: payment),
                  ],
                )
              else ...[
                details,
                const SizedBox(height: AppSpacing.md),
                payment,
              ],
              if (order.cashCollection != null || order.hasCashDue)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: cashCollectionControl,
                ),
              const Divider(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    onPressed: onAssign,
                    icon: const AppIcon(AppIcons.userAdd01),
                    label: Text(
                      order.assigned ? S.deliveryReassign : S.deliveryAssign,
                    ),
                  ),
                  if (onDetails != null)
                    TextButton.icon(
                      onPressed: onDetails,
                      icon: const AppIcon(AppIcons.eyeIcon),
                      label: Text(_labelStatic(context, 'التفاصيل', 'Details')),
                    ),
                  OutlinedButton.icon(
                    onPressed: order.mapsUrl == null
                        ? null
                        : () => launchUrl(
                            Uri.parse(order.mapsUrl!),
                            mode: LaunchMode.externalApplication,
                          ),
                    icon: const AppIcon(AppIcons.mapPin),
                    label: Text(
                      _labelStatic(context, 'موقع العميل', 'Customer location'),
                    ),
                  ),
                  if (onHandover != null)
                    OutlinedButton.icon(
                      onPressed: onHandover,
                      icon: const AppIcon(AppIcons.sent),
                      label: Text(
                        AppLocale.instance.isArabic
                            ? 'إرسال بيانات التوصيل للمندوب'
                            : 'Send to representative',
                      ),
                    ),
                  if (onStatus != null)
                    ...deliveryNextStatuses(order.status).map(
                      (status) => TextButton(
                        onPressed: () => onStatus!(status),
                        child: Text(_statusLabel(status)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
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
