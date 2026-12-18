import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/bundles/data/bundle_pricing.dart'
    as pricing;
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/shared/utils/direction_aware_icons.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/expandable_transition.dart';

/// Full-width bundle row for vertical lists (e.g. the Bundles tab).
class BundleListTile extends StatelessWidget {
  const BundleListTile({super.key, required this.bundle, this.productsById});

  final BundleModel bundle;

  /// Already-loaded catalogue rows. Callers that have them should pass them so
  /// one tile does not issue its own query.
  final Map<String, ProductModel>? productsById;

  @override
  Widget build(BuildContext context) {
    final byId = productsById ?? const <String, ProductModel>{};
    final bundleImage = bundle.image.trim();
    // Without the loaded catalogue there is nothing to compare the bundle
    // price against, so the tile shows its own price as the pre-discount one.
    final original = productsById == null
        ? bundle.price
        : pricing.bundleOriginalTotal(bundle, byId);
    final bundlePrice = productsById == null
        ? bundle.price
        : pricing.bundleEffectivePrice(bundle, byId);
    return ExpandableBundleTransition(
      bundle: bundle,
      borderRadius: BorderRadius.circular(AppRadius.r16),
      fallback: () =>
          Navigator.of(context)
              .pushNamed(BundleDetailsPage.routeName, arguments: bundle),
      childBuilder: (context, open, slotTag, suppressGlobalKeys) =>
          GestureDetector(
            onTap: open,
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: EdgeInsets.only(bottom: AppSpacing.md),
              padding: EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColor.cardSurface,
                borderRadius: BorderRadius.circular(AppRadius.r16),
                border: Border.all(color: AppColor.borderColor),
              ),
              child: Row(
                children: [
                  if (bundleImage.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.cardRadius,
                      ),
                      child: SizedBox(
                        height: AppSizes.px78,
                        width: AppSizes.px78,
                        child: DbImage(image: bundleImage),
                      ),
                    ),
                    SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bundle.title,
                          style: AppFonts.semiBold16(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: AppSpacing.xs),
                        Text(
                          bundle.subtitle,
                          style: AppFonts.regular12(context)
                              .copyWith(color: AppColor.greyColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Flexible(
                              child: PriceLabel(
                                amount: bundlePrice,
                                style: AppFonts.semiBold14(context)
                                    .copyWith(color: AppColor.primaryColor),
                                iconSize: AppSizes.px14,
                                iconColor: AppColor.primaryColor,
                              ),
                            ),
                            if (original > bundlePrice) ...[
                              SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: PriceLabel(
                                  amount: original,
                                  style: AppFonts.regular12(context).copyWith(
                                    color: AppColor.greyColor,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                  iconSize: AppSizes.px12,
                                  iconColor: AppColor.greyColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    DirectionAwareIcons.forward(context),
                    size: AppSizes.px20,
                    color: AppColor.greyColor,
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
