import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/dining_enums.dart';
import 'package:admin_app/core/models/dining_reservation.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/dining_format.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';

enum _ReservationAction { edit, cancel, noShow }

/// The bookings rail: every open booking with its next action, followed by the
/// finished history of the day.
class DiningReservationPanel extends StatelessWidget {
  const DiningReservationPanel({
    super.key,
    this.pendingCustomerRequests = const <DiningReservation>[],
    required this.open,
    required this.closed,
    required this.canManage,
    this.onAdd,
    this.onEdit,
    this.onSeat,
    this.onComplete,
    this.onCancel,
    this.onNoShow,
    this.onConfirmCustomerRequest,
    this.onRejectCustomerRequest,
    this.emptyMessage,
    this.emptyHint,
  });

  final List<DiningReservation> pendingCustomerRequests;
  final List<DiningReservation> open;
  final List<DiningReservation> closed;
  final bool canManage;
  final VoidCallback? onAdd;
  final ValueChanged<DiningReservation>? onEdit;
  final ValueChanged<DiningReservation>? onSeat;
  final ValueChanged<DiningReservation>? onComplete;
  final ValueChanged<DiningReservation>? onCancel;
  final ValueChanged<DiningReservation>? onNoShow;
  final ValueChanged<DiningReservation>? onConfirmCustomerRequest;
  final ValueChanged<DiningReservation>? onRejectCustomerRequest;
  final String? emptyMessage;
  final String? emptyHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pendingRows = [...pendingCustomerRequests]..sort(_byStart);
    final openRows = [...open]..sort(_byStart);
    final closedRows = [...closed]..sort((a, b) => _byStart(b, a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColor.adminAccentSurface,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const AppIcon(
                AppIcons.calendar01,
                size: 16,
                color: AppColor.adminAccent,
              ),
            ),
            const SizedBox(width: AppSizes.px10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    S.tablesPanelTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminHeadingColor(theme),
                      fontSize: AppFontSizes.size13,
                      fontWeight: AppFontWeights.bold,
                      height: AppTextHeights.line1_4,
                    ),
                  ),
                  Text(
                    localizeDigits(
                      '${S.tablesPanelSubtitle} • '
                      '${S.tablesReservationsCount(openRows.length + pendingRows.length + closedRows.length)}',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: AppFontSizes.size9,
                      height: AppTextHeights.line1_5,
                    ),
                  ),
                ],
              ),
            ),
            if (canManage && onAdd != null)
              AdminCreateButton(
                key: const Key('dining-reservation-add'),
                onPressed: onAdd,
                iconOnly: true,
                tooltip: S.addReservation,
              ),
          ],
        ),
        const SizedBox(height: AppSizes.px12),
        Expanded(
          child: openRows.isEmpty && pendingRows.isEmpty && closedRows.isEmpty
              ? Center(
                  child: _PanelEmpty(
                    message: emptyMessage ?? S.tablesNoOpenReservations,
                    hint: emptyHint ?? S.tablesNoOpenReservationsHint,
                    action: canManage && onAdd != null
                        ? AdminCreateButton(
                            label: S.addReservation,
                            onPressed: onAdd,
                          )
                        : null,
                  ),
                )
              : ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    if (pendingRows.isNotEmpty) ...[
                      _RequestSectionHeading(count: pendingRows.length),
                      const SizedBox(height: AppSizes.px8),
                      for (final reservation in pendingRows) ...[
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: AppBreakpoints
                                  .customerReservationRequestMaxWidth,
                            ),
                            child: _PendingCustomerReservationTile(
                              reservation: reservation,
                              canManage: canManage,
                              onConfirm: onConfirmCustomerRequest,
                              onReject: onRejectCustomerRequest,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSizes.px8),
                      ],
                    ],
                    if (openRows.isNotEmpty)
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns =
                              constraints.maxWidth >=
                                  AppDimensions.tableBreakpoint
                              ? 2
                              : 1;
                          final gap = AppSpacing.md;
                          final cardWidth =
                              (constraints.maxWidth - gap * (columns - 1)) /
                              columns;
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final reservation in openRows)
                                SizedBox(
                                  width: cardWidth,
                                  child: _ReservationTile(
                                    key: Key(
                                      'dining-reservation-${reservation.id}',
                                    ),
                                    reservation: reservation,
                                    canManage: canManage,
                                    onEdit: onEdit,
                                    onSeat: onSeat,
                                    onComplete: onComplete,
                                    onCancel: onCancel,
                                    onNoShow: onNoShow,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    if (closedRows.isNotEmpty) ...[
                      const SizedBox(height: AppSizes.px4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              S.tablesReservationHistory,
                              style: TextStyle(
                                color: adminMutedColor(theme),
                                fontSize: AppFontSizes.size9_5,
                                fontWeight: AppFontWeights.semiBold,
                                height: AppTextHeights.line1_5,
                              ),
                            ),
                          ),
                          Text(
                            localizeDigits('${closedRows.length}'),
                            style: TextStyle(
                              color: adminSubtleColor(theme),
                              fontSize: AppFontSizes.size9,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSizes.px6),
                      for (final reservation in closedRows) ...[
                        _HistoryTile(
                          key: Key('dining-history-${reservation.id}'),
                          reservation: reservation,
                        ),
                        const SizedBox(height: AppSizes.px6),
                      ],
                    ],
                    if (openRows.isEmpty && closedRows.isEmpty)
                      const SizedBox(height: AppSizes.px2)
                    else
                      const SizedBox(height: AppSizes.px4),
                  ],
                ),
        ),
      ],
    );
  }

  static int _byStart(DiningReservation a, DiningReservation b) {
    final left = a.reservedFor;
    final right = b.reservedFor;
    if (left == null && right == null) return 0;
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  }
}

