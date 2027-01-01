import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification_delivery.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_badges.dart';
import 'package:admin_app/features/notifications/presentation/widgets/notification_format.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

Future<void> showNotificationCampaignSummaryDialog({
  required BuildContext context,
  required AdminNotification notification,
  required Future<AdminNotificationDeliveryPage> Function({
    String? search,
    required int offset,
  })
  loadDeliveries,
}) => showDialog<void>(
  context: context,
  builder: (context) => _CampaignSummaryDialog(
    notification: notification,
    loadDeliveries: loadDeliveries,
  ),
);

class _CampaignSummaryDialog extends StatelessWidget {
  const _CampaignSummaryDialog({
    required this.notification,
    required this.loadDeliveries,
  });

  final AdminNotification notification;
  final Future<AdminNotificationDeliveryPage> Function({
    String? search,
    required int offset,
  })
  loadDeliveries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final campaign = notification.campaign!;
    final push = notification.push;
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: adminDialogInsetPadding(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: screen.height * .86,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdminDialogHeader(
              title: S.notificationsDetailsCampaign,
              subtitle: notificationAudienceLabel(campaign.audience),
              onClose: () => Navigator.of(context).pop(),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      notificationTitle(notification),
                      style: TextStyle(
                        color: adminHeadingColor(theme),
                        fontSize: AppFontSizes.size14,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: AppSizes.px4),
                    Text(
                      notificationExcerpt(notification) ?? '',
                      style: TextStyle(
                        color: adminMutedColor(theme),
                        fontSize: AppFontSizes.size10,
                        height: AppTextHeights.line1_6,
                      ),
                    ),
                    if (notification.imageUrl != null) ...[
                      const SizedBox(height: AppSizes.px10),
                      AdminNetworkThumb(
                        imageUrl: notification.imageUrl!,
                        width: 180,
                        height: 92,
                      ),
                    ],
                    const SizedBox(height: AppSizes.px14),
                    _DetailBlock(
                      title: S.notificationsDetailsRecipients(
                        campaign.recipientCount,
                      ),
                      children: [
                        _DetailLine(
                          label: S.notificationsCampaignRead(
                            campaign.readCount,
                          ),
                        ),
                        _DetailLine(
                          label: S.notificationsCampaignUnread(
                            campaign.unreadCount,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.px10),
                    _DetailBlock(
                      title: S.notificationsDetailsPush,
                      children: [
                        NotificationPushBadge(state: push.state),
                        const SizedBox(height: AppSizes.px6),
                        _DetailLine(
                          label: S.notificationsDetailsDelivered(push.sent),
                          color: AppColor.trendPositive,
                        ),
                        if (push.failed > 0)
                          _DetailLine(
                            label: S.notificationsDetailsFailed(push.failed),
                            color: AppColor.trendNegative,
                          ),
                        if (push.invalidToken > 0)
                          _DetailLine(
                            label: S.notificationsDetailsInvalid(
                              push.invalidToken,
                            ),
                            color: AppColor.trendNegative,
                          ),
                        if (push.skipped > 0)
                          _DetailLine(
                            label: S.notificationsDetailsSkipped(push.skipped),
                            color: AppColor.adminWarning,
                          ),
                        if (push.lastError != null)
                          _DetailLine(
                            label: notificationDeliveryReasonLabel(
                              push.lastError,
                            ),
                          ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (context) => _CampaignDeliveryDialog(
                                loadDeliveries: loadDeliveries,
                              ),
                            ),
                            child: Text(S.notificationsCampaignDeliveryDetails),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.px10),
                    _DetailBlock(
                      title: S.notificationsDetailsEmail,
                      children: [
                        _DetailLine(
                          label: S.notificationsDetailsDelivered(
                            campaign.emailSent,
                          ),
                          color: AppColor.trendPositive,
                        ),
                        if (campaign.emailFailed > 0)
                          _DetailLine(
                            label: S.notificationsDetailsFailed(
                              campaign.emailFailed,
                            ),
                            color: AppColor.trendNegative,
                          ),
                        if (campaign.emailSkipped > 0)
                          _DetailLine(
                            label: S.notificationsDetailsSkipped(
                              campaign.emailSkipped,
                            ),
                            color: AppColor.adminWarning,
                          ),
                        if (campaign.emailSent +
                                campaign.emailFailed +
                                campaign.emailSkipped ==
                            0)
                          _DetailLine(label: S.notificationsDetailsNoAttempt),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CampaignDeliveryDialog extends StatefulWidget {
  const _CampaignDeliveryDialog({required this.loadDeliveries});

  final Future<AdminNotificationDeliveryPage> Function({
    String? search,
    required int offset,
  })
  loadDeliveries;

  @override
  State<_CampaignDeliveryDialog> createState() =>
      _CampaignDeliveryDialogState();
}

class _CampaignDeliveryDialogState extends State<_CampaignDeliveryDialog> {
  final TextEditingController _search = TextEditingController();
  final List<AdminNotificationDelivery> _rows = [];
  Timer? _searchTimer;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _failed = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    final requestId = ++_requestId;
    if (reset) {
      setState(() {
        _loading = true;
        _failed = false;
        _rows.clear();
      });
    } else {
      setState(() {
        _loadingMore = true;
        _failed = false;
      });
    }
    try {
      final page = await widget.loadDeliveries(
        search: _search.text,
        offset: reset ? 0 : _rows.length,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        if (reset) _rows.clear();
        _rows.addAll(page.rows);
        _total = page.total;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _failed = true;
      });
    }
  }

  void _searchChanged(String _) {
    _searchTimer?.cancel();
    _searchTimer = Timer(
      const Duration(milliseconds: 300),
      () => _load(reset: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: adminDialogInsetPadding(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * .84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdminDialogHeader(
              title: S.notificationsCampaignDeliveryDetails,
              subtitle: S.notificationsDetailsPush,
              onClose: () => Navigator.of(context).pop(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: TextField(
                controller: _search,
                onChanged: _searchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: S.notificationsCampaignDeliverySearch,
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            Flexible(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _failed && _rows.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(S.notificationsCampaignDeliveryLoadFailed),
                            TextButton(
                              onPressed: () => _load(reset: true),
                              child: Text(S.notificationsPushRecheck),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _rows.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(S.notificationsCampaignDeliveryEmpty),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: _rows.length + (_rows.length < _total ? 1 : 0),
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        if (index == _rows.length) {
                          return TextButton(
                            onPressed: _loadingMore
                                ? null
                                : () => _load(reset: false),
                            child: _loadingMore
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(S.notificationsCampaignDeliveryShowMore),
                          );
                        }
                        final row = _rows[index];
                        return _CampaignDeliveryRow(row: row);
                      },
                    ),
            ),
            if (_failed && _rows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  S.notificationsCampaignDeliveryLoadFailed,
                  style: TextStyle(color: AppColor.trendNegative),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CampaignDeliveryRow extends StatelessWidget {
  const _CampaignDeliveryRow({required this.row});

  final AdminNotificationDelivery row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customer = row.customer;
    final name = customer.fullName ?? customer.email ?? customer.phone ?? '—';
    final contact = [customer.email, customer.phone]
        .whereType<String>()
        .where((value) => value.isNotEmpty && value != name)
        .join(' · ');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              NotificationPushBadge(state: row.push.state),
            ],
          ),
          if (contact.isNotEmpty) ...[
            const SizedBox(height: AppSizes.px4),
            Text(
              contact,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size9,
              ),
            ),
          ],
          const SizedBox(height: AppSizes.px6),
          if (!row.push.hasAttempts)
            Text(
              S.notificationsCampaignDeliveryNoReport,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size9,
              ),
            )
          else ...[
            Text(
              '${S.notificationsDetailsDelivered(row.push.sent)} · '
              '${S.notificationsDetailsFailed(row.push.failed)} · '
              '${S.notificationsDetailsSkipped(row.push.skipped)}',
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size9,
              ),
            ),
            if (row.push.lastError != null) ...[
              const SizedBox(height: AppSizes.px4),
              Text(
                notificationDeliveryReasonLabel(row.push.lastError),
                style: TextStyle(
                  color: AppColor.trendNegative,
                  fontSize: AppFontSizes.size9,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.md),
      border: Border.all(color: adminCardBorderColor(Theme.of(context))),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: adminHeadingColor(Theme.of(context)),
            fontSize: AppFontSizes.size10_5,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        const SizedBox(height: AppSizes.px6),
        ...children,
      ],
    ),
  );
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
    child: Text(
      label,
      style: TextStyle(
        color: color ?? adminMutedColor(Theme.of(context)),
        fontSize: AppFontSizes.size9_5,
        height: AppTextHeights.line1_5,
      ),
    ),
  );
}
