import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class CardPreview extends StatelessWidget {
  const CardPreview({
    super.key,
    required this.number,
    required this.name,
    required this.expiry,
  });

  final String number;
  final String name;
  final String expiry;

  @override
  Widget build(BuildContext context) {
    final brand = detectCardBrand(number);
    final colors = switch (brand) {
      CardBrand.visa => const [Color(0xff1434CB), Color(0xff071B5B)],
      CardBrand.mastercard => const [Color(0xff303030), Color(0xff111111)],
      CardBrand.amex => const [Color(0xff2E77BC), Color(0xff17466E)],
      CardBrand.mada => const [Color(0xff6B2D91), Color(0xff35154F)],
      CardBrand.discover => const [Color(0xff333333), Color(0xff151515)],
      CardBrand.unionPay => const [Color(0xffD63435), Color(0xff163E78)],
      CardBrand.unknown => [AppColor.primaryColor, AppColor.secondryColor],
    };
    return AspectRatio(
      aspectRatio: 1.586,
      child: Container(
        padding: EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(AppRadius.r16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  AppIcons.creditCard,
                  color: AppColor.whiteColor,
                  size: AppSizes.px28,
                ),
                if (brand != CardBrand.unknown)
                  Text(
                    brand.label,
                    style: AppFonts.bold16(context).copyWith(
                      color: AppColor.whiteColor,
                      letterSpacing: AppLetterSpacings.brand,
                    ),
                  ),
              ],
            ),
            const Spacer(),
            Text(
              number.isEmpty ? "#### #### #### ####" : number,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.semiBold18(context).copyWith(
                color: AppColor.whiteColor,
                letterSpacing: AppLetterSpacings.number,
              ),
            ),
            SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _CardField(
                    label: S.cardHolder,
                    value: name.isEmpty ? S.yourName : name.toUpperCase(),
                  ),
                ),
                SizedBox(width: AppSpacing.md),
                _CardField(
                  label: S.expires,
                  value: expiry.isEmpty ? "MM/YY" : expiry,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CardField extends StatelessWidget {
  const _CardField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.regular12(context)
              .copyWith(color: AppColor.whiteColor.withValues(alpha: 0.7)),
        ),
        SizedBox(height: AppSpacing.xxs),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.medium14(context)
              .copyWith(color: AppColor.whiteColor),
        ),
      ],
    );
  }
}