class _RequestSectionHeading extends StatelessWidget {
  const _RequestSectionHeading({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            S.customerReservationRequests,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: AppFontSizes.size10_5,
              fontWeight: AppFontWeights.bold,
              height: AppTextHeights.line1_4,
            ),
          ),
        ),
        AdminStatusBadge(
          label: localizeDigits('$count'),
          color: AppColor.adminWarning,
        ),
      ],
    );
  }
}

class _CustomerReservationInfo extends StatelessWidget {
  const _CustomerReservationInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(
        minHeight: AppDimensions.tableRowMinHeight,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .32),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: AppSizes.px16, color: AppColor.adminAccent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size9_5,
                    fontWeight: AppFontWeights.medium,
                    height: AppTextHeights.line1_4,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.semiBold,
                    height: AppTextHeights.line1_4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingCustomerReservationTile extends StatelessWidget {
  const _PendingCustomerReservationTile({
    required this.reservation,
    required this.canManage,
    required this.onConfirm,
    required this.onReject,
  });

  final DiningReservation reservation;
  final bool canManage;
  final ValueChanged<DiningReservation>? onConfirm;
  final ValueChanged<DiningReservation>? onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final assignedSpace = reservation.tableName.trim();
    final kindLabel = reservation.reservationType == 'room'
        ? S.customerReservationTypeRoom
        : S.customerReservationTypeTable;
    final spaceLabel = assignedSpace.isEmpty
        ? S.customerReservationUnassigned
        : reservation.reservationType == 'room'
        ? '${S.tablesAreaPrivateRoom}: $assignedSpace'
        : S.tableReservationFor(assignedSpace);

    return Container(
      key: Key('customer-reservation-request-${reservation.id}'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: AppColor.adminWarning.withValues(
            alpha: adminIsDark(theme) ? .45 : .3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.px34,
                height: AppSizes.px34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColor.adminWarningSurface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const AppIcon(
                  AppIcons.restaurantTable,
                  size: AppSizes.px18,
                  color: AppColor.adminWarning,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reservation.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminHeadingColor(theme),
                        fontSize: AppFontSizes.size11_5,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSizes.px6),
              AdminStatusBadge(
                label: S.reservationStatusPending,
                color: AppColor.adminWarning,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children:
                [
                      _CustomerReservationInfo(
                        icon: AppIcons.clock01,
                        label: S.customerReservationWhen,
                        value: diningReservationWindow(reservation),
                      ),
                      _CustomerReservationInfo(
                        icon: AppIcons.restaurantTable,
                        label: S.customerReservationKind,
                        value: kindLabel,
                      ),
                      _CustomerReservationInfo(
                        icon: AppIcons.table01,
                        label: S.customerReservationSpace,
                        value: spaceLabel,
                      ),
                      _CustomerReservationInfo(
                        icon: AppIcons.userGroup,
                        label: S.reservationParty,
                        value: localizeDigits(
                          S.tableGuests(reservation.partySize),
                        ),
                      ),
                      if (reservation.customerPhone.trim().isNotEmpty)
                        _CustomerReservationInfo(
                          icon: AppIcons.call02,
                          label: S.reservationPhone,
                          value: localizeDigits(
                            reservation.customerPhone.trim(),
                          ),
                        ),
                    ]
                    .map(
                      (detail) => SizedBox(
                        width: AppBreakpoints.customerReservationInfoCellWidth,
                        child: detail,
                      ),
                    )
                    .toList(),
          ),
          if (reservation.note.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              reservation.note.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size9,
                height: AppTextHeights.line1_5,
              ),
            ),
          ],
          if (canManage) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(height: AppSpacing.xs, color: adminCardBorderColor(theme)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  key: Key('customer-reservation-reject-${reservation.id}'),
                  onPressed: onReject == null
                      ? null
                      : () => onReject!(reservation),
                  icon: const AppIcon(AppIcons.cancel01, size: AppSizes.px16),
                  label: Text(S.customerReservationReject),
                ),
                FilledButton.icon(
                  key: Key('customer-reservation-confirm-${reservation.id}'),
                  onPressed: onConfirm == null
                      ? null
                      : () => onConfirm!(reservation),
                  icon: const AppIcon(
                    AppIcons.checkmarkCircle01,
                    size: AppSizes.px16,
                  ),
                  label: Text(S.customerReservationConfirm),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ReservationTile extends StatelessWidget {
  const _ReservationTile({
    super.key,
    required this.reservation,
    required this.canManage,
    required this.onEdit,
    required this.onSeat,
    required this.onComplete,
    required this.onCancel,
    required this.onNoShow,
  });

  final DiningReservation reservation;
  final bool canManage;
  final ValueChanged<DiningReservation>? onEdit;
  final ValueChanged<DiningReservation>? onSeat;
  final ValueChanged<DiningReservation>? onComplete;
  final ValueChanged<DiningReservation>? onCancel;
  final ValueChanged<DiningReservation>? onNoShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final seated = reservation.status == DiningReservationStatus.seated;
    final statusColor = diningReservationStatusColor(reservation.status);
    final note = reservation.note.trim();
    final phone = reservation.customerPhone.trim();
    final assignedSpace = reservation.tableName.trim();
    final kindLabel = reservation.reservationType == 'room'
        ? S.customerReservationTypeRoom
        : S.customerReservationTypeTable;
    final spaceLabel = assignedSpace.isEmpty
        ? S.customerReservationUnassigned
        : reservation.reservationType == 'room'
        ? '${S.tablesAreaPrivateRoom}: $assignedSpace'
        : S.tableReservationFor(assignedSpace);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: seated
            ? adminFlagBackground(
                theme,
                AppColor.adminInfo,
                AppColor.adminInfoSurface,
              )
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: seated
              ? AppColor.adminInfo.withValues(
                  alpha: adminIsDark(theme) ? .4 : .2,
                )
              : adminCardBorderColor(theme),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  reservation.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminBodyColor(theme),
                    fontSize: AppFontSizes.size11_5,
                    fontWeight: AppFontWeights.bold,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.px6),
              AdminStatusBadge(
                label: diningReservationStatusLabel(reservation.status),
                color: statusColor,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children:
                [
                      _CustomerReservationInfo(
                        icon: AppIcons.clock01,
                        label: S.customerReservationWhen,
                        value: diningReservationWindow(reservation),
                      ),
                      _CustomerReservationInfo(
                        icon: AppIcons.table01,
                        label: S.customerReservationKind,
                        value: kindLabel,
                      ),
                      _CustomerReservationInfo(
                        icon: AppIcons.restaurantTable,
                        label: S.customerReservationSpace,
                        value: localizeDigits(spaceLabel),
                      ),
                      _CustomerReservationInfo(
                        icon: AppIcons.userGroup,
                        label: S.reservationParty,
                        value: localizeDigits(
                          S.tableGuests(reservation.partySize),
                        ),
                      ),
                      if (phone.isNotEmpty)
                        _CustomerReservationInfo(
                          icon: AppIcons.call02,
                          label: S.reservationPhone,
                          value: localizeDigits(phone),
                        ),
                    ]
                    .map(
                      (detail) => SizedBox(
                        width: AppBreakpoints.customerReservationInfoCellWidth,
                        child: detail,
                      ),
                    )
                    .toList(),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: AppSizes.px4),
            Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size9,
                height: AppTextHeights.line1_5,
              ),
            ),
          ],
          if (reservation.hasOrder) ...[
            const SizedBox(height: AppSizes.px4),
            Text(
              S.reservationOrderAttached,
              style: const TextStyle(
                color: AppColor.adminAccent,
                fontSize: AppFontSizes.size9,
                fontWeight: AppFontWeights.semiBold,
                height: AppTextHeights.line1_5,
              ),
            ),
          ],
          if (canManage && reservation.isOpen) ...[
            const SizedBox(height: AppSizes.px8),
            Row(
              children: [
                _ReservationActionButton(
                  icon: seated
                      ? AppIcons.checkmarkCircle02
                      : AppIcons.userCheck01,
                  label: seated ? S.reservationComplete : S.reservationSeat,
                  color: seated ? AppColor.trendPositive : AppColor.adminAccent,
                  onTap: () => seated
                      ? onComplete?.call(reservation)
                      : onSeat?.call(reservation),
                ),
                const Spacer(),
                _ReservationMenu(
                  reservation: reservation,
                  onEdit: onEdit,
                  onCancel: onCancel,
                  onNoShow: onNoShow,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({super.key, required this.reservation});

  final DiningReservation reservation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reservation.customerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: adminMutedColor(theme),
                  fontSize: AppFontSizes.size10_5,
                  fontWeight: AppFontWeights.semiBold,
                  height: AppTextHeights.line1_4,
                ),
              ),
              Text(
                localizeDigits(
                  '${diningReservationWhen(reservation)} • '
                  '${S.tableReservationFor(reservation.tableName)}',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: adminSubtleColor(theme),
                  fontSize: AppFontSizes.size8_8,
                  height: AppTextHeights.line1_5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSizes.px6),
        AdminStatusBadge(
          label: diningReservationStatusLabel(reservation.status),
          color: diningReservationStatusColor(reservation.status),
        ),
      ],
    );
  }
}

