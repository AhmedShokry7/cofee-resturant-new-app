import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/image_compression/image_compression_policy.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/presentation/manager/admin_banner_cubit.dart';
import 'package:admin_app/shared/widgets/category_image_dialog.dart';

/// Opens the dialog that replaces or removes the picture of a banner.
Future<void> showBannerImageDialog({
  required BuildContext context,
  required AdminBannerCubit cubit,
  required AdminBanner banner,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => BannerImageDialog(cubit: cubit, banner: banner),
  );
}

/// Changes the picture of one banner through the cubit of the page, so the
/// card of the banner shows the new picture as soon as it is written.
class BannerImageDialog extends StatelessWidget {
  const BannerImageDialog({
    super.key,
    required this.cubit,
    required this.banner,
  });

  final AdminBannerCubit cubit;
  final AdminBanner banner;

  @override
  Widget build(BuildContext context) {
    return CategoryImageDialog(
      compressionPolicy: ImageCompressionPolicies.marketingBanner,
      currentImageUrl: banner.imageUrl,
      previewHeight: AppDimensions.bannerImageDialogPreviewHeight,
      maxBodyHeight: AppDimensions.bannerImageDialogMaxBodyHeight,
      bodyWidth: AppDimensions.dialogBodyWidthWide,
      previewFit: BoxFit.cover,
      onApply: (source) async {
        if (source.isLink) {
          await cubit.updateBannerImage(banner.id, source.url);
        } else {
          await cubit.uploadBannerImage(
            bannerId: banner.id,
            bytes: source.bytes!,
            fileName: source.fileName!,
            contentType: source.contentType!,
          );
        }
      },
      onRemove: () async {
        await cubit.updateBannerImage(banner.id, null);
        await cubit.deleteBannerImageFile(banner.imageUrl);
      },
    );
  }
}
