import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/widgets/subscription_status_badge.dart';
import 'package:new_coffee/shared/utils/formatters.dart';

class ProductSubscriptionOverviewCard extends StatelessWidget {
  const ProductSubscriptionOverviewCard({
    super.key,
    required this.subscription,
    required this.onOpen,
  });

  final ProductSubscription subscription;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final item = subscription;
    final isArabic = AppLocale.instance.isArabic;
    final status = item.status.trim().toLowerCase();
    final statusLabel = switch (status) {
      'active' => S.activeStatus,
      'paused' => S.paused,
      'expired' => S.subscriptionExpired,
      'cancelled' || 'canceled' => S.subscriptionCancelled,
      'pending_payment' => S.subscriptionPendingPayment,
      _ => item.status,
    };
    final name = item.name?.trim().isNotEmpty == true
        ? item.name!.trim()
        : S.productSubscriptions;
    final names = item.items
        .map((product) {
          final productName = isArabic
              ? product.productNameAr ?? product.productNameEn
              : product.productNameEn ?? product.productNameAr;
          return '${productName ?? S.product} × ${product.quantity}';
        })
        .join(isArabic ? '، ' : ', ');

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColor.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.r20),
        side: BorderSide(color: AppColor.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadius.r20),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: AppSizes.px56,
                    height: AppSizes.px56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColor.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.r16),
                    ),
                    child: Icon(
                      AppIcons.repeat,
                      size: AppSizes.px24,
                      color: AppColor.primaryColor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: AppFonts.semiBold16(context)
                              .copyWith(color: AppColor.textPrimary),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        SubscriptionStatusBadge(
                          status: item.status,
                          label: statusLabel,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (names.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Divider(
                    height: AppSizes.px1,
                    color: AppColor.borderColor,
                  ),
                ),
                Text(
                  names,
                  style: AppFonts.medium14(context)
                      .copyWith(color: AppColor.textPrimary),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    AppIcons.repeat,
                    size: AppSizes.px16,
                    color: AppColor.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.repeatInterval(item.intervalValue, item.frequency),
                          style: AppFonts.medium14(context),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        if (item.pendingRuns.isNotEmpty)
                          Text(
                            S.productSubscriptionReadyLabel,
                            style: AppFonts.semiBold12(context)
                                .copyWith(color: AppColor.primaryColor),
                          )
                        else if (item.nextRunAt != null)
                          Text(
                            '${S.nextRun}: ${Formatters.date(item.nextRunAt!.toLocal())}',
                            style: AppFonts.regular12(context)
                                .copyWith(color: AppColor.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Divider(
                  height: AppSizes.px1,
                  color: AppColor.borderColor,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      S.subscriptionDetailsAction,
                      style: AppFonts.semiBold14(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                  Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left
                        : Icons.chevron_right,
                    size: AppSizes.px20,
                    color: AppColor.primaryColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
