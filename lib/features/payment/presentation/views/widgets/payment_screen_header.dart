import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';

enum PaymentHeaderKind { payment, addCard }

/// Compact shared heading for Payment and Add Card, using localized app copy.
class PaymentScreenHeader extends StatelessWidget {
  const PaymentScreenHeader({super.key, required this.kind});

  final PaymentHeaderKind kind;

  @override
  Widget build(BuildContext context) {
    final isAddCard = kind == PaymentHeaderKind.addCard;
    final title = isAddCard ? S.addCard : S.paymentSecureHeading;
    final subtitle = isAddCard ? S.addCardSubtitle : S.paymentCardSubtitle;

    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.lg,
        end: AppSpacing.lg,
        top: AppSpacing.xs,
        bottom: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DesignText(
            title,
            page: 'payment',
            label: 'screenTitle',
            style: AppFonts.bold18(context)
                .copyWith(color: AppColor.paymentInk),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.paymentMutedInk),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColor.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.r20),
              border: Border.all(color: AppColor.primaryRing.withAlpha(45)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  AppIcons.shield,
                  size: AppIconSize.sm,
                  color: AppColor.primaryColorDeep,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    S.cardSecurityHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.regular12(context)
                        .copyWith(color: AppColor.primaryColorDeep),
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

/// Official scheme artwork already shipped with the payment integration.
class PaymentNetworkIndicators extends StatelessWidget {
  const PaymentNetworkIndicators({super.key, this.madaOnly = false});

  final bool madaOnly;

  static const _networks = <(String, String)>[
    ('assets/images/visa.png', 'Visa'),
    ('assets/images/mastercard.png', 'Mastercard'),
    ('assets/images/mada.png', 'mada'),
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    label: madaOnly ? S.madaCardNetworkOnly : S.supportedCardNetworks,
    child: ExcludeSemantics(
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final (asset, name)
              in (madaOnly ? _networks.skip(2) : _networks))
            Container(
              width: AppSizes.px64,
              height: AppSizes.px36,
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: AppColor.paymentField,
                borderRadius: BorderRadius.circular(AppRadius.r8),
                border: Border.all(color: AppColor.modernBorder),
              ),
              child: Image.asset(
                asset,
                fit: BoxFit.contain,
                semanticLabel: name,
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Text(
                    name,
                    textDirection: TextDirection.ltr,
                    style: AppFonts.semiBold10(context)
                        .copyWith(color: AppColor.paymentMutedInk),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
