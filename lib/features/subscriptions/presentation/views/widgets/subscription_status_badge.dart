import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';

/// Compact, shared status treatment for plan and product subscriptions.
class SubscriptionStatusBadge extends StatelessWidget {
  const SubscriptionStatusBadge({
    super.key,
    required this.status,
    required this.label,
  });

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final normalized = status.trim().toLowerCase();
    final isActive = normalized == 'active';
    final isPending = normalized == 'pending_payment';
    final background = isActive
        ? AppColor.primarySoft
        : isPending
        ? AppColor.brandGold.withValues(alpha: 0.16)
        : AppColor.lightGreyColor;
    final foreground = isActive
        ? AppColor.primaryColor
        : isPending
        ? AppColor.textPrimary
        : AppColor.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppFonts.semiBold12(context).copyWith(color: foreground),
      ),
    );
  }
}
