import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_format.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class OrderScheduledPickupLabel extends StatelessWidget {
  const OrderScheduledPickupLabel({super.key, required this.pickupAt});

  final DateTime pickupAt;

  @override
  Widget build(BuildContext context) => Semantics(
    label: orderPickupDateTime(pickupAt),
    child: ExcludeSemantics(
      child: Row(
        children: [
          const AppIcon(
            AppIcons.calendar03,
            size: AppSizes.px12,
            color: AppColor.adminWarning,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Flexible(
            child: Text(
              orderPickupDateTime(pickupAt),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColor.adminWarning,
                fontSize: AppFontSizes.size9,
                fontWeight: AppFontWeights.semiBold,
                height: AppTextHeights.line1_4,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
