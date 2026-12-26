import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/orders/domain/entities/admin_subscription_pickup.dart';
import 'package:admin_app/features/orders/presentation/manager/subscription_pickup_cubit.dart';
import 'package:admin_app/shared/widgets/admin_avatar_image.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/features/orders/presentation/widgets/subscription_pickup_collection_dialog.dart';

class SubscriptionPickupQueue extends StatelessWidget {
  const SubscriptionPickupQueue({
    super.key,
    required this.canManage,
    this.search = '',
    this.allowCancel = true,
  });
  final bool canManage;
  final String search;
  final bool allowCancel;
  Future<void> _update(
    BuildContext context,
    AdminSubscriptionPickup request,
    String next,
  ) async {
    final cubit = context.read<AdminSubscriptionPickupCubit>();
    String? code;
    if (next == 'completed') {
      code = await showSubscriptionPickupCollectionCodeDialog(context);
      if (code == null) return;
    } else if (next == 'cancelled') {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(S.subscriptionPickupCancelConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(S.ordersCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(S.subscriptionPickupConfirm),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    if (!context.mounted) return;
    await cubit.update(request, next, code: code);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdminSubscriptionPickupCubit, AdminSubscriptionPickupState>(
    builder: (context, state) {
      final cubit = context.read<AdminSubscriptionPickupCubit>();
      final query = search.trim().toLowerCase();
      final items = state.items
          .where(
            (r) =>
                query.isEmpty ||
                '${r.number} ${r.customerName} ${r.customerPhone} ${r.branchName} ${r.note} ${r.lines.map((l) => '${l.nameAr} ${l.nameEn}').join(' ')}'
                    .toLowerCase()
                    .contains(query),
          )
          .toList();
      return AdminPageFrame(
        child: RefreshIndicator(
          onRefresh: cubit.load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Text(
                          S.subscriptionPickupRequests,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        TextButton(
                          onPressed: state.loading ? null : cubit.load,
                          child: Text(S.refresh),
                        ),
                      ],
                    ),
                    Text(
                      S.subscriptionPickupCovered,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: adminMutedColor(Theme.of(context))),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _PickupSummaryCards(items: state.items),
                    const SizedBox(height: AppSpacing.md),
                    _PickupStatusChips(
                      selected: cubit.status,
                      onSelected: (value) =>
                          cubit.setFilters(requestStatus: value),
                    ),
                    if (state.loading) const LinearProgressIndicator(),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(state.error!),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      state.loading
                          ? S.subscriptionPickupLoading
                          : S.subscriptionPickupEmpty,
                    ),
                  ),
                )
              else
                SliverList.list(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.md),
                      _PickupRequestCard(
                        request: items[i],
                        canManage: canManage,
                        allowCancel: allowCancel,
                        busy: state.busy.contains(items[i].id),
                        onAdvance: () => _update(
                          context,
                          items[i],
                          switch (items[i].status) {
                            'pending' => 'preparing',
                            'preparing' => 'ready',
                            _ => 'completed',
                          },
                        ),
                        onCancel: () => _update(context, items[i], 'cancelled'),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Queue counters in the same metric-card language as the orders summary.
class _PickupSummaryCards extends StatelessWidget {
  const _PickupSummaryCards({required this.items});

  final List<AdminSubscriptionPickup> items;

  int _count(String status) => items.where((r) => r.status == status).length;

  @override
  Widget build(BuildContext context) {
    final metrics = <Widget Function()>[
      () => AdminMetricCard(
        label: S.subscriptionPickupStatus('pending'),
        value: localizeDigits('${_count('pending')}'),
        icon: AppIcons.clock01,
        iconBackground: AppColor.adminWarningSurface,
        iconColor: AppColor.tintHoneyInk,
        compact: true,
      ),
      () => AdminMetricCard(
        label: S.subscriptionPickupStatus('preparing'),
        value: localizeDigits('${_count('preparing')}'),
        icon: AppIcons.kitchenUtensils,
        iconBackground: AppColor.adminInfoSurface,
        iconColor: AppColor.adminInfo,
        compact: true,
      ),
      () => AdminMetricCard(
        label: S.subscriptionPickupStatus('ready'),
        value: localizeDigits('${_count('ready')}'),
        icon: AppIcons.checkmarkCircle01,
        iconBackground: AppColor.trendPositiveSurface,
        iconColor: AppColor.trendPositive,
        compact: true,
      ),
      () => AdminMetricCard(
        label: S.subscriptionPickupStatus('completed'),
        value: localizeDigits('${_count('completed')}'),
        icon: AppIcons.taskDone01,
        iconBackground: AppColor.tintGreenSurface,
        iconColor: AppColor.adminAccent,
        compact: true,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 600 ? 2 : 4;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final metric in metrics)
              SizedBox(width: width, child: metric()),
          ],
        );
      },
    );
  }
}

/// Status filter as selectable chips, replacing the old dropdown so the
/// current queue slice is readable at a glance like the orders filters.
class _PickupStatusChips extends StatelessWidget {
  const _PickupStatusChips({required this.selected, required this.onSelected});

  final String? selected;
  final ValueChanged<String?> onSelected;

  static const _statuses = [
    'pending',
    'preparing',
    'ready',
    'completed',
    'cancelled',
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        ChoiceChip(
          label: Text(S.ordersAll),
          selected: selected == null,
          onSelected: (_) => onSelected(null),
        ),
        for (final status in _statuses)
          ChoiceChip(
            label: Text(S.subscriptionPickupStatus(status)),
            selected: selected == status,
            onSelected: (_) => onSelected(status),
          ),
      ],
    );
  }
}

/// One pickup request, laid out like an order card: accent strip, header,
/// customer identity with photo, meta, divided lines, note, footer actions.
class _PickupRequestCard extends StatelessWidget {
  const _PickupRequestCard({
    required this.request,
    required this.canManage,
    required this.allowCancel,
    required this.busy,
    required this.onAdvance,
    required this.onCancel,
  });

