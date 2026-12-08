import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

/// Renders either a database URL or a bundled asset used by the offline menu.
///
/// Image selection lives in [ProductModel.displayImageUrl]; every rendering
/// rule (caching, loader, fallback) lives in [DbImage].
class ProductImageView extends StatelessWidget {
  const ProductImageView({super.key, required this.product, this.fit});

  final ProductModel product;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final pixelRatio = MediaQuery.devicePixelRatioOf(context);
      int? cachePixels(double logicalPixels) {
        if (!logicalPixels.isFinite || logicalPixels <= 0) return null;
        // Keep decoded product tiles near their physical display size. The
        // cap prevents unbounded cache variants in very large desktop panes.
        return (logicalPixels * pixelRatio).ceil().clamp(1, 2048).toInt();
      }

      return DbImage(
        image: product.displayImageUrl,
        fit: fit ?? DbImage.fitFromName(product.imageFit),
        alignment: DbImage.alignmentFromName(product.imageAlignment),
        memCacheWidth: cachePixels(constraints.maxWidth),
        memCacheHeight: cachePixels(constraints.maxHeight),
      );
    },
  );
}