class _ReservationActionButton extends StatelessWidget {
  const _ReservationActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: adminFlagBackground(
        theme,
        color,
        Color.lerp(color, AppColor.whiteColor, .88)!,
      ),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 13, color: adminFlagForeground(theme, color)),
              const SizedBox(width: AppSizes.px6),
              Text(
                label,
                style: TextStyle(
                  color: adminFlagForeground(theme, color),
                  fontSize: AppFontSizes.size9_5,
                  fontWeight: AppFontWeights.semiBold,
                  height: AppTextHeights.line1_5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReservationMenu extends StatelessWidget {
  const _ReservationMenu({
    required this.reservation,
    required this.onEdit,
    required this.onCancel,
    required this.onNoShow,
  });

  final DiningReservation reservation;
  final ValueChanged<DiningReservation>? onEdit;
  final ValueChanged<DiningReservation>? onCancel;
  final ValueChanged<DiningReservation>? onNoShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final canNoShow = reservation.status == DiningReservationStatus.confirmed;
    return PopupMenuButton<_ReservationAction>(
      key: Key('dining-reservation-menu-${reservation.id}'),
      tooltip: S.reservationMenuTooltip,
      onSelected: (action) {
        switch (action) {
          case _ReservationAction.edit:
            onEdit?.call(reservation);
          case _ReservationAction.cancel:
            onCancel?.call(reservation);
          case _ReservationAction.noShow:
            onNoShow?.call(reservation);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_ReservationAction>(
          value: _ReservationAction.edit,
          child: _item(
            theme,
            icon: AppIcons.pencilEdit02,
            label: S.editReservation,
            direction: rtl,
          ),
        ),
        PopupMenuItem<_ReservationAction>(
          value: _ReservationAction.cancel,
          child: _item(
            theme,
            icon: AppIcons.cancelCircle,
            label: S.reservationCancel,
            direction: rtl,
            color: AppColor.errorColor,
          ),
        ),
        if (canNoShow)
          PopupMenuItem<_ReservationAction>(
            value: _ReservationAction.noShow,
            child: _item(
              theme,
              icon: AppIcons.userBlock01,
              label: S.reservationNoShow,
              direction: rtl,
              color: AppColor.errorColor,
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: AppIcon(
          AppIcons.moreHorizontal,
          size: 17,
          color: adminMutedColor(theme),
        ),
      ),
    );
  }

  Widget _item(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required bool direction,
    Color? color,
  }) => Row(
    textDirection: direction ? TextDirection.rtl : TextDirection.ltr,
    children: [
      AppIcon(icon, size: 16, color: color ?? adminBodyColor(theme)),
      const SizedBox(width: AppSizes.px8),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color ?? adminBodyColor(theme),
            fontSize: AppFontSizes.size11,
            height: AppTextHeights.line1_5,
          ),
        ),
      ),
    ],
  );
}

class _PanelEmpty extends StatelessWidget {
  const _PanelEmpty({required this.message, required this.hint, this.action});

  final String message;
  final String hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = adminMutedColor(theme);
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.lg,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppIcons.calendar01,
            size: 30,
            color: muted.withValues(alpha: .55),
          ),
          const SizedBox(height: AppSizes.px8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted,
              fontSize: AppFontSizes.size11,
              height: AppTextHeights.line1_5,
            ),
          ),
          const SizedBox(height: AppSizes.px4),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted.withValues(alpha: .8),
              fontSize: AppFontSizes.size9,
              height: AppTextHeights.line1_5,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSizes.px2),
            action!,
          ],
        ],
      ),
    );
  }
}