  final AdminSubscriptionPickup request;
  final bool canManage;
  final bool allowCancel;
  final bool busy;
  final VoidCallback onAdvance;
  final VoidCallback onCancel;

  (Color, Color) get _statusColors => switch (request.status) {
    'pending' => (AppColor.adminWarning, AppColor.adminWarningSurface),
    'preparing' => (AppColor.adminInfo, AppColor.adminInfoSurface),
    'ready' => (AppColor.trendPositive, AppColor.trendPositiveSurface),
    'cancelled' => (AppColor.trendNegative, AppColor.trendNegativeSurface),
    _ => (AppColor.adminMuted, AppColor.recordCellBackground),
  };

  String? get _initial {
    final name = request.customerName.trim();
    if (name.isEmpty) return null;
    return String.fromCharCode(name.runes.first);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = adminIsDark(theme);
    final (statusForeground, statusSurface) = _statusColors;
    final name = request.customerName.trim().isEmpty
        ? S.ordersUnknownCustomer
        : request.customerName.trim();
    final phone = request.customerPhone.trim();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
        boxShadow: dark
            ? const []
            : const [
                BoxShadow(
                  color: AppColor.inkWashFaint,
                  blurRadius: 20,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: AppSizes.px2,
            color: statusForeground.withValues(alpha: dark ? .8 : .55),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        request.number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: adminHeadingColor(theme),
                          fontSize: AppFontSizes.size13,
                          fontWeight: AppFontWeights.bold,
                          height: AppTextHeights.line1_4,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: adminFlagBackground(
                          theme,
                          statusForeground,
                          statusSurface,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        S.subscriptionPickupStatus(request.status),
                        style: TextStyle(
                          color: adminFlagForeground(theme, statusForeground),
                          fontSize: AppFontSizes.size9,
                          fontWeight: AppFontWeights.semiBold,
                          height: AppTextHeights.line1_4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    AdminAvatarImage(
                      url: request.customerAvatarUrl,
                      size: 44,
                      fallbackText: _initial,
                    ),
                    const SizedBox(width: AppSizes.px10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: adminHeadingColor(theme),
                              fontSize: AppFontSizes.size13,
                              fontWeight: AppFontWeights.bold,
                              height: AppTextHeights.line1_5,
                            ),
                          ),
                          if (phone.isNotEmpty)
                            Text(
                              '${S.customerPhoneLabel}: $phone',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: adminMutedColor(theme),
                                fontSize: AppFontSizes.size11,
                                height: AppTextHeights.line1_5,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    AppIcon(
                      AppIcons.store01,
                      size: 14,
                      color: adminMutedColor(theme),
                    ),
                    const SizedBox(width: AppSizes.px6),
                    Expanded(
                      child: Text(
                        '${request.branchName} · ${request.pickupDate}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: AppFontSizes.size11,
                          height: AppTextHeights.line1_5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Divider(
                  height: AppSizes.px1,
                  color: adminRowBorderColor(theme),
                ),
                for (var i = 0; i < request.lines.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: AppSizes.px1,
                      indent: AppSpacing.sm,
                      endIndent: AppSpacing.sm,
                      color: adminRowBorderColor(theme),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        AdminNetworkThumb(
                          imageUrl: request.lines[i].imageUrl,
                          size: 40,
                        ),
                        const SizedBox(width: AppSizes.px8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: adminTintedSurfaceColor(theme),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            localizeDigits('${request.lines[i].quantity}×'),
                            style: TextStyle(
                              color: adminBodyColor(theme),
                              fontSize: AppFontSizes.size11,
                              fontWeight: AppFontWeights.bold,
                              height: AppTextHeights.line1_4,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSizes.px8),
                        Expanded(
                          child: Text(
                            AppLocale.instance.isArabic
                                ? request.lines[i].nameAr
                                : request.lines[i].nameEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: adminBodyColor(theme),
                              fontSize: AppFontSizes.size12,
                              fontWeight: AppFontWeights.semiBold,
                              height: AppTextHeights.line1_5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (request.note.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: adminFlagBackground(
                        theme,
                        AppColor.adminWarning,
                        AppColor.adminWarningSurface,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xxs),
                          child: AppIcon(
                            AppIcons.note,
                            size: 13,
                            color: adminFlagForeground(
                              theme,
                              AppColor.adminWarning,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSizes.px6),
                        Expanded(
                          child: Text(
                            request.note,
                            style: TextStyle(
                              color: adminFlagForeground(
                                theme,
                                AppColor.adminWarning,
                              ),
                              fontSize: AppFontSizes.size11,
                              height: AppTextHeights.line1_5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (canManage && request.isOpen)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: adminRowBorderColor(theme)),
                ),
              ),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton(
                    onPressed: busy ? null : onAdvance,
                    child: Text(switch (request.status) {
                      'pending' => S.subscriptionPickupStart,
                      'preparing' => S.subscriptionPickupReady,
                      _ => S.subscriptionPickupCollect,
                    }),
                  ),
                  if (allowCancel)
                    OutlinedButton(
                      onPressed: busy ? null : onCancel,
                      child: Text(S.ordersCancel),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
