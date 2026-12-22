import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/shared/widgets/selection_radio.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class PaymentOptionTile extends StatelessWidget {
  const PaymentOptionTile({
    super.key,
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final PaymentMethodModel method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unavailableReason = method.newPaymentUnavailableReason;
    final enabled = unavailableReason == null;
    final reason = unavailableReason ?? '';
    return Semantics(
      button: true,
      selected: selected,
      // A tap target without the InkWell wash: the ripple the transparent
      // Material paints under the tile read as a stained rectangle.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? onTap
            : () =>
                  ScaffoldMessenger.of(context)
                      .showAppToast(SnackBar(content: Text(reason))),
        child: AnimatedContainer(
          duration: MotionTokens.stateChange,
          margin: EdgeInsets.only(bottom: AppSpacing.md),
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.r8),
            color: selected ? AppColor.primarySoft : AppColor.transparent,
            border: Border.all(
              color: selected ? AppColor.primaryColor : AppColor.borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              _PaymentMethodArtwork(
                method: method,
                enabled: enabled,
                selected: selected,
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.label,
                      style: AppFonts.medium16(context).copyWith(
                        color: selected
                            ? AppColor.primaryColor
                            : enabled
                            ? AppColor.textPrimary
                            : AppColor.greyColor,
                      ),
                    ),
                    if (!enabled) ...[
                      SizedBox(height: AppSpacing.xs),
                      Text(
                        reason,
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ],
                  ],
                ),
              ),
              if (enabled)
                SelectionRadio(selected: selected)
              else
                Icon(
                  Icons.info_outline,
                  color: AppColor.greyColor,
                  size: AppIconSize.field,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodArtwork extends StatelessWidget {
  const _PaymentMethodArtwork({
    required this.method,
    required this.enabled,
    required this.selected,
  });

  final PaymentMethodModel method;
  final bool enabled;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColor.primaryColor : AppColor.greyColor;
    final asset = method.iconAssetPath;
    if (asset == null) {
      return SizedBox(
        width: AppSizes.px56,
        height: AppSizes.px40,
        child: Icon(method.icon, size: AppSpacing.xl, color: color),
      );
    }
    return SizedBox(
      width: AppSizes.px56,
      height: AppSizes.px40,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (context, error, stackTrace) =>
              Icon(method.icon, size: AppSpacing.xl, color: color),
        ),
      ),
    );
  }
}
