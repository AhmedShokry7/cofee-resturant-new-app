import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_price.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class OrderItemCard extends StatelessWidget {
  const OrderItemCard({
    super.key,
    required this.product,
    this.quantity = 1,
    this.note = '',
    this.unitPrice,
  });

  final ProductModel product;
  final int quantity;
  final String note;

  /// Variant-adjusted unit price. Null = base price (catalog display).
  final double? unitPrice;

  @override
  Widget build(BuildContext context) {
    final effectiveUnit = unitPrice ?? product.price;
    final designTheme = context.maybeRead<DesignCubit>()?.state.theme;
    final modern =
        designTheme?.presetForScreen('checkout') == DesignPreset.modern;
    final spacingFactor = modern ? designTheme!.spacingScale.factor : 1.0;
    final radiusFactor = modern ? designTheme!.radiusScale.factor : 1.0;
    final imageExtent = AppSizes.px64 * (modern ? 1.125 : 1.0);
    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.md * spacingFactor),
      padding: EdgeInsets.all(AppSpacing.md * spacingFactor),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r16 * radiusFactor),
        border: Border.all(color: AppColor.borderColor),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(
              AppDimensions.cardRadius * radiusFactor,
            ),
            child: SizedBox(
              height: imageExtent,
              width: imageExtent,
              child: ProductImageView(product: product),
            ),
          ),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: AppFonts.semiBold16(context),
                  maxLines: modern ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (note.isNotEmpty) ...[
                  SizedBox(height: AppSpacing.xxs * spacingFactor),
                  Text(
                    note,
                    maxLines: modern ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.regular12(context)
                        .copyWith(color: context.customerOnSurfaceVariant),
                  ),
                ],
                SizedBox(height: AppSpacing.xs * spacingFactor),
                Row(
                  children: [
                    Text(
                      '$quantity × ',
                      style: AppFonts.regular12(context)
                          .copyWith(color: context.customerOnSurfaceVariant),
                    ),
                    Expanded(
                      child: PriceLabel(
                        amount: effectiveUnit,
                        style: AppFonts.regular12(context)
                            .copyWith(color: context.customerOnSurfaceVariant),
                        iconSize: 12,
                        iconColor: context.customerOnSurfaceVariant,
                      ),
                    ),
                    if (unitPrice == null)
                      ProductPrice(product: product)
                    else
                      PriceLabel(
                        amount: effectiveUnit * quantity,
                        style: AppFonts.semiBold14(context)
                            .copyWith(color: context.customerPrimary),
                        iconSize: 14,
                        iconColor: context.customerPrimary,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
