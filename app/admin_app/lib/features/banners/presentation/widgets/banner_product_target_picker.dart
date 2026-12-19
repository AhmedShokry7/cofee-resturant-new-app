import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/models/admin_product.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';

Future<String?> showBannerProductTargetPicker({
  required BuildContext context,
  required List<AdminProduct> products,
  String? selectedId,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) =>
        _BannerProductTargetPicker(products: products, selectedId: selectedId),
  );
}

class _BannerProductTargetPicker extends StatefulWidget {
  const _BannerProductTargetPicker({required this.products, this.selectedId});

  final List<AdminProduct> products;
  final String? selectedId;

  @override
  State<_BannerProductTargetPicker> createState() =>
      _BannerProductTargetPickerState();
}

class _BannerProductTargetPickerState
    extends State<_BannerProductTargetPicker> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AdminProduct> get _filteredProducts {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return widget.products;

    return widget.products
        .where((product) {
          final searchableText = <String>[
            product.nameAr,
            product.nameEn,
            product.sku,
            product.slug,
          ].join(' ').toLowerCase();
          return searchableText.contains(query);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final filteredProducts = _filteredProducts;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: EdgeInsets.symmetric(
        horizontal: screen.width < AppBreakpoints.dialogPadding
            ? AppSpacing.md
            : AppSpacing.xxxl,
        vertical: AppSpacing.lg,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SizedBox(
          height: math.min(screen.height * .76, 600.0),
          child: Column(
            children: [
              AdminDialogHeader(
                title: S.targetProduct,
                onClose: () => Navigator.of(context).pop(),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: TextField(
                  key: const Key('banner-product-search'),
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: S.searchProductsHint,
                    prefixIcon: const Icon(AppIcons.search01),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: S.clearSearch,
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(AppIcons.cancel01),
                          ),
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Expanded(
                child: filteredProducts.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Text(
                            S.noProductsFound,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.md,
                        ),
                        itemCount: filteredProducts.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSizes.px4),
                        itemBuilder: (context, index) {
                          final product = filteredProducts[index];
                          final selected = product.id == widget.selectedId;
                          final subtitle = <String>[
                            if (product
                                .categoryNameFor(AppLocale.instance.language)
                                .trim()
                                .isNotEmpty)
                              product.categoryNameFor(
                                AppLocale.instance.language,
                              ),
                            if (product.sku.trim().isNotEmpty) product.sku,
                          ].join('  •  ');

                          return Material(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: ListTile(
                              key: Key('banner-product-option-${product.id}'),
                              selected: selected,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                              leading: AdminNetworkThumb(
                                imageUrl: product.imageUrl,
                                size: 42,
                                icon: AppIcons.package,
                              ),
                              title: Text(
                                product.nameFor(AppLocale.instance.language),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: subtitle.isEmpty
                                  ? null
                                  : Text(subtitle),
                              trailing: selected
                                  ? const Icon(AppIcons.checkmarkCircle02)
                                  : null,
                              onTap: () =>
                                  Navigator.of(context).pop(product.id),
                            ),
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(S.cancel),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
