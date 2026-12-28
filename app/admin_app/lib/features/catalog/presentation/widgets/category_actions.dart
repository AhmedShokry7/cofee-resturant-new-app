import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_category.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_category_cubit.dart';
import 'package:admin_app/features/catalog/presentation/widgets/product_dialogs.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';
import 'package:admin_app/shared/widgets/category_image_dialog.dart';

/// The dialog that creates or edits a category; it writes through the cubit
/// of the page and closes itself when the write succeeded.
Future<void> showCategoryDataDialog({
  required BuildContext context,
  required AdminCategoryCubit cubit,
  AdminCategory? initialCategory,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (context) => CategoryDataDialog(
      initialCategory: initialCategory,
      onSave: (nameAr, nameEn, descriptionAr, descriptionEn) async {
        try {
          final AdminCategory category;
          if (initialCategory == null) {
            category = await cubit.createCategory(
              nameAr: nameAr,
              nameEn: nameEn,
              descriptionAr: descriptionAr,
              descriptionEn: descriptionEn,
            );
          } else {
            category = await cubit.updateCategory(
              categoryId: initialCategory.id,
              nameAr: nameAr,
              nameEn: nameEn,
              descriptionAr: descriptionAr,
              descriptionEn: descriptionEn,
            );
          }
          if (!context.mounted) return;
          Navigator.of(context).pop(category);
        } catch (error) {
          messenger.showAppToast(
            SnackBar(content: Text(adminErrorMessage(error))),
          );
        }
      },
    ),
  );
}

/// Opens the dialog that replaces or removes the picture of a category.
Future<void> showCategoryImageDialog({
  required BuildContext context,
  required AdminCategoryCubit cubit,
  required AdminCategory category,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => CategoryImageDialog(
      currentImageUrl: category.imageUrl,
      onApply: (source) async {
        if (source.isLink) {
          await cubit.updateCategoryImage(category.id, source.url);
        } else {
          await cubit.uploadCategoryImage(
            categoryId: category.id,
            bytes: source.bytes!,
            fileName: source.fileName!,
            contentType: source.contentType!,
          );
        }
      },
      onRemove: () async {
        // The row goes empty first: a file that no row points at is only
        // wasted space, while a row that points at a deleted file is a broken
        // picture the admin cannot fix from here.
        await cubit.updateCategoryImage(category.id, null);
        await cubit.deleteCategoryImageFile(category.imageUrl);
      },
    ),
  );
}

/// Asks the admin to confirm the deletion of a category, then deletes it.
void confirmDeleteCategory(
  BuildContext context,
  AdminCategoryCubit cubit,
  AdminCategory category,
) {
  showConfirmDeleteDialog(
    context,
    message: S.deleteCategoryConfirm(category.nameAr),
    deletedMessage: S.deleted,
    onConfirm: () async {
      try {
        await cubit.deleteCategory(category.id);
      } catch (error) {
        if (!context.mounted) return;
        showErrorSnackBar(
          context,
          S.couldNotDeleteCategory(adminErrorMessage(error)),
        );
      }
    },
  );
}

/// Asks the admin to confirm deleting every selected category.
Future<void> confirmDeleteSelectedCategories(
  BuildContext context,
  AdminCategoryCubit cubit,
) {
  final count = cubit.state.selectedCount;
  if (count == 0) return Future<void>.value();
  return confirmBulkDelete(
    context,
    title: S.deleteSelectedCategories,
    message: S.deleteCategoriesConfirm(count),
    onDelete: cubit.deleteSelected,
    deletedMessage: S.categoriesDeleted,
    partialMessage: S.categoriesDeletePartial,
    totalCount: count,
  );
}

/// Activates or deactivates a category, and reports a failure to the admin.
Future<void> toggleCategoryActive(
  BuildContext context,
  AdminCategoryCubit cubit,
  AdminCategory category,
) async {
  try {
    await cubit.toggleActive(category);
  } catch (error) {
    if (!context.mounted) return;
    showErrorSnackBar(
      context,
      S.couldNotUpdateCategory(adminErrorMessage(error)),
    );
  }
}
