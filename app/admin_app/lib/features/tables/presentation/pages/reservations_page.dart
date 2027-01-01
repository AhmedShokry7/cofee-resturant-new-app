import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/dining_enums.dart';
import 'package:admin_app/core/models/dining_reservation.dart';
import 'package:admin_app/core/models/dining_table.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/tables/domain/repositories/dining_table_repository.dart';
import 'package:admin_app/features/tables/presentation/manager/dining_tables_cubit.dart';
import 'package:admin_app/features/tables/presentation/manager/dining_tables_state.dart';
import 'package:admin_app/features/tables/presentation/widgets/customer_event_requests_panel.dart';
import 'package:admin_app/features/tables/presentation/widgets/dining_messages.dart';
import 'package:admin_app/features/tables/presentation/widgets/dining_reservation_panel.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_read_only_hint.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

enum _ReservationsSection { review, spaces, events }

enum _ReviewSection { spaces, events }

enum _BookingsSection { approved, history }

enum _EventsSection { upcoming, archive }

/// One review center for customer table/room bookings and event requests.
class ReservationsPage extends StatefulWidget {
  const ReservationsPage({
    super.key,
    this.cubit,
    this.canManage = false,
    this.isShown = true,
  });
  final bool isShown;

  static const String routeName = '/reservations';

  final DiningTablesCubit? cubit;
  final bool canManage;

  @override
  State<ReservationsPage> createState() => _ReservationsPageState();
}

