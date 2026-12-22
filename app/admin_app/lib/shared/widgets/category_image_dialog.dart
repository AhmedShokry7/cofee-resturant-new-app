import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/image_compression/image_compression_policy.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/services/admin_image_picker.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

/// The dialog that changes the picture of a category.
///
/// It offers the same two sources as the gallery of a product: a file of
/// the device (uploaded to the bucket) or a link that is already hosted.
class CategoryImageDialog extends StatefulWidget {
  const CategoryImageDialog({
    super.key,
    required this.currentImageUrl,
    required this.onApply,
    this.onRemove,
    this.onPickPicture,
    this.allowLink = true,
    this.previewHeight = AppDimensions.imageDialogPreviewHeight,
    this.maxBodyHeight = AppDimensions.imageDialogMaxBodyHeight,
    this.bodyWidth = AppDimensions.dialogBodyWidthWide,
    this.previewFit = BoxFit.cover,
    this.compressionPolicy = ImageCompressionPolicies.category,
  });

  /// The picture the category has right now, if any.
  final String? currentImageUrl;

  /// Called with the source the admin picked.
  final Future<void> Function(ProductImageSource source) onApply;

  /// Called when the admin wants to remove the picture.
  ///
  /// It has to finish before the dialog closes: a picture that is gone from
  /// the bucket while its category still points at it shows as a broken image
  /// with no way for the admin to know what went wrong.
  final Future<void> Function()? onRemove;

  /// Picks a picture from the device; tests can give their own.
  final Future<ProductImageSource?> Function()? onPickPicture;

  /// Whether a hosted link is an answer. Buckets that store a path the row has
  /// to repeat — a staff picture lives in `staff/<id>/` — refuse one, and the
  /// option is then not shown rather than shown and rejected.
  final bool allowLink;
  final double previewHeight;
  final double maxBodyHeight;
  final double bodyWidth;
  final BoxFit previewFit;

  /// Compression policy for device-picked pictures. Callers whose picture
  /// is not a category (banner, staff avatar, campaign, …) pass their
  /// own; the picker fallback applies it.
  final ImageCompressionPolicy compressionPolicy;

  @override
  State<CategoryImageDialog> createState() => _CategoryImageDialogState();
}

class _CategoryImageDialogState extends State<CategoryImageDialog> {
  bool _busy = false;
  String? _phaseText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(S.imageSource),
      // عرض ثابت لا حد أقصى فقط: بدونه ينكمش الحوار على أضيق خيار
      // (سطرا الرفع والرابط) فيظهر رفيعًا صغيرًا لا يليق بخياراته.
      content: SizedBox(
        width: widget.bodyWidth,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: widget.maxBodyHeight),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.currentImageUrl != null &&
                    widget.currentImageUrl!.trim().isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: SizedBox(
                      width: double.infinity,
                      height: widget.previewHeight,
                      child: CachedNetworkImage(
                        imageUrl: widget.currentImageUrl!,
                        fit: widget.previewFit,
                        errorWidget: (_, _, _) => const ColoredBox(
                          color: AppColor.secondaryColor,
                          child: Center(child: Icon(AppIcons.imageAdd01)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_busy) ...[
                  Center(child: CircularProgressIndicator()),
                  if (_phaseText != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _phaseText!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColor.greyColor,
                      ),
                    ),
                  ],
                ] else ...[
                  ListTile(
                    leading: const Icon(AppIcons.imageAdd01, size: 20),
                    title: Text(S.uploadFromDevice),
                    subtitle: Text(
                      S.imageFormats,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColor.greyColor,
                      ),
                    ),
                    onTap: _busy ? null : _pickFromDevice,
                  ),
                  if (widget.allowLink) ...[
                    ListTile(
                      leading: const Icon(AppIcons.link01, size: 20),
                      title: Text(S.useImageLink),
                      onTap: _busy ? null : _askForLink,
                    ),
                  ],
                  if (widget.currentImageUrl != null &&
                      widget.currentImageUrl!.isNotEmpty &&
                      widget.onRemove != null) ...[
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        AppIcons.delete01,
                        size: 20,
                        color: AppColor.errorColor,
                      ),
                      title: Text(
                        S.deleteImage,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColor.errorColor,
                        ),
                      ),
                      onTap: _busy ? null : _removeImage,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(S.cancel),
        ),
      ],
    );
  }

  Future<void> _pickFromDevice() async {
    final source = await widget.onPickPicture?.call();
    if (source != null) {
      await _apply(source);
      return;
    }

    try {
      final picked = await pickAdminImage(policy: widget.compressionPolicy);
      if (picked == null) return;
      await _apply(picked);
    } catch (error) {
      if (!mounted) return;
      _showMessage(_messageFor(error), isError: true);
    }
  }

  /// Why the picture did not reach the panel: the reason the app already
  /// names is shown alone, and anything else is named as a failure to open it.
  String _messageFor(Object error) =>
      adminErrorMessage(error, fallback: S.imageCouldNotBeOpened);

  Future<void> _askForLink() async {
    final controller = TextEditingController(
      text: widget.currentImageUrl ?? '',
    );
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.useImageLink),
        content: adminDialogFormContent(
          child: TextField(
            controller: controller,
            autofocus: true,
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColor.darkTextSecondary
                  : AppColor.greyColor,
            ),
            decoration: InputDecoration(hintText: S.imageUrl),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(S.save),
          ),
        ],
      ),
    );
    if (url == null || url.trim().isEmpty) return;
    await _apply(ProductImageSource.link(url.trim()));
  }

  Future<void> _apply(ProductImageSource source) async {
    setState(() {
      _busy = true;
      final compression = source.compression;
      _phaseText = source.isLink
          ? S.savingImage
          : (compression != null && !compression.skipped
                ? S.imageOptimizedSummary(compression.summary)
                : S.uploadingImage);
    });

    try {
      await widget.onApply(source);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phaseText = null;
      });
      _showMessage(
        adminErrorMessage(error, fallback: S.imageActionFailed),
        isError: true,
      );
    }
  }

  Future<void> _removeImage() async {
    final remove = widget.onRemove;
    if (remove == null) return;

    setState(() {
      _busy = true;
      _phaseText = S.savingImage;
    });
    try {
      await remove();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _phaseText = null;
      });
      _showMessage(
        adminErrorMessage(error, fallback: S.imageActionFailed),
        isError: true,
      );
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.dismissAppToasts();
    messenger.showAppToast(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColor.errorColor : null,
      ),
    );
  }
}
