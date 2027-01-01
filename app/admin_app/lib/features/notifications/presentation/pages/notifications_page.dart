import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification.dart';
import 'package:admin_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:admin_app/features/notifications/presentation/manager/admin_notifications_cubit.dart';
import 'package:admin_app/features/notifications/presentation/manager/admin_notifications_state.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_actions_menu.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_bulk_bar.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_compose_dialog.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_details_dialog.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_campaign_summary_dialog.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_directory.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_format.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_page_body.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_push_setup_dialog.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.searchController,
    this.canSend = false,
    this.canManage = false,
    this.cubit,
  });

  static const String routeName = '/notifications';

  final AdminSearchController searchController;
  final bool canSend;
  final bool canManage;
  final AdminNotificationsCubit? cubit;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final AdminNotificationsCubit _cubit;
  late final bool _ownsCubit;
  final Set<String> _pending = <String>{};

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminNotificationsCubit();
    if (_ownsCubit) {
      _load();
      _cubit.startLiveUpdates();
    }
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(NotificationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Future<void> _load() => _cubit.load();

  Future<void> _refresh() => _cubit.refresh();

  void _onSearch(String query) => _cubit.updateSearch(query);

  void _onDirectorySearch(String value) {
    _cubit.updateSearch(value);
    widget.searchController.update(value);
  }

  void _clearFilters() {
    _cubit.clearFilters();
    widget.searchController.clear();
  }

  void _openSetup() {
    if (!widget.canManage) return;
    showNotificationPushSetupDialog(
      context: context,
      health: _cubit.state.pushHealth,
    );
  }

  Future<void> _compose() async {
    final result = await showNotificationComposeDialog(
      context: context,
      cubit: _cubit,
    );
    if (!mounted || result == null) return;
    _showMessage(
      S.notificationsSendSuccess(result.recipients, result.pushReady),
    );
  }

  Future<void> _openDetails(AdminNotification notification) async {
    if (notification.isCampaignSummary) {
      await showNotificationCampaignSummaryDialog(
        context: context,
        notification: notification,
        loadDeliveries: ({search, required offset}) =>
            _cubit.loadCampaignDeliveries(
              campaignId: notification.campaign!.id,
              search: search,
              offset: offset,
            ),
      );
      return;
    }
    final action = await showNotificationDetailsDialog(
      context: context,
      notification: notification,
      canSend: widget.canSend,
      canManage: widget.canManage,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case NotificationDetailsAction.toggleRead:
        await _toggleRead(notification);
      case NotificationDetailsAction.resend:
        await _resend(notification);
      case NotificationDetailsAction.delete:
        await _delete(notification);
    }
  }

  void _handleAction(
    AdminNotification notification,
    NotificationAction action,
  ) {
    switch (action) {
      case NotificationAction.details:
        _openDetails(notification);
      case NotificationAction.toggleRead:
        _toggleRead(notification);
      case NotificationAction.resend:
        _resend(notification);
      case NotificationAction.delete:
        _delete(notification);
    }
  }

  Future<void> _toggleRead(AdminNotification notification) async {
    if (!_pending.add(notification.id)) return;
    try {
      final outcome = await _cubit.setRead(
        notification.id,
        !notification.isRead,
      );
      if (!mounted) return;
      switch (outcome) {
        case NotificationMutationOutcome.success:
          _showMessage(
            notification.isRead
                ? S.notificationsMarkedUnreadToast
                : S.notificationsMarkedReadToast,
          );
        case NotificationMutationOutcome.notFound:
          _showMessage(S.notificationsNotFound, error: true);
        case NotificationMutationOutcome.failed:
          _showMessage(S.notificationsToggleFailed, error: true);
      }
    } finally {
      _pending.remove(notification.id);
    }
  }

  Future<void> _resend(AdminNotification notification) async {
    if (!_pending.add(notification.id)) return;
    try {
      final result = await _cubit.resend(notification.id);
      if (!mounted) return;
      if (result.ok && result.queued) {
        _showMessage(S.notificationsResendQueued);
        return;
      }
      final reason = result.reason;
      if (reason == 'push_not_configured') {
        _showMessage(S.notificationsResendNotConfigured);
        return;
      }
      if (reason == 'not_found') {
        _showMessage(S.notificationsNotFound, error: true);
        return;
      }
      _showMessage(S.notificationsResendFailed, error: true);
    } finally {
      _pending.remove(notification.id);
    }
  }

  Future<void> _delete(AdminNotification notification) async {
    if (_pending.contains(notification.id)) return;
    final confirmed = await _confirmDelete(notification);
    if (confirmed != true || !mounted) return;
    _pending.add(notification.id);
    showUndoableDelete(
      context,
      deletedMessage: S.notificationsDeletedToast,
      onCommit: () async {
        try {
          final outcome = await _cubit.delete(notification.id);
          if (!mounted) return;
          switch (outcome) {
            case NotificationMutationOutcome.success:
              break;
            case NotificationMutationOutcome.notFound:
              _showMessage(S.notificationsNotFound, error: true);
            case NotificationMutationOutcome.failed:
              _showMessage(S.notificationsDeleteFailed, error: true);
          }
        } finally {
          _pending.remove(notification.id);
        }
      },
      onSettled: () => _pending.remove(notification.id),
    );
  }

  Future<void> _selectAllMatching() async {
    final outcome = await _cubit.selectAllMatching();
    if (!mounted) return;
    switch (outcome) {
      case NotificationBulkSelectOutcome.selected:
        _showMessage(
          S.notificationsBulkSelectedCount(_cubit.state.selectedIds.length),
        );
      case NotificationBulkSelectOutcome.none:
        _showMessage(S.notificationsBulkNoMatching, error: true);
      case NotificationBulkSelectOutcome.tooMany:
        _showMessage(S.notificationsBulkTooMany, error: true);
      case NotificationBulkSelectOutcome.failed:
        _showMessage(S.notificationsBulkFailed, error: true);
      case NotificationBulkSelectOutcome.busy:
        break;
    }
  }

  Future<void> _bulkDelete() async {
    final count = _cubit.state.selectedIds.length;
    if (count == 0 || _cubit.state.isBulkBusy) return;
    final confirmed = await showNotificationBulkDeleteDialog(
      context,
      count: count,
    );
    if (confirmed != true || !mounted) return;
    showUndoableDelete(
      context,
      deletedMessage: S.notificationsBulkDeletedToast(count),
      onCommit: () async {
        final result = await _cubit.deleteSelected();
        if (!mounted || result == null) return;
        final failed =
            result.unprocessedIds.length + result.protectedIds.length;
        if (result.deletedCount > 0 && failed == 0) {
          return;
        } else if (result.deletedCount > 0) {
          _showMessage(
            S.notificationsBulkPartial(result.deletedCount, failed),
            error: true,
          );
        } else if (result.protectedIds.isNotEmpty) {
          _showMessage(S.notificationsBulkProtected, error: true);
        } else {
          _showMessage(S.notificationsBulkFailed, error: true);
        }
      },
    );
  }

  Future<bool?> _confirmDelete(AdminNotification notification) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          title: Text(
            S.notificationsDeleteTitle,
            style: TextStyle(
              fontSize: AppFontSizes.size15,
              fontWeight: AppFontWeights.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          content: Text(
            S.notificationsDeleteMessage(
              notificationCustomerName(notification),
            ),
            style: const TextStyle(
              fontSize: AppFontSizes.size11_5,
              height: AppTextHeights.line1_6,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(S.cancel),
            ),
            FilledButton(
              key: const Key('notification-delete-confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColor.errorColor,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              child: Text(
                S.notificationsDeleteConfirm,
                style: const TextStyle(
                  fontSize: AppFontSizes.size11,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showMessage(String message, {bool error = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..dismissAppToasts()
      ..showAppToast(
        SnackBar(
          content: Text(localizeDigits(message)),
          backgroundColor: error ? AppColor.errorColor : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminNotificationsCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminNotificationsCubit, AdminNotificationsState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasData) {
            return const AdminLoadingView();
          }
          if (state.isFailure && !state.hasData) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _load,
            );
          }
          return NotificationPageBody(
            metrics: state.metrics,
            health: state.pushHealth,
            canSend: widget.canSend,
            canManage: widget.canManage,
            refreshingHealth: state.isRefreshingRows,
            onCompose: _compose,
            onRecheck: _refresh,
            onSetup: _openSetup,
            errorMessage: state.isFailure ? state.errorMessage : null,
            onRefresh: _refresh,
            directory: NotificationDirectory(
              notifications: state.notifications,
              total: state.total,
              page: state.page,
              pages: state.pages,
              pageSize: state.pageSize,
              search: state.search,
              type: state.type,
              readFilter: state.readFilter,
              pushFilter: state.pushFilter,
              campaignFilter: state.campaignFilter,
              dateFrom: state.dateFrom,
              dateTo: state.dateTo,
              isRefreshingRows: state.isRefreshingRows,
              canSend: widget.canSend,
              canManage: widget.canManage,
              onSearchChanged: _onDirectorySearch,
              onTypeChanged: _cubit.setType,
              onReadChanged: _cubit.setReadFilter,
              onPushChanged: _cubit.setPushFilter,
              onCampaignChanged: _cubit.setCampaignFilter,
              onDateChanged: _cubit.setDateFilter,
              onClearFilters: _clearFilters,
              onPageChanged: _cubit.setPage,
              onOpen: _openDetails,
              onAction: _handleAction,
              selectedIds: state.selectedIds,
              selectedAllMatching: state.selectedAllMatching,
              isBulkBusy: state.isBulkBusy,
              onToggleSelection: _cubit.toggleRowSelection,
              onTogglePageSelection: _cubit.setPageSelection,
              onSelectAllMatching: _selectAllMatching,
              onClearSelection: _cubit.clearSelection,
              onBulkDelete: _bulkDelete,
            ),
          );
        },
      ),
    );
  }
}
