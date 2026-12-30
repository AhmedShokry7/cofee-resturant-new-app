import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';

import 'package:admin_app/features/catalog/presentation/widgets/product_card_fields.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';

/// The title row: the product mark and the name of the product.
class ProductCardNameRow extends StatelessWidget {
  const ProductCardNameRow({
    super.key,
    required this.nameController,
    this.onMore,
    this.moreKey,
    this.readOnly = false,
  });

  final TextEditingController nameController;
  final VoidCallback? onMore;

  /// True on a card the admin may not write: the value is shown, not edited.
  final bool readOnly;

  /// Finds the button of the menu, so the menu opens under it.
  final GlobalKey? moreKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        RecordActionBox(
          key: moreKey,
          icon: AppIcons.package,
          onTap: onMore,
          radiusStart: true,
        ),
        Expanded(
          child: RecordTextFieldBox(
            controller: nameController,
            hint: S.productName,
            readOnly: readOnly,
          ),
        ),
      ],
    );
  }
}

/// The price row: the currency mark, the price and the Riyal symbol.
///
/// When the product carries a discount, the price the customer pays is stated
/// under the field, so the admin sees what the catalogue will sell for.
class ProductCardPriceRow extends StatelessWidget {
  const ProductCardPriceRow({
    super.key,
    required this.priceController,
    this.discountedPrice,
    this.discountPercentage,
    this.discountActive = true,
    this.onMore,
    this.readOnly = false,
  });

  final TextEditingController priceController;

  /// The price after the discount, when one applies.
  final double? discountedPrice;

  /// The discount in percent.
  final double? discountPercentage;

  /// False when the discount is scheduled or expired.
  final bool discountActive;

  final VoidCallback? onMore;

  /// True on a card the admin may not write: the price is shown, not edited.
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        RecordActionBox(
          icon: AppIcons.money01,
          onTap: onMore,
          radiusStart: true,
        ),
        Expanded(
          child: RecordTextFieldBox(
            controller: priceController,
            hint: S.price,
            readOnly: readOnly,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩.]')),
            ],
          ),
        ),
        RecordActionBox(
          onTap: onMore,
          radiusEnd: true,
          child: const CurrencyIcon(size: 14),
        ),
      ],
    );

    return row;
  }
}

/// The category row: the category of the product and the add action.
class ProductCardCategoryRow extends StatelessWidget {
  const ProductCardCategoryRow({
    super.key,
    required this.categoryName,
    required this.onPickCategory,
    this.onAddCategory,
    this.muted = false,
  });

  final String categoryName;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddCategory;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: RecordSelectBox(
            value: categoryName,
            onTap: onPickCategory,
            muted: muted,
          ),
        ),
        AdminCreateButton(
          label: S.addCategoryShort,
          onPressed: onAddCategory,
          radiusStart: false,
          minHeight: AppDimensions.recordFieldHeight,
        ),
      ],
    );
  }
}
