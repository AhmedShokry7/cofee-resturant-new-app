import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class OrderTypeBadge extends StatelessWidget {
  const OrderTypeBadge({super.key, required this.order});

  final AdminOrder order;

  @override
  Widget build(BuildContext context) {
    final isSubscription =
        order.isSubscriptionPickup || order.subscriptionPreorder != null;
    final isScheduled = !isSubscription && order.scheduledPickupAt != null;
    final label = isSubscription
        ? S.orderTypeSubscription
        : isScheduled
        ? S.orderTypeScheduled
        : S.orderTypeRegular;
    final icon = isSubscription
        ? AppIcons.repeat
        : isScheduled
        ? AppIcons.calendar03
        : AppIcons.shoppingBag01;
    final foreground = isSubscription
        ? AppColor.adminInfo
        : isScheduled
        ? AppColor.adminWarning
        : AppColor.adminMuted;
    final background = isSubscription
        ? AppColor.adminInfoSurface
        : isScheduled
        ? AppColor.adminWarningSurface
        : AppColor.adminTableHeader;

    return Semantics(
      label: '${S.fulfillmentType}: $label',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: AppSizes.px12, color: foreground),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppFontSizes.size9,
                  fontWeight: AppFontWeights.semiBold,
                  height: AppTextHeights.line1_4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
