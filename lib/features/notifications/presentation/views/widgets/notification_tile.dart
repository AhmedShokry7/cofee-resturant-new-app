import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/notifications/data/model/notification_model.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// One message of the list: what it says, how strongly it reads, where it goes.
///
/// The row decides nothing by itself - [onTap] comes from the page, which asks
/// the cubit for the destination and marks the row seen.
///
/// An unread row uses a quiet brand tint and a narrow edge marker. The heading,
/// message and time have separate visual weight so the list scans quickly.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    this.isRead = true,
    this.isSelected = false,
    this.onTap,
    this.onLongPress,
  });

  final NotificationModel notification;
  final bool isRead;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final corner = BorderRadius.circular(AppRadius.r16);
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: AppSpacing.md),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected || !isRead
              ? AppColor.primarySoft
              : AppColor.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: corner,
            side: BorderSide(
              color: isSelected ? AppColor.primaryRing : AppColor.borderColor,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: corner,
            child: Stack(
              children: [
                if (!isRead && !isSelected)
                  PositionedDirectional(
                    start: 0,
                    top: 12,
                    bottom: 12,
                    child: Container(
                      width: AppSizes.px3,
                      decoration: BoxDecoration(
                        color: context.customerPrimary,
                        borderRadius: BorderRadius.circular(AppRadius.r4),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Lead(notification: notification),
                      SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    notification.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppFonts.semiBold16(context)
                                        .copyWith(
                                          fontWeight: isRead
                                              ? AppFontWeights.semiBold
                                              : AppFontWeights.bold,
                                        ),
                                  ),
                                ),
                                if (!isRead)
                                  Container(
                                    height: AppSizes.px8,
                                    width: AppSizes.px8,
                                    margin: EdgeInsetsDirectional.only(
                                      start: AppSpacing.xs,
                                      top: AppSpacing.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.customerPrimary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (isSelected)
                                  Icon(
                                    AppIcons.checkmarkCircle,
                                    color: context.customerPrimary,
                                    size: AppSizes.px20,
                                  ),
                              ],
                            ),
                            SizedBox(height: AppSpacing.xs),
                            Text(
                              notification.body,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.regular14(context).copyWith(
                                color: context.customerOnSurfaceVariant,
                              ),
                            ),
                            SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Icon(
                                  AppIcons.calendar,
                                  size: AppSizes.px14,
                                  color: context.customerOnSurfaceVariant,
                                ),
                                SizedBox(width: AppSpacing.xs),
                                Text(
                                  notification.time,
                                  style: AppFonts.regular12(context).copyWith(
                                    color: context.customerOnSurfaceVariant,
                                  ),
                                ),
                                const Spacer(),
                                if (!isRead)
                                  Text(
                                    'جديد',
                                    style: AppFonts.semiBold12(
                                      context,
                                    ).copyWith(color: context.customerPrimary),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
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

/// The square at the head of the tile: the campaign picture when the message
/// carries one, the icon of its type otherwise.
///
/// The same square is kept in both cases, so a list of mixed rows stays on the
/// grid. [DbImage] answers a picture it cannot load with a neutral placeholder,
/// which is why a campaign without a usable image still reads as a message.
class _Lead extends StatelessWidget {
  const _Lead({required this.notification});

  final NotificationModel notification;

  @override
  Widget build(BuildContext context) {
    final image = notification.imageUrl;
    final size = AppSizes.px48;
    if (image == null) {
      return Container(
        height: size,
        width: size,
        decoration: BoxDecoration(
          color: context.customerPrimary.withValues(
            alpha: AppOpacity.tintedSurface,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        ),
        child: Icon(
          notification.icon,
          size: AppSizes.px22,
          color: context.customerPrimary,
        ),
      );
    }
    return DbImage(
      key: const ValueKey('notification-tile-image'),
      image: image,
      width: size,
      height: size,
      fit: BoxFit.cover,
      borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
      iconSize: AppSizes.px20,
    );
  }
}
