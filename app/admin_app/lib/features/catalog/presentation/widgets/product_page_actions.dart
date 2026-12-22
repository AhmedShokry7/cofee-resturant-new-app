import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/models/admin_category.dart';
import 'package:admin_app/core/models/admin_product.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_product_cubit.dart';
import 'package:admin_app/features/catalog/presentation/widgets/product_dialogs.dart';
import 'package:admin_app/features/catalog/presentation/widgets/product_image_gallery.dart';
import 'package:admin_app/features/catalog/presentation/widgets/product_image_settings.dart';

/// Opens the dialog immediately, then reads the product pictures inside it.
Future<void> showProductImagesDialog({
  required BuildContext context,
  required AdminProductCubit cubit,
  required AdminProduct product,
}) async {
  if (product.isDraft) {
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.saveProductFirst)));
    return;
  }

  var imagesFuture = cubit.loadProductImages(
    product.id,
    fallbackImageUrl: product.imageUrl,
  );

  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, updateDialog) =>
          FutureBuilder<List<AdminProductImage>>(
            future: imagesFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                final size = MediaQuery.sizeOf(context);
                final isNarrow = size.width < AppBreakpoints.imageWorkspace;
                return AlertDialog(
                  title: Text(S.productImages),
                  content: SizedBox(
                    width: isNarrow ? size.width - 32 : 820,
                    height: (size.height * 0.85).clamp(420.0, 780.0),
                    child: Center(
                      child: snapshot.hasError
                          ? Text(S.imageActionFailed)
                          : const CircularProgressIndicator(),
                    ),
                  ),
                  actions: [
                    if (snapshot.hasError)
                      TextButton(
                        onPressed: () => updateDialog(() {
                          imagesFuture = cubit.loadProductImages(
                            product.id,
                            fallbackImageUrl: product.imageUrl,
                          );
                        }),
                        child: Text(S.tryAgain),
                      ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(S.close),
                    ),
                  ],
                );
              }
              return ProductImageGallery(
                images: snapshot.data!,
                onReload: () => cubit.loadProductImages(product.id),
                onAdd: (source, onPhase) => cubit.addProductImageFrom(
                  productId: product.id,
                  source: source,
                  onPhase: onPhase,
                ),
                onReplace: (image, source, onPhase) =>
                    cubit.replaceProductImageFrom(
                      image: image,
                      source: source,
                      onPhase: onPhase,
                    ),
                onDelete: cubit.deleteProductImage,
                onSetPrimary: cubit.setPrimaryProductImage,
                onEdit: (image, bytes, fileName) =>
                    cubit.replaceProductImageFrom(
                      image: image,
                      // The editor names its result for the format the
                      // compression pipeline actually produced, so the
                      // type follows the extension instead of assuming
                      // the editor's old PNG-only output.
                      source: ProductImageSource.file(
                        bytes,
                        fileName,
                        _contentTypeOf(fileName),
                      ),
                    ),
                onApplySettings:
                    ({
                      required image,
                      required fit,
                      required alignment,
                      required scope,
                    }) => scope == ImageSettingsScope.allPictures
                    ? cubit.applyProductImageSettings(
                        productId: product.id,
                        fit: fit,
                        alignment: alignment,
                      )
                    : cubit.updateProductImageSettings(
                        image: image,
                        fit: fit,
                        alignment: alignment,
                      ),
              );
            },
          ),
    ),
  );
}

/// Opens the dialog that writes a new product through the cubit of the page.
Future<void> showProductDataDialog({
  required BuildContext context,
  required AdminProductCubit cubit,
  required List<AdminCategory> categories,
}) {
  final draft = AdminProduct.draft(
    'draft-${DateTime.now().microsecondsSinceEpoch}',
  );
  return showDialog<void>(
    context: context,
    builder: (context) => ProductDataDialog(
      product: draft,
      language: AppLocale.instance.language,
      categories: categories,
      cubit: cubit,
      onSave: (product) => cubit.saveProduct(product),
    ),
  );
}

String _contentTypeOf(String fileName) {
  final name = fileName.toLowerCase();
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}
