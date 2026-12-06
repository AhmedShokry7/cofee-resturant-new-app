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
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/features/delivery/domain/delivery_handover.dart';
import 'package:admin_app/features/delivery/presentation/delivery_handover_panel.dart';
import 'package:admin_app/features/delivery/presentation/delivery_cash_collection_control.dart';
import 'package:admin_app/features/delivery/presentation/delivery_payment_summary.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_metric_grid.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// Key of the page-level scroll view; tests and integrations address it directly.
const deliveryPageScrollKey = ValueKey<String>('delivery-page-scroll');

class DeliveryManagementPage extends StatefulWidget {
  const DeliveryManagementPage({
    super.key,
    required this.searchController,
    this.repository,
  });
  final AdminSearchController searchController;
  final DeliveryRepository? repository;
  @override
  State<DeliveryManagementPage> createState() => _DeliveryManagementPageState();
}

class _DeliveryManagementPageState extends State<DeliveryManagementPage> {
  late final DeliveryRepository _repository;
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
  final MapController _mapController = MapController();
  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? DeliveryRepository();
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
                footer:
                    snapshot.hasData && (_tab == 0 || _tab == 2 || _tab == 3)
                    ? Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.md),
                        child: _filters(
                          snapshot.data!.orders,
                          snapshot.data!.representatives,
                        ),
                      )
                    : null,
                actions: [
                  AdminRefreshAction(
                    busy: snapshot.connectionState == ConnectionState.waiting,
                    onRefresh: _refresh,
                  ),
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
                  onStatus: _applyMetric,
                  onRepresentatives: () => setState(() => _tab = 1),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final entry in <(String, int)>[
                      (S.deliveryOrdersTab, 0),
                      (_label('المندوبون', 'Representatives'), 1),
                      (_label('الخريطة الحية', 'Live map'), 2),
                      (_label('سجل التوصيل', 'Delivery history'), 3),
                      (S.deliverySettings, 4),
                    ])
                      ChoiceChip(
                        label: Text(entry.$1),
                        selected: _tab == entry.$2,
                        onSelected: (_) => setState(() => _tab = entry.$2),
                      ),
                  ],
                ),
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
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AdminFilterButton<String?>(
          filter: _statusFilter,
          options: statuses,
          optionLabel: (value) => _deliveryStatusLabel(value ?? ''),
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
          onFilterChanged: (value) => setState(() => _paymentFilter = value),
          allLabel: _label('كل المدفوعات', 'All payments'),
          allValue: null,
          hasActiveFilter: _paymentFilter != null || _collectionFilter != null,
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
            if (range != null && mounted) setState(() => _dateRange = range);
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
    if (visible.isEmpty) {
      return _MessageCard(
        text: history
            ? _label('لا توجد طلبات سابقة', 'No delivery history')
            : S.deliveryQueueEmpty,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= AppBreakpoints.adminDesktopShell) {
          return _desktopOrders(visible, history: history);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: visible
              .map(
                (order) => _OrderCard(
                  order: order,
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
    );
  }

  static const double _tableCellPadding = AppSpacing.sm;
  static const List<double> _tableColumnWidths = [
    150,
    170,
    140,
    200,
    190,
    170,
    96,
  ];

  Widget _desktopOrders(List<DeliveryOrder> orders, {required bool history}) {
    final headers = [
      _label('الطلب / الوقت', 'Order / time'),
      _label('العميل', 'Customer'),
      _label('الفرع', 'Branch'),
      _label('العنوان', 'Address'),
      _label('الدفع', 'Payment'),
      _label('المندوب والحالة', 'Representative / status'),
      S.actions,
    ];
    final tableWidth =
        _tableColumnWidths.fold<double>(0, (sum, width) => sum + width) +
        _tableCellPadding * 2 * _tableColumnWidths.length;

    Widget cell(int index, Widget child) => Padding(
      padding: const EdgeInsets.all(_tableCellPadding),
      child: SizedBox(width: _tableColumnWidths[index], child: child),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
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
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  o.phone,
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
                            Text(
                              o.address.isEmpty
                                  ? _label('لا يوجد عنوان', 'No address')
                                  : o.address,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          cell(
                            4,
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
                            5,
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
                            6,
                            Wrap(
                              children: [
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
      ),
    );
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
      return _MessageCard(
        text: _label(
          'لا توجد طلبات نشطة بإحداثيات محفوظة للعرض على الخريطة.',
          'No active orders have saved coordinates to show on the map.',
        ),
      );
    }
    final first = _coordinates(located.first)!;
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
                        icon: Icon(
                          Icons.location_on,
                          color: o.id == _selectedOrderId
                              ? AppColor.errorColor
                              : AppColor.adminAccent,
                          size: AppSizes.px36,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SimpleAttributionWidget(
                  source: Text('OpenStreetMap contributors'),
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
        if (selected != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: _OrderCard(
              order: selected,
              onAssign: () => _assign(selected),
              onDetails: () => _showOrderDetails(selected),
              onHandover: selected.assigned
                  ? () => _openHandover(selected)
                  : null,
              onStatus: (status) => _changeDeliveryStatus(selected, status),
            ),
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

  Future<void> _showOrderDetails(DeliveryOrder order) async => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('${_label('الطلب', 'Order')} #${order.number}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppBreakpoints.dialogPadding,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${order.customer} · ${order.phone}'),
              Text('${_label('الفرع', 'Branch')}: ${order.branch}'),
              Text(
                '${_label('العنوان', 'Address')}: ${order.address.isEmpty ? _label('غير متاح', 'Unavailable') : order.address}',
              ),
              Text(
                '${_label('حالة التوصيل', 'Delivery status')}: ${_deliveryStatusLabel(order.status)}',
              ),
              Text(
                '${_label('طريقة الدفع', 'Payment method')}: ${order.paymentMethod}',
              ),
              DeliveryPaymentSummary(order: order),
              Text(
                '${_label('التحصيل النقدي', 'Cash collection')}: ${order.cashCollectionStatus.isEmpty ? _label('غير مسجل', 'Not recorded') : order.cashCollectionStatus}${order.cashCollection == null ? '' : ' · ${deliveryAmountText(order.cashCollectedAmount)}'}',
              ),
              Text(
                '${_label('المندوب', 'Representative')}: ${order.representativeName.isEmpty ? S.deliveryNoRepresentative : order.representativeName}',
              ),
              Text(
                _label(
                  'تفاصيل الأصناف غير متاحة في بيانات مركز التوصيل.',
                  'Order items are not available in the delivery center data.',
                ),
              ),
              if (_coordinates(order) case final p?) ...[
                SizedBox(
                  height: AppDimensions.deliveryDetailsMapHeight,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(p.$1, p.$2),
                      initialZoom: 14,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'admin_app',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(p.$1, p.$2),
                            child: const AppIcon(
                              AppIcons.mapPin,
                              color: AppColor.adminAccent,
                            ),
                          ),
                        ],
                      ),
                      const SimpleAttributionWidget(
                        source: Text('OpenStreetMap contributors'),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: '${p.$1}, ${p.$2}'),
                  ),
                  child: Text(_label('نسخ الإحداثيات', 'Copy coordinates')),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=${p.$1}%2C${p.$2}',
                    ),
                  ),
                  child: Text(
                    _label('افتح في خرائط Google', 'Open in Google Maps'),
                  ),
                ),
              ] else
                Text(
                  _label(
                    'إحداثيات موقع التسليم غير متاحة.',
                    'Delivery coordinates are unavailable.',
                  ),
                ),
              if (order.deliveryEvents.isNotEmpty) ...[
                Text(
                  _label('سجل الحالة', 'Status timeline'),
                  style: AppFonts.semiBold16(context),
                ),
                for (final event in order.deliveryEvents)
                  Text(
                    '${_eventLabel('${event['event_type'] ?? ''}')} · ${event['created_at'] ?? ''}${'${event['reason'] ?? ''}'.trim().isEmpty ? '' : ' · ${event['reason']}'}',
                  ),
              ],
              if (order.priorRepresentatives.isNotEmpty) ...[
                Text(
                  _label('سجل الإسناد', 'Assignment history'),
                  style: AppFonts.semiBold16(context),
                ),
                for (final name in order.priorRepresentatives) Text(name),
              ],
              if (order.json['handover_history'] is List &&
                  (order.json['handover_history'] as List).isNotEmpty) ...[
                Text(
                  _label('سجل التسليم للمندوب', 'Handover history'),
                  style: AppFonts.semiBold16(context),
                ),
                for (final handover
                    in (order.json['handover_history'] as List)
                        .whereType<Map>())
                  Text(
                    '${handover['channel'] ?? ''} · ${handover['action'] ?? ''} · ${handover['created_at'] ?? ''}',
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(S.close),
        ),
        if (order.phone.isNotEmpty)
          OutlinedButton(
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: order.phone)),
            child: Text(_label('اتصال', 'Call')),
          ),
        if (order.address.isNotEmpty)
          OutlinedButton(
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: order.address)),
            child: Text(_label('نسخ العنوان', 'Copy address')),
          ),
        if (order.assigned)
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              _openHandover(order);
            },
            child: Text(_label('إرسال للمندوب', 'Handover')),
          ),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            _assign(order);
          },
          child: Text(order.assigned ? S.deliveryReassign : S.deliveryAssign),
        ),
      ],
    ),
  );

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
    if (visible.isEmpty) return _MessageCard(text: S.deliveryNoRepresentatives);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= AppBreakpoints.wideLayout
            ? AppDimensions.deliveryRepCardWidth
            : constraints.maxWidth;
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
          content: Column(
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
        .fold<double>(
          0,
          (sum, o) => sum + o.cashCollectedAmount,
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
    return AdminMetricGrid(
      children: [
        metric(
          S.deliveryUnassigned,
          '$unassigned',
          AppIcons.alert,
          () => onStatus('unassigned'),
          color: AppColor.adminWarning,
        ),
        metric(
          _labelStatic(context, 'الطلبات المسندة', 'Assigned orders'),
          '$assigned',
          AppIcons.userGroup,
          () => onStatus('assigned'),
        ),
        metric(
          _labelStatic(context, 'بانتظار الاستلام', 'Awaiting pickup'),
          '$waiting',
          AppIcons.package,
          () => onStatus('assigned'),
        ),
        metric(
          _labelStatic(context, 'تم الاستلام', 'Picked up'),
          '$pickup',
          AppIcons.package02,
          () => onStatus('picked_up'),
        ),
        metric(
          _labelStatic(context, 'في الطريق', 'Out for delivery'),
          '$out',
          AppIcons.deliveryTruck01,
          () => onStatus('out_for_delivery'),
        ),
        metric(
          S.deliveryDelivered,
          '$delivered',
          AppIcons.checkmarkBadge01,
          () => onStatus('history:delivered'),
        ),
        metric(
          S.deliveryFailed,
          '$failed',
          AppIcons.alert01,
          () => onStatus('history:failed'),
          color: AppColor.errorColor,
        ),
        metric(
          _labelStatic(
            context,
            'المندوبون المتاحون',
            'Available representatives',
          ),
          '$online / $active',
          AppIcons.userGroup,
          onRepresentatives,
        ),
        metric(
          _labelStatic(context, 'مبالغ الدفع عند الاستلام', 'Outstanding COD'),
          deliveryAmountText(cod),
          AppIcons.cash01,
          () => onStatus('cash:due'),
          money: true,
          color: AppColor.adminWarning,
        ),
        metric(
          _labelStatic(context, 'التحصيل المؤكد', 'Confirmed collections'),
          deliveryAmountText(collected),
          AppIcons.coins01,
          () => onStatus('cash:confirmed'),
          money: true,
        ),
      ],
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
          if (rep.phone.isNotEmpty)
            Text(rep.phone, style: AppFonts.regular12(context)),
          const SizedBox(height: 8),
          Text(
            '${_labelStatic(context, 'الطلبات النشطة', 'Active deliveries')}: ${rep.workload}',
            style: AppFonts.regular14(context),
          ),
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
    this.onDetails,
    this.onStatus,
    this.onHandover,
    this.cashCollectionControl,
  });
  final DeliveryOrder order;
  final VoidCallback onAssign;
  final VoidCallback? onDetails;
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
            runSpacing: AppSpacing.xs,
            children: [
              TextButton(
                onPressed: onDetails,
                child: Text(
                  '#${order.number}',
                  style: AppFonts.semiBold16(context),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppDimensions.formMaxWidth,
                ),
                child: Text(
                  order.branch,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.regular14(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${order.customer} · ${order.phone}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.regular14(context),
          ),
          if (order.address.isNotEmpty)
            Text(
              order.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.regular14(context),
            ),
          DeliveryPaymentSummary(order: order),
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
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (onDetails != null)
                OutlinedButton(
                  onPressed: onDetails,
                  child: Text(_labelStatic(context, 'التفاصيل', 'Details')),
                ),
              OutlinedButton(
                onPressed: onAssign,
                child: Text(
                  order.assigned ? S.deliveryReassign : S.deliveryAssign,
                ),
              ),
              if (onHandover != null)
                OutlinedButton.icon(
                  onPressed: onHandover,
                  icon: const AppIcon(AppIcons.sent, size: AppSizes.px18),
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
