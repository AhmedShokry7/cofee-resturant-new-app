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
import 'package:admin_app/shared/widgets/admin_page_frame.dart';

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
      return '${S.recurringDateCreatedFilter}: ${S.recurringChooseDates}';
    }
    final lastIncludedDate = _to!.toUtc().add(
      const Duration(hours: 3, days: -1),
    );
    return '${_formatDate(_from)} – ${_formatDate(lastIncludedDate)}';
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
    'pending' => S.recurringAwaiting,
    'completed' => S.recurringConfirmed,
    'skipped' => S.recurringSkipped,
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
                return const Center(child: CircularProgressIndicator());
              }
              if (state.error != null && page == null) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(S.recurringLoadFailed),
                      const SizedBox(height: AppSpacing.sm),
                      FilledButton(
                        onPressed: () => _load(),
                        child: Text(S.retry),
                      ),
                    ],
                  ),
                );
              }
              return AdminPageFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Row(
                        children: [
                          Icon(AppIcons.repeat, color: AppColor.adminAccent),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  S.recurringProductOrders,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                Text(
                                  S.recurringProductOrdersDescription,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: S.refresh,
                            onPressed: () => _load(),
                            icon: const Icon(AppIcons.refresh),
                          ),
                        ],
                      ),
                    ),
                    _filters(state),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          S.recurringLoadFailed,
                          style: TextStyle(color: AppColor.errorColor),
                        ),
                      ),
                    if (state.isLoading) const LinearProgressIndicator(),
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: page?.items.isEmpty != false
                          ? AdminEmptyState(
                              icon: AppIcons.repeat,
                              message: S.recurringNoSchedules,
                              hint: S.recurringProductOrdersDescription,
                            )
                          : ListView.separated(
                              itemCount: page!.items.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (context, index) =>
                                  _scheduleCard(page.items[index]),
                            ),
                    ),
                    _pagination(page),
                  ],
                ),
              );
            },
          ),
    );
  }

  Widget _filters(AdminRecurringProductOrdersState state) {
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: constraints.maxWidth.clamp(0, 340).toDouble(),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(AppIcons.search01),
                hintText: S.recurringSearchHint,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                _searchTimer?.cancel();
                _searchTimer = Timer(
                  const Duration(milliseconds: 350),
                  () => _load(offset: 0),
                );
              },
            ),
          ),
          SizedBox(
            width: constraints.maxWidth.clamp(0, 230).toDouble(),
            child: DropdownButtonFormField<String>(
              initialValue: _branchId ?? '',
              decoration: InputDecoration(labelText: S.recurringBranch),
              isExpanded: true,
              items: [
                DropdownMenuItem(
                  value: '',
                  child: _filterLabel(S.recurringAllBranches),
                ),
                for (final branch in state.branches)
                  DropdownMenuItem(
                    value: branch['id']?.toString() ?? '',
                    child: Text(
                      AppLocale.instance.isArabic
                          ? (branch['name_ar'] ?? branch['name_en'] ?? '')
                                .toString()
                          : (branch['name_en'] ?? branch['name_ar'] ?? '')
                                .toString(),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
              ],
              onChanged: (value) {
                setState(
                  () => _branchId = value?.isEmpty == true ? null : value,
                );
                _load(offset: 0);
              },
            ),
          ),
          SizedBox(
            width: constraints.maxWidth.clamp(0, 220).toDouble(),
            child: DropdownButtonFormField<String>(
              initialValue: _status ?? 'all',
              decoration: InputDecoration(labelText: S.status),
              isExpanded: true,
              items: [
                DropdownMenuItem(
                  value: 'all',
                  child: _filterLabel(S.recurringAllStatuses),
                ),
                DropdownMenuItem(
                  value: 'active',
                  child: _filterLabel(S.recurringActive),
                ),
                DropdownMenuItem(
                  value: 'new',
                  child: _filterLabel(S.recurringNew),
                ),
                DropdownMenuItem(
                  value: 'upcoming',
                  child: _filterLabel(S.recurringUpcoming),
                ),
                DropdownMenuItem(
                  value: 'awaiting_confirmation',
                  child: _filterLabel(S.recurringAwaitingConfirmation),
                ),
                DropdownMenuItem(
                  value: 'confirmed',
                  child: _filterLabel(S.recurringConfirmed),
                ),
                DropdownMenuItem(
                  value: 'skipped',
                  child: _filterLabel(S.recurringSkipped),
                ),
                DropdownMenuItem(
                  value: 'paused',
                  child: _filterLabel(S.recurringPaused),
                ),
                DropdownMenuItem(
                  value: 'cancelled',
                  child: _filterLabel(S.recurringCancelled),
                ),
              ],
              onChanged: (value) {
                setState(() => _status = value == 'all' ? null : value);
                _load(offset: 0);
              },
            ),
          ),
          OutlinedButton.icon(
            onPressed: _chooseDates,
            icon: const Icon(AppIcons.calendar01),
            label: Text(_dateFilterLabel),
          ),
          if (_from != null)
            IconButton(
              tooltip: S.clearSearch,
              onPressed: () {
                setState(() {
                  _from = null;
                  _to = null;
                });
                _load(offset: 0);
              },
              icon: const Icon(AppIcons.cancel01),
            ),
        ],
      ),
    );
  }

  Widget _filterLabel(String value) =>
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis);

  Widget _scheduleCard(AdminRecurringProductSchedule schedule) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final stateText = _statusLabel(schedule.status);
    final customer = schedule.customerName?.trim().isNotEmpty == true
        ? schedule.customerName!
        : S.recurringCustomer;
    final itemSummary = schedule.items
        .map((item) => '${_itemName(item)} × ${item.quantity}')
        .join(AppLocale.instance.isArabic ? '، ' : ', ');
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
                    child: Text(
                      customer,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? AppColor.darkSurfaceContainer
                          : schedule.status == 'active'
                          ? AppColor.trendPositiveSurface
                          : AppColor.lightGreyColor,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      stateText,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: dark
                            ? AppColor.darkText
                            : schedule.status == 'active'
                            ? AppColor.adminStatusSafe
                            : AppColor.adminBody,
                      ),
                    ),
                  ),
                ],
              ),
              if (schedule.customerPhone?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    schedule.customerPhone!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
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
              const SizedBox(height: AppSpacing.xs),
              Text(itemSummary, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.recurringEstimatedOrderValue,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          _money(schedule.estimatedTotal),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                  if (schedule.pendingCount > 0)
                    Chip(
                      avatar: const Icon(AppIcons.alarmClock),
                      label: Text(
                        '${schedule.pendingCount} · ${S.recurringAwaitingConfirmation}',
                      ),
                    ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? AppIcons.arrowLeft01
                        : AppIcons.arrowRight01,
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

  Widget _meta(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: AppSizes.px16, color: AppColor.adminMuted),
      const SizedBox(width: AppSpacing.xxs),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );

  Widget _pagination(AdminRecurringProductSchedulePage? page) {
    if (page == null || page.total == 0) return const SizedBox.shrink();
    final first = page.offset + 1;
    final last = (page.offset + page.items.length).clamp(0, page.total);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(S.recurringRowsLabel(first, last, page.total))),
          IconButton(
            tooltip: S.recurringPreviousPage,
            onPressed: page.offset == 0
                ? null
                : () => _load(offset: page.offset - _pageSize),
            icon: Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? AppIcons.arrowRight01
                  : AppIcons.arrowLeft01,
            ),
          ),
          IconButton(
            tooltip: S.recurringNextPage,
            onPressed: page.offset + page.items.length >= page.total
                ? null
                : () => _load(offset: page.offset + _pageSize),
            icon: Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? AppIcons.arrowLeft01
                  : AppIcons.arrowRight01,
            ),
          ),
        ],
      ),
    );
  }
}
