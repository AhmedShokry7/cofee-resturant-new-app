import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

class BannerImage extends StatelessWidget {
  const BannerImage({
    super.key,
    required this.banner,
    this.borderRadius = AppRadius.r8,
  });
  final BannerModel banner;
  final double borderRadius;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final pixelRatio = MediaQuery.devicePixelRatioOf(context);

      int? cachePixels(double logicalPixels) {
        if (!logicalPixels.isFinite || logicalPixels <= 0) return null;
        // Home banners are a high-traffic image surface. Decode close to the
        // bounded physical slot size instead of retaining the uploaded source
        // resolution in memory. Keep the key bucket stable and capped.
        return (logicalPixels * pixelRatio).ceil().clamp(1, 4096).toInt();
      }

      return DbImage(
        image: banner.image,
        // Every banner slot is wider than the 16:9 pictures the dashboard uploads,
        // so `cover` cropped their top and bottom. `fill` shows the whole picture.
        fit: BoxFit.fill,
        width: double.infinity,
        height: double.infinity,
        memCacheWidth: cachePixels(constraints.maxWidth),
        memCacheHeight: cachePixels(constraints.maxHeight),
        borderRadius: BorderRadius.circular(borderRadius),
      );
    },
  );
}