class _ReservationsPageState extends State<ReservationsPage> {
  late final DiningTablesCubit _cubit;
  late final bool _ownsCubit;
  final Set<String> _pendingActions = <String>{};
  _ReservationsSection _section = _ReservationsSection.review;
  _ReviewSection _reviewSection = _ReviewSection.spaces;
  _BookingsSection _bookingsSection = _BookingsSection.approved;
  _EventsSection _eventsSection = _EventsSection.upcoming;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? DiningTablesCubit();
    if (widget.isShown) _startPolling(initial: true);
  }

  @override
  void didUpdateWidget(covariant ReservationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isShown == widget.isShown) return;
    _refreshTimer?.cancel();
    if (widget.isShown) _startPolling(initial: false);
  }

  void _startPolling({required bool initial}) {
    if (_ownsCubit && initial) {
      _cubit.load();
    } else {
      _cubit.refresh();
    }
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) _cubit.refresh();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _showMessage(String message, {bool error = false}) {
    if (message.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..dismissAppToasts()
      ..showAppToast(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColor.errorColor : null,
        ),
      );
  }

  Future<void> _confirmCustomerReservation(
    DiningReservation reservation,
  ) async {
    if (!widget.canManage || _pendingActions.contains(reservation.id)) return;

    var tableId = reservation.tableId.isEmpty ? null : reservation.tableId;
    if (tableId == null) {
      final room = reservation.reservationType == 'room';
      final candidates = _cubit.state.tables
          .where(
            (table) =>
                table.isActive &&
                table.capacity >= reservation.partySize &&
                (room
                    ? table.area == DiningArea.privateRoom
                    : table.area != DiningArea.privateRoom),
          )
          .toList(growable: false);
      if (candidates.isEmpty) {
        _showMessage(S.customerReservationNoSpaceAvailable, error: true);
        return;
      }
      tableId = await _chooseSpace(candidates);
      if (tableId == null || !mounted) return;
    }

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.customerReservationConfirm),
        content: Text(
          '${S.customerReservationConfirmQuestion}\n${_spaceLabel(reservation, tableId!)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(S.customerReservationConfirm),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    _pendingActions.add(reservation.id);
    try {
      final outcome = await _cubit.reviewCustomerReservation(
        reservationId: reservation.id,
        accept: true,
        tableId: tableId,
      );
      if (!mounted) return;
      _showMessage(
        outcome == CustomerReservationReviewOutcome.success
            ? S.customerReservationConfirmed
            : customerReservationReviewErrorMessage(outcome),
        error: outcome != CustomerReservationReviewOutcome.success,
      );
    } finally {
      _pendingActions.remove(reservation.id);
    }
  }

  Future<String?> _chooseSpace(List<DiningTable> candidates) =>
      showDialog<String>(
        context: context,
        builder: (dialogContext) {
          var selectedId = candidates.first.id;
          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: Text(S.customerReservationChooseSpace),
              content: DropdownButtonFormField<String>(
                initialValue: selectedId,
                decoration: InputDecoration(
                  labelText: S.customerReservationConfirmSpace,
                ),
                items: [
                  for (final table in candidates)
                    DropdownMenuItem(
                      value: table.id,
                      child: Text(
                        '${table.name} · ${S.tableGuests(table.capacity)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => selectedId = value);
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(S.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(selectedId),
                  child: Text(S.customerReservationConfirm),
                ),
              ],
            ),
          );
        },
      );

  String _spaceLabel(DiningReservation reservation, String tableId) {
    final matching = _cubit.state.tables.where((table) => table.id == tableId);
    if (matching.isEmpty) return S.customerReservationUnassigned;
    final name = matching.first.name;
    return reservation.reservationType == 'room'
        ? '${S.tablesAreaPrivateRoom}: $name'
        : S.tableReservationFor(name);
  }

  Future<void> _rejectCustomerReservation(DiningReservation reservation) async {
    if (!widget.canManage || _pendingActions.contains(reservation.id)) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.customerReservationReject),
        content: Text(S.customerReservationRejectConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(S.customerReservationReject),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    _pendingActions.add(reservation.id);
    try {
      final outcome = await _cubit.reviewCustomerReservation(
        reservationId: reservation.id,
        accept: false,
      );
      if (!mounted) return;
      _showMessage(
        outcome == CustomerReservationReviewOutcome.success
            ? S.customerReservationRejected
            : customerReservationReviewErrorMessage(outcome),
        error: outcome != CustomerReservationReviewOutcome.success,
      );
    } finally {
      _pendingActions.remove(reservation.id);
    }
  }

  Widget _sectionTab({
    required _ReservationsSection section,
    required String title,
    required int count,
    required IconData icon,
  }) {
    final selected = _section == section;
    return Expanded(
      child: Material(
        color: selected
            ? Theme.of(context).colorScheme.primary
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          key: Key('reservations-tab-${section.name}'),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => setState(() => _section = section),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  icon,
                  size: 16,
                  color: selected
                      ? AppColor.whiteColor
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    '$title ($count)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected
                          ? AppColor.whiteColor
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: selected
                          ? AppFontWeights.bold
                          : AppFontWeights.medium,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailTab({
    required String keyName,
    required bool selected,
    required VoidCallback onTap,
    required String title,
    required int count,
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Material(
        color: selected ? colors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          key: Key(keyName),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  icon,
                  size: AppSizes.px16,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                      fontWeight: selected
                          ? AppFontWeights.bold
                          : AppFontWeights.medium,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.primaryContainer
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '$count',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _eventRequestsContent({
    required Key key,
    required List<Map<String, dynamic>> requests,
    required String emptyMessage,
    required List<DiningTable> tables,
  }) {
    final panel = CustomerEventRequestsPanel(
      key: key,
      requests: requests,
      emptyMessage: emptyMessage,
      tables: tables,
      canManage: widget.canManage,
      onOffer: _cubit.offerEventRequest,
      onReject: _cubit.rejectEventRequest,
      onDelete: _cubit.deleteEventRequest,
    );
    return requests.isEmpty
        ? Center(child: panel)
        : SingleChildScrollView(child: panel);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<DiningTablesCubit>.value(
      value: _cubit,
      child: BlocBuilder<DiningTablesCubit, DiningTablesState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasData) {
            return const AdminLoadingView();
          }
          if (state.isFailure && !state.hasData) {
            return AdminFailureView(
              message: diningLoadErrorMessage(state.loadFailure),
              onRetry: _cubit.load,
            );
          }

          final eventReviews = state.eventRequests
              .where(
                (row) => const {
                  'pending',
                  'quoted',
                  'quote_declined',
                }.contains(row['status']),
              )
              .toList(growable: false);
          final now = DateTime.now();
          final upcomingEvents = state.eventRequests
              .where((row) {
                if (row['status'] != 'confirmed') return false;
                final end = DateTime.tryParse('${row['quoted_end_at'] ?? ''}')
                    ?.toLocal();
                final start = DateTime.tryParse(
                  '${row['quoted_start_at'] ?? ''}',
                )?.toLocal();
                return (end ?? start)?.isAfter(now) ?? false;
              })
              .toList(growable: false);
          final archivedEvents = state.eventRequests
              .where((row) {
                final status = '${row['status'] ?? ''}';
                if (status == 'rejected' ||
                    status == 'cancelled' ||
                    status == 'quote_expired') {
                  return true;
                }
                if (status != 'confirmed') return false;
                final end = DateTime.tryParse('${row['quoted_end_at'] ?? ''}')
                    ?.toLocal();
                final start = DateTime.tryParse(
                  '${row['quoted_start_at'] ?? ''}',
                )?.toLocal();
                return !((end ?? start)?.isAfter(now) ?? false);
              })
              .toList(growable: false);
          final spaceReviews = state.pendingCustomerReservations.length;
          final eventRequestsFailed = state.eventRequestsLoadFailed;
          final reviewCount = spaceReviews + eventReviews.length;
          final tableCount =
              state.openReservations.length + state.closedReservations.length;
          final eventCount = upcomingEvents.length + archivedEvents.length;
          final selectedBookings = _bookingsSection == _BookingsSection.approved
              ? state.openReservations
              : state.closedReservations;
          final selectedEvents = _eventsSection == _EventsSection.upcoming
              ? upcomingEvents
              : archivedEvents;

          return AdminPageFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminPageHeader(
                  title: S.reservations,
                  subtitle: S.reservationsSubtitle,
                  footer: widget.canManage
                      ? null
                      : AdminReadOnlyHint(message: S.tablesReadOnly),
                ),
                if (state.loadFailure != null ||
                    eventRequestsFailed ||
                    state.customerReservationsLoadFailed) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AdminInlineError(
                    message: eventRequestsFailed
                        ? S.eventRequestsLoadFailed
                        : state.customerReservationsLoadFailed
                        ? S.customerReservationsLoadFailed
                        : diningLoadErrorMessage(state.loadFailure),
                    onRetry: _cubit.refresh,
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest
                        .withValues(alpha: .35),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                  ),
                  child: Row(
                    children: [
                      _sectionTab(
                        section: _ReservationsSection.review,
                        title: S.eventRequestsReview,
                        count: reviewCount,
                        icon: AppIcons.clipboard,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _sectionTab(
                        section: _ReservationsSection.spaces,
                        title: S.reservationsSpaces,
                        count: tableCount,
                        icon: AppIcons.restaurantTable,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _sectionTab(
                        section: _ReservationsSection.events,
                        title: S.reservationsEvents,
                        count: eventCount,
                        icon: AppIcons.gift,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_section == _ReservationsSection.review) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: .35),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: Row(
                      children: [
                        _detailTab(
                          keyName: 'reservations-review-spaces',
                          selected: _reviewSection == _ReviewSection.spaces,
                          onTap: () => setState(
                            () => _reviewSection = _ReviewSection.spaces,
                          ),
                          title: S.reservationsNewRequests,
                          count: spaceReviews,
                          icon: AppIcons.clipboard,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _detailTab(
                          keyName: 'reservations-review-events',
                          selected: _reviewSection == _ReviewSection.events,
                          onTap: () => setState(
                            () => _reviewSection = _ReviewSection.events,
                          ),
                          title: S.eventRequestsReview,
                          count: eventReviews.length,
                          icon: AppIcons.gift,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else if (_section == _ReservationsSection.spaces) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: .35),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: Row(
                      children: [
                        _detailTab(
                          keyName: 'reservations-bookings-approved',
                          selected:
                              _bookingsSection == _BookingsSection.approved,
                          onTap: () => setState(
                            () => _bookingsSection = _BookingsSection.approved,
                          ),
                          title: S.reservationsApproved,
                          count: state.openReservations.length,
                          icon: AppIcons.calendar01,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _detailTab(
                          keyName: 'reservations-bookings-history',
                          selected:
                              _bookingsSection == _BookingsSection.history,
                          onTap: () => setState(
                            () => _bookingsSection = _BookingsSection.history,
                          ),
                          title: S.reservationsHistory,
                          count: state.closedReservations.length,
                          icon: AppIcons.archive,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: .35),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: Row(
                      children: [
                        _detailTab(
                          keyName: 'reservations-events-upcoming',
                          selected: _eventsSection == _EventsSection.upcoming,
                          onTap: () => setState(
                            () => _eventsSection = _EventsSection.upcoming,
                          ),
                          title: S.eventRequestsUpcoming,
                          count: upcomingEvents.length,
                          icon: AppIcons.calendar01,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        _detailTab(
                          keyName: 'reservations-events-archive',
                          selected: _eventsSection == _EventsSection.archive,
                          onTap: () => setState(
                            () => _eventsSection = _EventsSection.archive,
                          ),
                          title: S.eventRequestsArchive,
                          count: archivedEvents.length,
                          icon: AppIcons.archive,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Expanded(
                  child: switch (_section) {
                    _ReservationsSection.review =>
                      _reviewSection == _ReviewSection.spaces
                          ? DiningReservationPanel(
                              key: const ValueKey('review-space-requests'),
                              pendingCustomerRequests:
                                  state.pendingCustomerReservations,
                              open: const <DiningReservation>[],
                              closed: const <DiningReservation>[],
                              emptyMessage: S.reservationsNoNewRequests,
                              canManage: widget.canManage,
                              onConfirmCustomerRequest:
                                  _confirmCustomerReservation,
                              onRejectCustomerRequest:
                                  _rejectCustomerReservation,
                            )
                          : _eventRequestsContent(
                              key: const ValueKey('review-event-requests'),
                              requests: eventReviews,
                              emptyMessage: S.eventRequestsEmpty,
                              tables: state.tables,
                            ),
                    _ReservationsSection.spaces => DiningReservationPanel(
                      key: ValueKey(_bookingsSection),
                      pendingCustomerRequests: const <DiningReservation>[],
                      open: _bookingsSection == _BookingsSection.approved
                          ? selectedBookings
                          : const <DiningReservation>[],
                      closed: _bookingsSection == _BookingsSection.history
                          ? selectedBookings
                          : const <DiningReservation>[],
                      emptyMessage:
                          _bookingsSection == _BookingsSection.approved
                          ? S.reservationsNoApproved
                          : S.reservationsNoHistory,
                      canManage: widget.canManage,
                      onConfirmCustomerRequest: _confirmCustomerReservation,
                      onRejectCustomerRequest: _rejectCustomerReservation,
                    ),
                    _ReservationsSection.events => _eventRequestsContent(
                      key: ValueKey(_eventsSection),
                      requests: selectedEvents,
                      emptyMessage: _eventsSection == _EventsSection.upcoming
                          ? S.eventRequestsUpcomingEmpty
                          : S.eventRequestsArchiveEmpty,
                      tables: state.tables,
                    ),
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
