import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/pos/domain/entities/pos_catalog.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

class PosMenuToolbar extends StatelessWidget {
  const PosMenuToolbar({
    super.key,
    required this.branchPicker,
    required this.shiftStatus,
    required this.onRefresh,
    required this.isRefreshing,
    required this.searchController,
    required this.onSearchChanged,
    required this.categories,
    required this.categoryId,
    required this.onCategoryChanged,
    required this.totalProducts,
  });

  final Widget branchPicker;
  final Widget shiftStatus;
  final VoidCallback onRefresh;
  final bool isRefreshing;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<PosCategory> categories;
  final String? categoryId;
  final ValueChanged<String?> onCategoryChanged;
  final int totalProducts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final inlineSearch =
            constraints.maxWidth >= AppDimensions.posToolbarInlineSearch;
        final search = _PosSearchField(
          controller: searchController,
          onChanged: onSearchChanged,
        );
        final actions = <Widget>[
          branchPicker,
          shiftStatus,
          _RefreshAction(busy: isRefreshing, onPressed: onRefresh),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (inlineSearch)
              Row(
                children: [
                  actions.first,
                  const SizedBox(width: AppSpacing.sm),
                  actions[1],
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: search),
                  const SizedBox(width: AppSpacing.sm),
                  actions.last,
                ],
              )
            else ...[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [...actions],
              ),
              const SizedBox(height: AppSpacing.sm),
              search,
            ],
            if (categories.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _CategoryRail(
                categories: categories,
                categoryId: categoryId,
                totalProducts: totalProducts,
                onCategoryChanged: onCategoryChanged,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PosSearchField extends StatelessWidget {
  const _PosSearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = adminBodyColor(theme);
    final muted = adminMutedColor(theme);
    final border = adminControlBorderColor(theme);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => SizedBox(
        height: AppDimensions.posToolbarControlHeight,
        child: TextField(
          key: const Key('pos-product-search'),
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: TextStyle(
            color: foreground,
            fontSize: AppFontSizes.size12,
            height: AppTextHeights.line1_4,
          ),
          decoration: InputDecoration(
            hintText: S.posSearchHint,
            hintStyle: TextStyle(color: muted, fontSize: AppFontSizes.size11),
            prefixIcon: AppIcon(AppIcons.search01, size: 18, color: muted),
            prefixIconConstraints: const BoxConstraints(
              minWidth: AppSizes.px48,
              minHeight: AppSizes.px48,
            ),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: S.clearSearch,
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                    icon: AppIcon(AppIcons.cancel01, size: 16, color: muted),
                  ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: AppSizes.px48,
              minHeight: AppSizes.px48,
            ),
            isDense: true,
            filled: true,
            fillColor: theme.colorScheme.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide(color: border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: const BorderSide(color: AppColor.adminAccent),
            ),
          ),
        ),
      ),
    );
  }
}

class _RefreshAction extends StatelessWidget {
  const _RefreshAction({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = adminMutedColor(theme);
    return Tooltip(
      message: S.refresh,
      child: SizedBox.square(
        dimension: AppDimensions.posToolbarControlHeight,
        child: OutlinedButton(
          onPressed: busy ? null : onPressed,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            side: BorderSide(color: adminControlBorderColor(theme)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
          child: busy
              ? SizedBox.square(
                  dimension: AppSizes.px18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: adminFlagForeground(theme, AppColor.adminAccent),
                  ),
                )
              : AppIcon(AppIcons.refresh, size: 18, color: muted),
        ),
      ),
    );
  }
}

class _CategoryRail extends StatefulWidget {
  const _CategoryRail({
    required this.categories,
    required this.categoryId,
    required this.totalProducts,
    required this.onCategoryChanged,
  });

  final List<PosCategory> categories;
  final String? categoryId;
  final int totalProducts;
  final ValueChanged<String?> onCategoryChanged;

  @override
  State<_CategoryRail> createState() => _CategoryRailState();
}

class _CategoryRailState extends State<_CategoryRail> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0 || event.scrollDelta.dx != 0 || !_controller.hasClients) {
      return;
    }
    final position = _controller.position;
    final target = (position.pixels + dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) _controller.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final language = AppLocale.instance.language;
    return SizedBox(
      height: AppDimensions.posCategoryRailHeight,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          scrollbars: false,
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
          },
        ),
        child: Listener(
          onPointerSignal: _handlePointerSignal,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            primary: false,
            itemCount: widget.categories.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _CategoryButton(
                  label: S.posAllCategories,
                  count: widget.totalProducts,
                  selected: widget.categoryId == null,
                  onTap: () => widget.onCategoryChanged(null),
                );
              }
              final category = widget.categories[index - 1];
              return _CategoryButton(
                label: category.nameFor(language),
                count: category.productCount,
                selected: category.id == widget.categoryId,
                onTap: () => widget.onCategoryChanged(category.id),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? adminFlagForeground(theme, AppColor.adminAccent)
        : adminBodyColor(theme);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, ${S.productsCount(count)}',
      child: Material(
        color: selected
            ? adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              )
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppDimensions.posCategoryRailHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? AppColor.adminAccent.withValues(alpha: .45)
                    : adminCardBorderColor(theme),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: AppFontSizes.size11,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const SizedBox(width: AppSizes.px8),
                Text(
                  localizeDigits('$count'),
                  style: TextStyle(
                    color: selected ? foreground : adminMutedColor(theme),
                    fontSize: AppFontSizes.size9_5,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
