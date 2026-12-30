import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// A plan card with a compact editorial image and a clear purchase summary.
class SubscriptionPlanCard extends StatelessWidget {
  const SubscriptionPlanCard({
    super.key,
    required this.plan,
    required this.onTap,
    required this.onSubscribe,
    this.busy = false,
  });

  final SubscriptionPlan plan;
  final VoidCallback onTap;
  final VoidCallback onSubscribe;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final price = Formatters.price(plan.price, plan.currencyCode);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColor.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.r20),
        side: BorderSide(color: AppColor.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: !busy,
        label: '${plan.name}. ${S.priceLabel}: $price',
        child: InkWell(
          onTap: busy ? null : onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 300) {
                return _compactLayout(context, price);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 5, child: _planImage(context)),
                  Expanded(flex: 6, child: _planDetails(context, price)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _planImage(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      DbImage(image: plan.imageUrl, fit: BoxFit.cover),
      PositionedDirectional(
        top: AppSpacing.md,
        start: AppSpacing.md,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColor.cardSurface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColor.borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                AppIcons.clock,
                size: AppIconSize.xs,
                color: AppColor.primaryColor,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                plan.durationLabel,
                style: AppFonts.semiBold12(context)
                    .copyWith(color: AppColor.primaryColor),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _planDetails(BuildContext context, String price) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.px10,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          plan.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.bold20(context),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          S.priceLabel,
          style: AppFonts.regular12(context)
              .copyWith(color: AppColor.textSecondary),
        ),
        Text(
          price,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.bold20(context)
              .copyWith(color: AppColor.primaryColor),
        ),
        Text(
          '${S.cupsLabel}: ${plan.cupsPerCycle}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.regular14(context)
              .copyWith(color: AppColor.textSecondary),
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: CustomFilledButton(
            onPressed: busy ? null : onSubscribe,
            child: Text(
              S.subscribeNow,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _compactLayout(BuildContext context, String price) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(height: AppSizes.px96, child: _planImage(context)),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                plan.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.semiBold16(context),
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _PlanFact(
                        label: S.priceLabel,
                        value: price,
                        emphasize: true,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _PlanFact(
                        label: S.cupsLabel,
                        value: '${plan.cupsPerCycle}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: CustomFilledButton(
                  onPressed: busy ? null : onSubscribe,
                  child: Text(
                    S.subscribeNow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _PlanFact extends StatelessWidget {
  const _PlanFact({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: emphasize ? AppColor.primarySoft : AppColor.surfaceColor,
      borderRadius: BorderRadius.circular(AppRadius.r12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.regular12(context)
              .copyWith(color: AppColor.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.semiBold14(context),
        ),
      ],
    ),
  );
}
