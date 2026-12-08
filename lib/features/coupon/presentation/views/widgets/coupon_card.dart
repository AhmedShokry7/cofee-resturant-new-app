import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:flutter/services.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/coupon/data/model/coupon_model.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class CouponCard extends StatelessWidget {
  const CouponCard({super.key, required this.coupon, this.isApplied = false});

  final CouponModel coupon;

  /// Highlights the code currently attached to the cart.
  final bool isApplied;

  /// Puts the code on the device, or says that it did not.
  ///
  /// The clipboard call can be refused (a browser that has no focus, a device
  /// policy), and a snackBar promising "copied" after that refusal would send
  /// the customer to the checkout with nothing pasted.
  Future<void> _copyCode(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: coupon.code));
      messenger.showSnackBar(
        SnackBar(content: Text(S.codeCopied(coupon.code))),
      );
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(S.couldNotCopyCode)));
    }
  }

  /// One line telling the customer where they stand with this coupon.
  ///
  /// The list used to look identical for every customer, so a code the shopper
  /// had already spent their allowance on looked available right up until the
  /// checkout refused it.
  String? _statusLine() {
    // The strip under the card already says this, and a card that prints the
    // same sentence twice reads as a bug.
    if (coupon.isExhaustedForMe) return null;
    final remaining = coupon.remainingUses;
    if (remaining == null) return null;
    return S.couponUsesLeft(remaining);
  }

  @override
  Widget build(BuildContext context) {
    final exhausted = coupon.isExhaustedForMe;
    final status = _statusLine();
    // Greyed rather than removed: a coupon the customer cannot use right now
    // is information, and deleting it is what made this look like a bug.
    final accent = exhausted
        ? context.customerOnSurfaceVariant
        : context.customerPrimary;

    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.lg),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r16),
        border: Border.all(
          color: isApplied ? context.customerPrimary : AppColor.borderColor,
          width: isApplied ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: AppSizes.px44,
                  width: AppSizes.px44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: AppOpacity.tintedSurface),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    AppIcons.discountTag,
                    color: accent,
                    size: AppSizes.px22,
                  ),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        coupon.title,
                        style: AppFonts.semiBold16(context).copyWith(
                          color: exhausted
                              ? context.customerOnSurfaceVariant
                              : null,
                        ),
                      ),
                      SizedBox(height: AppSpacing.xs),
                      Text(
                        coupon.description,
                        style: AppFonts.regular12(context)
                            .copyWith(color: context.customerOnSurfaceVariant),
                      ),
                      SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Icon(
                            AppIcons.discount,
                            size: AppSizes.px18,
                            color: context.customerOnSurface,
                          ),
                          SizedBox(width: AppSpacing.xs),
                          Text(
                            coupon.discount,
                            style: AppFonts.medium14(context).copyWith(
                              color: exhausted
                                  ? context.customerOnSurfaceVariant
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      if (isApplied || status != null) ...[
                        SizedBox(height: AppSpacing.sm),
                        _StatusChip(
                          label: isApplied ? S.couponAppliedBadge : status!,
                          color: isApplied ? context.customerPrimary : accent,
                        ),
                      ],
                      // Naming the scope is what turns "this code did not work"
                      // into "this code is for espresso". Without it a scoped
                      // coupon is indistinguishable from an unscoped one until
                      // it is refused.
                      if (coupon.isScoped) ...[
                        SizedBox(height: AppSpacing.xs),
                        Text(
                          '${S.couponAppliesTo} ${coupon.scopeLabel}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.regular12(
                            context,
                          ).copyWith(color: context.customerOnSurfaceVariant),
                        ),
                        // The server discounts only these lines, so the figure
                        // above is a share of *these* items and not of the whole
                        // basket. Saying it prevents "why is the discount so
                        // small" tickets.
                        SizedBox(height: AppSpacing.xxs),
                        Text(
                          S.couponScopeDiscountNote,
                          style: AppFonts.regular12(context).copyWith(
                            color: context.customerOnSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            // The code is what the tap produces, so it is part of what a screen
            // reader announces.
            button: true,
            label: '${S.copyCode}: ${coupon.code}',
            child: Material(
              color: exhausted
                  ? AppColor.surfaceColor
                  : AppColor.lightGreyColor,
              child: InkWell(
                // Copying a code the customer cannot use would only set them up
                // for the same failure later.
                onTap: exhausted ? null : () => _copyCode(context),
                child: Container(
                  width: double.infinity,
                  alignment: Alignment.center,
                  // This strip is the only way to the code, so it is a full
                  // target rather than a line of text.
                  constraints: const BoxConstraints(
                    minHeight: AppDimensions.tapTargetMin,
                  ),
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    exhausted ? S.couponNoUsesLeft : S.copyCode,
                    style: AppFonts.medium16(context).copyWith(
                      color: exhausted
                          ? context.customerOnSurfaceVariant
                          : context.customerPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSizes.px3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppOpacity.tintedSurface),
        borderRadius: BorderRadius.circular(AppRadius.r20),
      ),
      child: Text(
        label,
        style: AppFonts.medium12(context).copyWith(color: color),
      ),
    );
  }
}
