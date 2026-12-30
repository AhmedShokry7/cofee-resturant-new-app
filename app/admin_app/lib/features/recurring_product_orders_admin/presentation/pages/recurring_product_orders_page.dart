import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/recurring_product_orders_admin/data/repositories/admin_recurring_product_order_repository.dart';
import 'package:admin_app/features/recurring_product_orders_admin/domain/entities/admin_recurring_product_schedule.dart';
import 'package:admin_app/features/recurring_product_orders_admin/presentation/manager/admin_recurring_product_orders_cubit.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_directory_page_layout.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_pagination.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';
import 'package:admin_app/features/recurring_product_orders_admin/presentation/widgets/recurring_product_orders_metrics_cards.dart';
import 'package:admin_app/features/recurring_product_orders_admin/presentation/widgets/recurring_product_orders_table.dart';

class RecurringProductOrdersPage extends StatefulWidget {
  const RecurringProductOrdersPage({super.key, this.repository});

  final AdminRecurringProductOrderRepository? repository;

  @override
  State<RecurringProductOrdersPage> createState() =>
      _RecurringProductOrdersPageState();
}

class _RecurringProductOrdersPageState
    extends State<RecurringProductOrdersPage> {
  late final AdminRecurringProductOrdersCubit _cubit;
  late final bool _ownsCubit;
  final _search = TextEditingController();
  Timer? _searchTimer;
  String? _branchId;
  String? _status;
  DateTime? _from;
  DateTime? _to;
  int _offset = 0;
  static const _pageSize = 25;
  static const _statusOptions = <String?>[
    'active',
    'new',
    'upcoming',
    'awaiting_confirmation',
    'confirmed',
    'skipped',
    'paused',
    'cancelled',
  ];

  @override
  void initState() {
    super.initState();
    _ownsCubit = true;
    _cubit = AdminRecurringProductOrdersCubit(
      widget.repository ?? AdminRecurringProductOrderRepository(),
    );
    _load();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Future<void> _load({int? offset}) async {
    if (offset != null) _offset = offset;
    await _cubit.load(
      search: _search.text,
      branchId: _branchId,
      status: _status,
      from: _from,
      to: _to,
      limit: _pageSize,
      offset: _offset,
    );
  }

  DateTime _saudiStart(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day, -3);

  DateTime _saudiEnd(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day + 1, -3);

  String _formatDate(DateTime? value) {
    if (value == null) return S.recurringUnknown;
    final riyadh = value.toUtc().add(const Duration(hours: 3));
    return '${riyadh.day.toString().padLeft(2, '0')}/${riyadh.month.toString().padLeft(2, '0')}/${riyadh.year}';
  }

  String _formatDateTime(DateTime? value) {
    if (value == null) return S.recurringUnknown;
    final riyadh = value.toUtc().add(const Duration(hours: 3));
    return '${_formatDate(value)} · ${riyadh.hour.toString().padLeft(2, '0')}:${riyadh.minute.toString().padLeft(2, '0')}';
  }

  String get _dateFilterLabel {
    if (_from == null || _to == null) {
      return S.recurringDateCreatedFilter;
    }
    final lastIncludedDate = _to!.toUtc().add(
      const Duration(hours: 3, days: -1),
    );
    return '${_formatDate(_from)} – ${_formatDate(lastIncludedDate)}';
  }

  bool get _hasActiveFilters =>
      _search.text.trim().isNotEmpty ||
      _branchId != null ||
      _status != null ||
      _from != null;

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    setState(() {});
    _searchTimer = Timer(
      const Duration(milliseconds: 350),
      () => _load(offset: 0),
    );
  }

  void _setStatusFilter(String? value) {
    if (_status == value) return;
    setState(() => _status = value);
    _load(offset: 0);
  }

  void _setBranchFilter(String? value) {
    if (_branchId == value) return;
    setState(() => _branchId = value);
    _load(offset: 0);
  }

  void _clearFilters() {
    _searchTimer?.cancel();
    _search.clear();
    setState(() {
      _branchId = null;
      _status = null;
      _from = null;
      _to = null;
    });
    _load(offset: 0);
  }

  String _frequency(AdminRecurringProductSchedule schedule) =>
      S.recurringInterval(schedule.intervalValue, schedule.recurrenceType);

  String _branchName(AdminRecurringProductSchedule schedule) =>
      AppLocale.instance.isArabic
      ? schedule.branchNameAr ?? schedule.branchNameEn ?? schedule.branchId
      : schedule.branchNameEn ?? schedule.branchNameAr ?? schedule.branchId;

  String _itemName(AdminRecurringProductItem item) =>
      AppLocale.instance.isArabic
      ? item.nameAr.isNotEmpty
            ? item.nameAr
            : item.nameEn
      : item.nameEn.isNotEmpty
      ? item.nameEn
      : item.nameAr;

  String _statusLabel(String status) => switch (status) {
    'active' => S.recurringActive,
    'paused' => S.recurringPaused,
    'cancelled' => S.recurringCancelled,
    'expired' => S.recurringExpired,
    'new' => S.recurringNew,
    'upcoming' => S.recurringUpcoming,
    'awaiting_confirmation' => S.recurringAwaitingConfirmation,
    'confirmed' => S.recurringConfirmed,
    'skipped' => S.recurringSkipped,
    'pending' => S.recurringAwaiting,
    'completed' => S.recurringConfirmed,
    'failed' => S.recurringFailed,
    _ => status,
  };

  String _money(double value) {
    final amount = value.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '');
    return AppLocale.instance.isArabic ? '$amount ر.س' : '$amount SAR';
  }

  Future<void> _chooseDates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
      initialDateRange: _from == null || _to == null
          ? null
          : DateTimeRange(
              start: _from!.toUtc().add(const Duration(hours: 3)),
              end: _to!.toUtc().add(const Duration(hours: 3, days: -1)),
            ),
    );
    if (range == null) return;
    setState(() {
      _from = _saudiStart(range.start);
      _to = _saudiEnd(range.end);
    });
    await _load(offset: 0);
  }

  Future<void> _setStatus(
    AdminRecurringProductSchedule schedule,
    String nextStatus,
  ) async {
    final ok = await _cubit.setStatus(
      id: schedule.id,
      status: nextStatus,
      search: _search.text,
      branchId: _branchId,
      statusFilter: _status,
      from: _from,
      to: _to,
      limit: _pageSize,
      offset: _offset,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? S.recurringStatusUpdated : S.recurringStatusUpdateFailed,
        ),
      ),
    );
    if (ok) Navigator.of(context).pop();
  }

  Future<void> _openDetails(AdminRecurringProductSchedule schedule) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppDimensions.dialogWideWidth,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          schedule.name?.trim().isNotEmpty == true
                              ? schedule.name!
                              : S.recurringDetails,
                          style: Theme.of(dialogContext).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: S.close,
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(AppIcons.cancel01),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _detailRow(
                    S.recurringCustomer,
                    schedule.customerName ?? S.recurringUnknown,
                  ),
                  if (schedule.customerPhone?.isNotEmpty == true)
                    _detailRow(S.recurringPhone, schedule.customerPhone!),
                  _detailRow(S.recurringBranch, _branchName(schedule)),
                  _detailRow(S.recurringFrequency, _frequency(schedule)),
                  _detailRow(
                    S.recurringCreatedAt,
                    _formatDateTime(schedule.createdAt),
                  ),
                  _detailRow(
                    S.recurringNextOccurrence,
                    _formatDateTime(schedule.nextRunAt),
                  ),
                  _detailRow(
                    S.fulfillmentType,
                    schedule.fulfillmentType == 'delivery'
                        ? S.recurringDelivery
                        : S.recurringPickup,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    S.recurringProducts,
                    style: Theme.of(dialogContext).textTheme.titleSmall,
                  ),
                  for (final item in schedule.items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${_itemName(item)} × ${item.quantity}'),
                      subtitle: Text(
                        item.available
                            ? S.recurringPriceCurrent
                            : S.recurringProductUnavailable,
                      ),
                      trailing: Text(_money(item.lineEstimate ?? 0)),
                    ),
                  const Divider(),
                  _detailRow(
                    S.recurringSubtotal,
                    _money(schedule.estimatedSubtotal),
                  ),
                  _detailRow(S.recurringTax, _money(schedule.estimatedTax)),
                  if (schedule.estimatedDeliveryFee > 0)
                    _detailRow(
                      S.recurringDelivery,
                      _money(schedule.estimatedDeliveryFee),
                    ),
                  _detailRow(
                    S.recurringEstimatedOrderValue,
                    _money(schedule.estimatedTotal),
                  ),
                  Text(
                    S.recurringEstimatedNotRevenue,
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                  if (schedule.occurrences.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      S.recurringOccurrences,
                      style: Theme.of(dialogContext).textTheme.titleSmall,
                    ),
                    for (final occurrence in schedule.occurrences)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(_occurrenceIcon(occurrence.status)),
                        title: Text(_statusLabel(occurrence.status)),
                        subtitle: Text(
                          _formatDateTime(occurrence.scheduledFor),
                        ),
                        trailing: occurrence.orderNumber == null
                            ? null
                            : Text(
                                '${S.recurringOrderNumber} ${occurrence.orderNumber}',
                              ),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (schedule.status == 'active')
                        OutlinedButton.icon(
                          onPressed: () => _setStatus(schedule, 'paused'),
                          icon: const Icon(AppIcons.pause),
                          label: Text(S.recurringPause),
                        ),
                      if (schedule.status == 'paused')
                        OutlinedButton.icon(
                          onPressed: () => _setStatus(schedule, 'active'),
                          icon: const Icon(AppIcons.play),
                          label: Text(S.recurringResume),
                        ),
                      if (schedule.status == 'active' ||
                          schedule.status == 'paused')
                        TextButton.icon(
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: dialogContext,
                              builder: (confirmContext) => AlertDialog(
                                content: Text(S.recurringConfirmCancel),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(confirmContext).pop(false),
                                    child: Text(S.cancel),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(confirmContext).pop(true),
                                    child: Text(S.recurringCancel),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true && mounted) {
                              _setStatus(schedule, 'cancelled');
                            }
                          },
                          icon: const Icon(AppIcons.cancel01),
                          label: Text(S.recurringCancel),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: AppDimensions.dialogFormWidth / 3,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );

  IconData _occurrenceIcon(String status) => switch (status) {
    'completed' => AppIcons.checkmarkCircle01,
    'skipped' => AppIcons.cancelCircle,
    'pending' => AppIcons.alarmClock,
    _ => AppIcons.informationCircle,
  };

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child:
          BlocBuilder<
            AdminRecurringProductOrdersCubit,
            AdminRecurringProductOrdersState
          >(
            builder: (context, state) {
              final page = state.page;
              if (state.isLoading && page == null) {
                return const AdminLoadingView();
              }
              if (state.error != null && page == null) {
                return AdminFailureView(
                  message: S.recurringLoadFailed,
                  onRetry: _load,
                );
              }
              return AdminPageFrame(
                child: AdminDirectoryPageLayout(
                  sections: [
                    AdminPageHeader(
                      title: S.recurringProductOrders,
                      subtitle: S.recurringProductOrdersDescription,
                      actions: [
                        IconButton(
                          tooltip: S.refresh,
                          onPressed: _load,
                          icon: const Icon(AppIcons.refresh),
                        ),
                      ],
                    ),
                    if (state.error != null)
                      AdminInlineError(
                        message: S.recurringLoadFailed,
                        onRetry: _load,
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    RecurringProductOrdersMetricsCards(
                      schedules: page?.items ?? const [],
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  directory: _directory(state),
                ),
              );
            },
          ),
    );
  }

  Widget _directory(AdminRecurringProductOrdersState state) {
    final page = state.page;
    final hasSchedules = page?.items.isNotEmpty == true;
    return AdminDirectoryPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _filters(state),
          if (state.isLoading) ...[
            const SizedBox(height: AppSpacing.sm),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: AppSizes.px14),
          Expanded(
            child: !hasSchedules
                ? AdminEmptyState(
                    icon: _hasActiveFilters
                        ? AppIcons.search01
                        : AppIcons.repeat,
                    message: _hasActiveFilters
                        ? S.recurringNoMatches
                        : S.recurringNoSchedules,
                    hint: _hasActiveFilters
                        ? null
                        : S.recurringProductOrdersDescription,
                    action: _hasActiveFilters
                        ? TextButton(
                            onPressed: _clearFilters,
                            child: Text(S.clearFilters),
                          )
                        : null,
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 840) {
                        return ListView.separated(
                          itemCount: page!.items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) =>
                              _scheduleCard(page.items[index]),
                        );
                      }
                      return RecurringProductOrdersTable(
                        schedules: page!.items,
                        customerLabel: (schedule) =>
                            schedule.customerName?.trim().isNotEmpty == true
                            ? schedule.customerName!
                            : S.recurringCustomer,
                        scheduleLabel: _frequency,
                        productsLabel: _productsSummary,
                        branchLabel: _branchName,
                        nextOccurrenceLabel: (schedule) =>
                            _formatDateTime(schedule.nextRunAt),
                        estimatedValueLabel: (schedule) =>
                            _money(schedule.estimatedTotal),
                        statusLabel: _statusLabel,
                        statusColor: _statusColor,
                        onOpen: _openDetails,
                      );
                    },
                  ),
          ),
          if (page != null && page.total > 0)
            AdminPagination(
              page: page.offset ~/ (page.limit > 0 ? page.limit : _pageSize),
              pages: (page.total / (page.limit > 0 ? page.limit : _pageSize))
                  .ceil(),
              count: page.total,
              pageSize: page.limit > 0 ? page.limit : _pageSize,
              labelBuilder: S.recurringRowsLabel,
              onChanged: (value) => _load(
                offset: value * (page.limit > 0 ? page.limit : _pageSize),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filters(AdminRecurringProductOrdersState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final searchWidth =
            constraints.maxWidth < AppDimensions.searchFieldWidth
            ? constraints.maxWidth
            : AppDimensions.searchFieldWidth;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: searchWidth,
              child: AdminSearchField(
                controller: _search,
                onChanged: _onSearchChanged,
                hintText: S.recurringSearchHint,
              ),
            ),
            AdminFilterButton<String?>(
              filter: _status,
              options: _statusOptions,
              optionLabel: (value) => _statusLabel(value!),
              onFilterChanged: _setStatusFilter,
              buttonLabel: S.status,
              allLabel: S.recurringAllStatuses,
              allValue: null,
              hasActiveFilter: _status != null,
              onClearFilter: () => _setStatusFilter(null),
            ),
            AdminFilterButton<String?>(
              filter: _branchId,
              options: [
                for (final branch in state.branches)
                  if (branch['id']?.toString().isNotEmpty == true)
                    branch['id'].toString(),
              ],
              optionLabel: (value) => _branchOptionName(state.branches, value!),
              onFilterChanged: _setBranchFilter,
              buttonLabel: S.recurringBranch,
              buttonIcon: AppIcons.store01,
              allLabel: S.recurringAllBranches,
              allValue: null,
              hasActiveFilter: _branchId != null,
              onClearFilter: () => _setBranchFilter(null),
            ),
            AdminToolbarButton(
              label: _dateFilterLabel,
              icon: AppIcons.calendar01,
              active: _from != null,
              onPressed: _chooseDates,
            ),
            if (_hasActiveFilters)
              AdminToolbarButton(
                label: S.clearFilters,
                icon: AppIcons.cancel01,
                onPressed: _clearFilters,
              ),
          ],
        );
      },
    );
  }

  String _branchOptionName(List<Map<String, dynamic>> branches, String id) {
    final branch = branches.where((value) => value['id']?.toString() == id);
    if (branch.isEmpty) return id;
    final value = branch.first;
    return AppLocale.instance.isArabic
        ? (value['name_ar'] ?? value['name_en'] ?? id).toString()
        : (value['name_en'] ?? value['name_ar'] ?? id).toString();
  }

  String _productsSummary(AdminRecurringProductSchedule schedule) => schedule
      .items
      .map((item) => '${_itemName(item)} × ${item.quantity}')
      .join(AppLocale.instance.isArabic ? '، ' : ', ');

  Color _statusColor(String status) => switch (status) {
    'active' => AppColor.adminStatusSafe,
    'pending' || 'awaiting_confirmation' => AppColor.adminWarning,
    'cancelled' || 'expired' || 'failed' => AppColor.errorColor,
    _ => AppColor.adminInfo,
  };

  Widget _scheduleCard(AdminRecurringProductSchedule schedule) {
    final customer = schedule.customerName?.trim().isNotEmpty == true
        ? schedule.customerName!
        : S.recurringCustomer;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetails(schedule),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (schedule.customerPhone?.isNotEmpty == true)
                          Text(
                            schedule.customerPhone!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AdminStatusBadge(
                    label: _statusLabel(schedule.status),
                    color: _statusColor(schedule.status),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                schedule.name?.trim().isNotEmpty == true
                    ? schedule.name!
                    : _frequency(schedule),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                _productsSummary(schedule),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  _meta(AppIcons.store01, _branchName(schedule)),
                  _meta(AppIcons.repeat, _frequency(schedule)),
                  _meta(
                    AppIcons.calendar01,
                    '${S.recurringNextOccurrence}: ${_formatDateTime(schedule.nextRunAt)}',
                  ),
                  _meta(
                    AppIcons.clock01,
                    '${S.recurringCreatedAt}: ${_formatDate(schedule.createdAt)}',
                  ),
                ],
              ),
              const Divider(),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${S.recurringEstimatedOrderValue}: ${_money(schedule.estimatedTotal)}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (schedule.pendingCount > 0)
                    Text(
                      '${schedule.pendingCount} · ${S.recurringAwaitingConfirmation}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              Text(
                S.recurringEstimatedNotRevenue,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String label) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: AppDimensions.dialogFormWidth),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppSizes.px16, color: AppColor.adminMuted),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}
