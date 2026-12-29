import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';

import 'dart:typed_data';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/image_compression/flutter_image_compress_adapter.dart';
import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/image_compression/image_compression_service.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/customer_bundles/data/model/customer_bundle.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/supabase_product_repository.dart';
import 'package:new_coffee/features/menu/presentation/views/product_details_page.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

class CustomerBundleEditorPage extends StatefulWidget {
  const CustomerBundleEditorPage({super.key});
  static const routeName = '/customer-bundle-editor';

  @override
  State<CustomerBundleEditorPage> createState() =>
      _CustomerBundleEditorPageState();
}

class _CustomerBundleEditorPageState extends State<CustomerBundleEditorPage> {
  final _nameAr = NoComposingUnderlineController();
  final _nameEn = NoComposingUnderlineController();
  final _descriptionAr = NoComposingUnderlineController();
  final _descriptionEn = NoComposingUnderlineController();
  final List<CustomerBundleItem> _items = <CustomerBundleItem>[];
  bool _saving = false;
  bool _pickingImage = false;
  bool _removeBundleImage = false;
  Uint8List? _pickedImageBytes;
  bool _loading = true;
  List<Map<String, dynamic>> _products = const [];
  String? _error;
  bool _initialized = false;

  CustomerBundle? _editing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is CustomerBundle) {
      _editing = args;
      final hasLocalizedNames = args.nameAr != null || args.nameEn != null;
      final hasLocalizedDescriptions =
          args.descriptionAr != null || args.descriptionEn != null;
      _nameAr.text = args.nameAr ?? (hasLocalizedNames ? '' : args.name);
      _nameEn.text = args.nameEn ?? (hasLocalizedNames ? '' : args.name);
      _descriptionAr.text =
          args.descriptionAr ??
          (hasLocalizedDescriptions ? '' : args.description ?? '');
      _descriptionEn.text =
          args.descriptionEn ??
          (hasLocalizedDescriptions ? '' : args.description ?? '');
      _items.addAll(args.items);
    }
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final c = SupabaseService.client;
      final rows = await c
          .from('products')
          .select('id,name_ar,name_en,base_price,image_url')
          .eq('is_active', true)
          .limit(1000);
      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _nameAr.dispose();
    _nameEn.dispose();
    _descriptionAr.dispose();
    _descriptionEn.dispose();
    super.dispose();
  }

  Future<void> _addItemDialog() async {
    String? productId;
    int qty = 1;
    String query = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          scrollable: true,
          title: DesignText(
            S.addItem,
            page: 'customer_bundle_editor',
            label: 'addItem',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                spellCheckConfiguration:
                    const SpellCheckConfiguration.disabled(),
                autofocus: true,
                decoration: InputDecoration(
                  labelText: S.search,
                  hintText: S.product,
                  prefixIcon: const Icon(AppIcons.search),
                ),
                onChanged: (value) => setDialog(() => query = value.trim()),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (productId == null)
                SizedBox(
                  width: double.maxFinite,
                  height:
                      (MediaQuery.sizeOf(ctx).height -
                              MediaQuery.viewInsetsOf(ctx).bottom -
                              320)
                          .clamp(120.0, 460.0),
                  child: Builder(
                    builder: (context) {
                      final normalized = query.toLowerCase();
                      final matches = _products
                          .where((product) {
                            final name =
                                '${product['name_ar'] ?? ''} ${product['name_en'] ?? ''}'
                                    .toLowerCase();
                            return normalized.isEmpty ||
                                name.contains(normalized);
                          })
                          .toList(growable: false);
                      if (matches.isEmpty) {
                        return Center(
                          child: DesignText(
                            S.noProductsFound,
                            page: 'customer_bundle_editor',
                            label: 'noProductsFound',
                          ),
                        );
                      }
                      return ListView.builder(
                        itemCount: matches.length,
                        itemBuilder: (context, index) {
                          final product = matches[index];
                          return ListTile(
                            dense: true,
                            leading: _productThumbnail(
                              product['image_url'] as String?,
                            ),
                            title: Text(
                              pickText((
                                ar: '${product['name_ar'] ?? ''}',
                                en: '${product['name_en'] ?? ''}',
                              ), isArabic: AppLocale.instance.isArabic),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: PriceLabel(
                              amount:
                                  (product['base_price'] as num?)?.toDouble() ??
                                  0,
                            ),
                            onTap: () => setDialog(
                              () => productId = product['id'] as String,
                            ),
                          );
                        },
                      );
                    },
                  ),
                )
              else
                Builder(
                  builder: (context) {
                    final product = _products.firstWhere(
                      (item) => item['id'] == productId,
                    );
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: _productThumbnail(
                        product['image_url'] as String?,
                      ),
                      title: Text(
                        pickText((
                          ar: '${product['name_ar'] ?? ''}',
                          en: '${product['name_en'] ?? ''}',
                        ), isArabic: AppLocale.instance.isArabic),
                      ),
                      subtitle: PriceLabel(
                        amount:
                            (product['base_price'] as num?)?.toDouble() ?? 0,
                      ),
                      trailing: CustomIconButton(
                        tooltip: S.edit,
                        icon: const Icon(AppIcons.edit),
                        onPressed: () => setDialog(() => productId = null),
                      ),
                    );
                  },
                ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                initialValue: qty,
                decoration: InputDecoration(labelText: S.quantity),
                items: List.generate(99, (i) => i + 1)
                    .map(
                      (q) => DropdownMenuItem<int>(value: q, child: Text('$q')),
                    )
                    .toList(),
                onChanged: (v) => setDialog(() => qty = v ?? 1),
              ),
            ],
          ),
          actions: [
            CustomTextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: DesignText(
                S.cancel,
                page: 'customer_bundle_editor',
                label: 'cancel',
              ),
            ),
            CustomBtn(
              text: S.addItem,
              enabled: productId != null,
              onPressed: () {
                if (productId == null) return;
                final p = _products.firstWhere((e) => e['id'] == productId);
                setState(() {
                  final existingIndex = _items.indexWhere(
                    (item) => item.productId == productId,
                  );
                  if (existingIndex >= 0) {
                    final current = _items[existingIndex];
                    _items[existingIndex] = CustomerBundleItem(
                      id: current.id,
                      bundleId: current.bundleId,
                      productId: current.productId,
                      quantity: (current.quantity + qty).clamp(1, 99).toInt(),
                      productNameAr: current.productNameAr,
                      productNameEn: current.productNameEn,
                      productImageUrl: current.productImageUrl,
                      unitPrice: current.unitPrice,
                      selectedOptions: current.selectedOptions,
                      note: current.note,
                    );
                  } else {
                    _items.add(
                      CustomerBundleItem(
                        id: '',
                        bundleId: '',
                        productId: productId!,
                        quantity: qty,
                        productNameAr: p['name_ar'] as String?,
                        productNameEn: p['name_en'] as String?,
                        productImageUrl: p['image_url'] as String?,
                        unitPrice: (p['base_price'] as num?)?.toDouble(),
                      ),
                    );
                  }
                });
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickBundleImage() async {
    if (_pickingImage || _saving) return;
    setState(() => _pickingImage = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final image = await defaultImageCompressionService.compress(
        await file.readAsBytes(),
        ImageCompressionPolicies.product.copyWith(
          maxLongEdge: 1280,
          targetBytes: 350 * 1024,
        ),
      );
      if (!mounted) return;
      if (!image.format.isBucketApproved) {
        _showImageMessage(S.photoFormatUnsupported);
        return;
      }
      setState(() {
        _pickedImageBytes = image.bytes;
        _removeBundleImage = false;
      });
    } on ImageCompressionException catch (error) {
      if (mounted) {
        final message = switch (error.failure) {
          ImageCompressionFailure.unsupportedFormat ||
          ImageCompressionFailure.corrupt ||
          ImageCompressionFailure.empty => S.photoFormatUnsupported,
          _ => S.photoUploadFailed,
        };
        _showImageMessage(message);
      }
    } catch (_) {
      if (mounted) _showImageMessage(S.imagePickerFailed);
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  void _removePickedBundleImage() {
    setState(() {
      _pickedImageBytes = null;
      _removeBundleImage = _editing?.imagePath != null;
    });
  }

  void _showImageMessage(String message) {
    ScaffoldMessenger.of(context)
      ..dismissAppToasts()
      ..showAppToast(SnackBar(content: Text(message)));
  }

  Widget _bundleImagePreview() {
    final bytes = _pickedImageBytes;
    if (bytes != null) {
      return Image.memory(bytes, fit: BoxFit.contain);
    }
    final url = _editing?.imageUrl;
    if (!_removeBundleImage && url != null && url.isNotEmpty) {
      return DbImage(
        image: url,
        fit: BoxFit.contain,
        width: AppSizes.px78,
        height: AppSizes.px78,
        borderRadius: BorderRadius.circular(AppSizes.px12),
      );
    }
    return Container(
      color: AppColor.surfaceColor,
      alignment: Alignment.center,
      child: Icon(AppIcons.imageMissing, color: AppColor.greyColor),
    );
  }

  Widget _bundleImageSection() {
    final hasSelectedImage = _pickedImageBytes != null;
    final hasSavedImage = _editing?.imagePath != null && !_removeBundleImage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              AppIcons.image,
              size: AppIconSize.md,
              color: AppColor.primaryColor,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              S.bundleImageOptional,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          color: AppColor.primarySoft,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.r12),
                  child: Semantics(
                    image: true,
                    label: S.bundleImageOptional,
                    child: ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: AppSizes.px78,
                        child: _bundleImagePreview(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        S.bundleImageHint,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColor.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          CustomTextButton.icon(
                            onPressed: _pickingImage || _saving
                                ? null
                                : _pickBundleImage,
                            icon: _pickingImage
                                ? const SizedBox(
                                    width: AppIconSize.md,
                                    height: AppIconSize.md,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(AppIcons.add),
                            label: Text(
                              hasSelectedImage || hasSavedImage
                                  ? S.bundleChangeImage
                                  : S.bundleChooseImage,
                            ),
                          ),
                          if (hasSelectedImage || hasSavedImage)
                            CustomIconButton(
                              onPressed: _saving
                                  ? null
                                  : _removePickedBundleImage,
                              icon: const Icon(AppIcons.delete),
                              tooltip: S.bundleRemoveImage,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _productThumbnail(String? imageUrl) {
    final url = imageUrl?.trim() ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.r8),
      child: SizedBox.square(
        dimension: AppDimensions.tapTargetMin,
        child: url.isEmpty
            ? const ColoredBox(
                color: AppColor.subtleOverlay,
                child: Icon(AppIcons.coffee),
              )
            : DbImage(image: url, fit: BoxFit.cover),
      ),
    );
  }

  Future<void> _openProduct(String productId) async {
    try {
      final products = await SupabaseProductRepository().getByIds([productId]);
      if (!mounted) return;
      if (products.isEmpty) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: DesignText(
              S.productUnavailable,
              page: 'customer_bundle_editor',
              label: 'productUnavailable',
            ),
          ),
        );
        return;
      }
      await Navigator.of(context)
          .pushNamed(ProductDetailsPage.routeName, arguments: products.first);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: DesignText(
            S.couldNotLoadProduct,
            page: 'customer_bundle_editor',
            label: 'couldNotLoadProduct',
          ),
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: DesignText(
            S.addAtLeastOneBundleProduct,
            page: 'customer_bundle_editor',
            label: 'addAtLeastOneBundleProduct',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final repo = CustomerBundleRepository();
    try {
      if (_editing == null) {
        await repo.createBundle(
          nameAr: _nameAr.text,
          nameEn: _nameEn.text,
          descriptionAr: _descriptionAr.text,
          descriptionEn: _descriptionEn.text,
          isFavorite: false,
          items: _items,
          imageBytes: _pickedImageBytes,
        );
      } else {
        await repo.updateBundle(
          id: _editing!.id,
          nameAr: _nameAr.text,
          nameEn: _nameEn.text,
          descriptionAr: _descriptionAr.text,
          descriptionEn: _descriptionEn.text,
          isFavorite: _editing!.isFavorite,
          items: _items,
          updateLocalizedContent: true,
          imageBytes: _pickedImageBytes,
          removeImage: _removeBundleImage,
          currentImagePath: _editing!.imagePath,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: DesignText(
            S.bundleSaved,
            page: 'customer_bundle_editor',
            label: 'bundleSaved',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: DesignText(
            S.couldNotSaveBundle,
            page: 'customer_bundle_editor',
            label: 'couldNotSaveBundle',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bundleTitle = _editing?.localizedName.trim();
    final title = _editing == null
        ? S.createBundle
        : bundleTitle == null || bundleTitle.isEmpty
        ? S.edit
        : bundleTitle;

    return AuthGuard(
      child: Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: DesignText(
            title,
            page: 'customer_bundle_editor',
            label: _editing == null ? 'title' : 'editTitle',
          ),
        ),
        bottomNavigationBar: _loading || _error != null
            ? null
            : SafeArea(
                top: false,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColor.cardSurface,
                    border: Border(
                      top: BorderSide(color: AppColor.borderColor),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: CustomBtn(
                    text: S.save,
                    onPressed: _submit,
                    isLoading: _saving,
                    enabled: !_saving && !_pickingImage && _items.isNotEmpty,
                    width: double.infinity,
                  ),
                ),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
                  padding: AppLayout.pageBody,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DesignText(
                        S.couldNotLoadBundles,
                        page: 'customer_bundle_editor',
                        label: 'couldNotLoadBundles',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      CustomBtn(
                        text: S.retry,
                        onPressed: () {
                          setState(() {
                            _loading = true;
                            _error = null;
                          });
                          _loadProducts();
                        },
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: AppLayout.pageBody,
                children: [
                  TextField(
                    spellCheckConfiguration:
                        const SpellCheckConfiguration.disabled(),
                    controller: _nameAr,
                    textDirection: TextDirection.rtl,
                    textInputAction: TextInputAction.next,
                    maxLength: 80,
                    decoration: InputDecoration(labelText: S.bundleNameArabic),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    spellCheckConfiguration:
                        const SpellCheckConfiguration.disabled(),
                    controller: _nameEn,
                    textDirection: TextDirection.ltr,
                    textInputAction: TextInputAction.next,
                    maxLength: 80,
                    decoration: InputDecoration(labelText: S.bundleNameEnglish),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    spellCheckConfiguration:
                        const SpellCheckConfiguration.disabled(),
                    controller: _descriptionAr,
                    textDirection: TextDirection.rtl,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: S.bundleDescriptionArabic,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    spellCheckConfiguration:
                        const SpellCheckConfiguration.disabled(),
                    controller: _descriptionEn,
                    textDirection: TextDirection.ltr,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: S.bundleDescriptionEnglish,
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _bundleImageSection(),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    color: AppColor.primarySoft,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: AppSizes.px40,
                            height: AppSizes.px40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColor.cardSurface,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              AppIcons.information,
                              color: AppColor.primaryColor,
                              size: AppIconSize.md,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                DesignText(
                                  S.personalBundlesAreSavedLists,
                                  page: 'customer_bundle_editor',
                                  label: 'personalBundlesAreSavedLists',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  S.personalBundleEditorPriceNote,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: AppColor.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          S.bundleItems,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      CustomTextButton.icon(
                        onPressed: _addItemDialog,
                        icon: const Icon(AppIcons.add),
                        label: DesignText(
                          S.addItem,
                          page: 'customer_bundle_editor',
                          label: 'addItem',
                        ),
                      ),
                    ],
                  ),
                  if (_items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColor.primarySoft,
                          borderRadius: BorderRadius.circular(AppRadius.r12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.lg,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.bundle,
                              color: AppColor.primaryColor,
                              size: AppIconSize.xl,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            DesignText(
                              S.noBundleItems,
                              page: 'customer_bundle_editor',
                              label: 'noBundleItems',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              S.addAtLeastOneBundleProduct,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColor.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ..._items.asMap().entries.map((entry) {
                    final i = entry.key;
                    final it = entry.value;
                    return Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: ListTile(
                        leading: _productThumbnail(it.productImageUrl),
                        title: Text(it.displayName),
                        subtitle: Row(
                          children: [
                            Text('${S.quantity}: ${it.quantity}'),
                            if (it.unitPrice != null) ...[
                              const SizedBox(width: AppSpacing.sm),
                              PriceLabel(amount: it.unitPrice! * it.quantity),
                            ],
                          ],
                        ),
                        trailing: CustomIconButton(
                          icon: const Icon(AppIcons.delete),
                          tooltip: S.delete,
                          onPressed: () => setState(() => _items.removeAt(i)),
                        ),
                        onTap: () => _openProduct(it.productId),
                      ),
                    );
                  }),
                  if (_items.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${S.currentEstimate}: '),
                          PriceLabel(
                            amount: _items.fold<double>(
                              0,
                              (total, item) =>
                                  total + (item.unitPrice ?? 0) * item.quantity,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
