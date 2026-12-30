import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/pos/domain/entities/pos_catalog.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_cart_panel.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_format.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_menu_toolbar.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_product_card.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

/// The point-of-sale workspace: the menu on one side and the live basket on
/// the other, or a floating basket on tablet and phone canvases.
class PosPageBody extends StatelessWidget {
  const PosPageBody({
    super.key,
    required this.state,
    required this.searchController,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onClearFilters,
    required this.onRefresh,
    required this.onAddProduct,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemoveLine,
    required this.onClearCart,
    required this.onChooseCustomer,
    required this.onClearCustomer,
    required this.onChooseTable,
    required this.onClearTable,
    required this.onRefreshTables,
    required this.onNoteChanged,
    required this.onCheckout,
    required this.onOpenCart,
    this.onHoldOrder,
    this.onResumeHeldOrder,
    this.onDiscardHeldOrder,
    this.inlineError,
  });

  final PosState state;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onCategoryChanged;
  final VoidCallback onClearFilters;
  final VoidCallback onRefresh;
  final ValueChanged<PosProduct> onAddProduct;
  final ValueChanged<String> onIncrement;
  final ValueChanged<String> onDecrement;
  final ValueChanged<String> onRemoveLine;
  final VoidCallback onClearCart;
  final VoidCallback onChooseCustomer;
  final VoidCallback onClearCustomer;
  final VoidCallback onChooseTable;
  final VoidCallback onClearTable;
  final VoidCallback onRefreshTables;
  final ValueChanged<String> onNoteChanged;
  final VoidCallback onCheckout;
  final VoidCallback onOpenCart;
  final VoidCallback? onHoldOrder;
  final ValueChanged<String>? onResumeHeldOrder;
  final ValueChanged<String>? onDiscardHeldOrder;
  final String? inlineError;

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      fillAvailableWidth: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              constraints.maxWidth >= AppDimensions.posDesktopSplitWidth;
          final showBar = !wide && (!state.isCartEmpty || state.hasHeldOrders);
          final bottomInset = showBar
              ? AppDimensions.posCartBarHeight + AppSpacing.xl
              : 0.0;
          final cartWidth =
              (constraints.maxWidth * AppDimensions.posCartPanelWidthFactor)
                  .clamp(
                    AppDimensions.posCartPanelMinWidth,
                    AppDimensions.posCartPanelMaxWidth,
                  )
                  .toDouble();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (inlineError != null)
                AdminInlineError(message: inlineError!, onRetry: onRefresh),
              Expanded(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _buildMenu(bottomInset: 0)),
                          const SizedBox(width: AppSizes.px16),
                          SizedBox(width: cartWidth, child: _buildCart()),
                        ],
                      )
                    : Stack(
                        children: [
                          Positioned.fill(
                            child: _buildMenu(bottomInset: bottomInset),
                          ),
                          if (showBar)
                            PositionedDirectional(
                              start: 0,
                              end: 0,
                              bottom: 0,
                              child: _CartBar(
                                state: state,
                                onOpen: onOpenCart,
                                onCheckout: onCheckout,
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMenu({required double bottomInset}) {
    final visible = state.visibleProducts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PosMenuToolbar(
          onRefresh: onRefresh,
          isRefreshing: state.isRefreshing,
          searchController: searchController,
          onSearchChanged: onSearchChanged,
          categories: state.categories,
          categoryId: state.categoryId,
          onCategoryChanged: onCategoryChanged,
          totalProducts: state.products.length,
        ),
        const SizedBox(height: AppSizes.px12),
        Expanded(
          child: visible.isEmpty
              ? Padding(
                  padding: EdgeInsets.only(bottom: bottomInset),
                  child: AdminEmptyState(
                    icon: state.hasProducts
                        ? AppIcons.search01
                        : AppIcons.coffee01,
                    message: state.hasProducts
                        ? S.posNoMatches
                        : S.posNoMenuTitle,
                    hint: state.hasProducts
                        ? S.posNoMatchesHint
                        : S.posNoMenuHint,
                    action: state.hasProducts && state.hasActiveFilters
                        ? TextButton(
                            onPressed: onClearFilters,
                            child: Text(S.clearFilters),
                          )
                        : null,
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columns =
                        ((constraints.maxWidth + AppSpacing.sm) /
                                (AppDimensions.posProductCardPreferredWidth +
                                    AppSpacing.sm))
                            .floor()
                            .clamp(1, 6);
                    final cardWidth =
                        (constraints.maxWidth - (columns - 1) * AppSpacing.sm) /
                        columns;
                    final cardHeight =
                        (cardWidth / AppDimensions.posProductCardAspectRatio)
                            .clamp(
                              AppDimensions.posProductCardMinHeight,
                              AppDimensions.posProductCardMaxHeight,
                            )
                            .toDouble();
                    return GridView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(bottom: bottomInset),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: cardHeight,
                        crossAxisSpacing: AppSpacing.sm,
                        mainAxisSpacing: AppSpacing.sm,
                      ),
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final product = visible[index];
                        return PosProductCard(
                          product: product,
                          inCart: state.quantityOf(product.id),
                          remaining: state.remainingFor(product),
                          onTap: () => onAddProduct(product),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCart() {
    return PosCartPanel(
      state: state,
      onIncrement: onIncrement,
      onDecrement: onDecrement,
      onRemove: onRemoveLine,
      onClear: onClearCart,
      onChooseCustomer: onChooseCustomer,
      onClearCustomer: onClearCustomer,
      onChooseTable: onChooseTable,
      onClearTable: onClearTable,
      onRefreshTables: onRefreshTables,
      onNoteChanged: onNoteChanged,
      onHoldOrder: onHoldOrder,
      onResumeHeldOrder: onResumeHeldOrder,
      onDiscardHeldOrder: onDiscardHeldOrder,
      onCheckout: onCheckout,
    );
  }
}

/// Branch and shift controls rendered by the POS-specific app bar.
class PosAppBarControls extends StatelessWidget {
  const PosAppBarControls({
    super.key,
    required this.state,
    required this.onBranchChanged,
    required this.onShiftPressed,
  });

  final PosState state;
  final ValueChanged<String> onBranchChanged;
  final VoidCallback onShiftPressed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            constraints.maxWidth <
            AppDimensions.posToolbarBranchMaxWidth +
                AppDimensions.posToolbarShiftMaxWidth +
                AppSpacing.sm;
        final branchPicker = _BranchPicker(
          state: state,
          onChanged: onBranchChanged,
        );
        final shiftStatus = _ShiftButton(
          state: state,
          onPressed: onShiftPressed,
        );

        if (narrow) {
          return Row(
            children: [
              Expanded(child: branchPicker),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: shiftStatus),
            ],
          );
        }

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            branchPicker,
            const SizedBox(width: AppSpacing.sm),
            shiftStatus,
          ],
        );
      },
    );
  }
}

class _BranchPicker extends StatelessWidget {
  const _BranchPicker({required this.state, required this.onChanged});

  final PosState state;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final branch = state.selectedBranch;
    if (branch == null) return const SizedBox.shrink();
    return SizedBox(
      height: AppDimensions.posToolbarControlHeight,
      child: PopupMenuButton<String>(
        tooltip: S.branches,
        position: PopupMenuPosition.under,
        onSelected: onChanged,
        itemBuilder: (context) => [
          for (final option in state.branches)
            PopupMenuItem<String>(
              value: option.id,
              child: Row(
                children: [
                  SizedBox(
                    width: AppSizes.px18,
                    child: option.id == branch.id
                        ? const AppIcon(
                            AppIcons.tick01,
                            size: 15,
                            color: AppColor.adminAccent,
                          )
                        : null,
                  ),
                  const SizedBox(width: AppSizes.px6),
                  Flexible(
                    child: Text(
                      option.nameFor(AppLocale.instance.language),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminBodyColor(Theme.of(context)),
                        fontSize: AppFontSizes.size12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppDimensions.posToolbarBranchMaxWidth,
          ),
          child: AdminToolbarSurface(
            label: branch.nameFor(AppLocale.instance.language),
            icon: AppIcons.store01,
            active: true,
          ),
        ),
      ),
    );
  }
}

class _ShiftButton extends StatelessWidget {
  const _ShiftButton({required this.state, required this.onPressed});

  final PosState state;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shift = state.shift;
    if (shift == null) {
      return SizedBox(
        height: AppDimensions.posToolbarControlHeight,
        child: AdminToolbarButton(
          key: const Key('pos-shift-button'),
          label: state.shiftKnown ? S.posShiftOpenAction : S.posShift,
          icon: AppIcons.cashier,
          busy: state.isLoadingShift,
          onPressed: onPressed,
        ),
      );
    }

    final accent = adminFlagForeground(theme, AppColor.adminAccent);
    final muted = adminMutedColor(theme);
    return Tooltip(
      message:
          '${S.posShiftActive} · ${S.posShiftSince(posClock(shift.openedAt))}',
      child: Material(
        key: const Key('pos-shift-button'),
        color: adminFlagBackground(
          theme,
          AppColor.adminAccent,
          AppColor.adminAccentSurface,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppDimensions.posToolbarControlHeight,
              maxWidth: AppDimensions.posToolbarShiftMaxWidth,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              border: Border.all(
                color: AppColor.adminAccent.withValues(alpha: .45),
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(AppIcons.cashier, size: 17, color: accent),
                const SizedBox(width: AppSizes.px8),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        S.posShiftActive,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: accent,
                          fontSize: AppFontSizes.size10_5,
                          fontWeight: AppFontWeights.bold,
                          height: AppTextHeights.line1_2,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              posAmount(shift.expectedCash),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: AppFontSizes.size8_5,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSizes.px4),
                          CurrencyIcon(size: 10, color: muted),
                        ],
                      ),
                    ],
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

class _CartBar extends StatelessWidget {
  const _CartBar({
    required this.state,
    required this.onOpen,
    required this.onCheckout,
  });

  final PosState state;
  final VoidCallback onOpen;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.cartSummary;
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('pos-cart-bar'),
        constraints: const BoxConstraints(
          minHeight: AppDimensions.posCartBarHeight,
        ),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: adminCardBorderColor(theme)),
          boxShadow: adminIsDark(theme)
              ? const []
              : const [
                  BoxShadow(
                    color: AppColor.inkWashSoft,
                    blurRadius: 20,
                    offset: Offset(0, 6),
                  ),
                ],
        ),
        child: Row(
          children: [
            Container(
              width: AppSizes.px48,
              height: AppSizes.px48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: adminFlagBackground(
                  theme,
                  AppColor.adminAccent,
                  AppColor.adminAccentSurface,
                ),
                shape: BoxShape.circle,
              ),
              child: AppIcon(
                AppIcons.shoppingBag01,
                size: AppSizes.px20,
                color: adminFlagForeground(theme, AppColor.adminAccent),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    S.posCartCount(summary.quantity),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: AppFontSizes.size11_5,
                      fontWeight: AppFontWeights.semiBold,
                      height: AppTextHeights.line1_3,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          posAmount(summary.total),
                          key: const Key('pos-cart-bar-total'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: adminHeadingColor(theme),
                            fontSize: AppFontSizes.size16,
                            fontWeight: AppFontWeights.bold,
                            height: AppTextHeights.line1_2,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.px4),
                      CurrencyIcon(
                        size: AppSizes.px16,
                        color: adminFlagForeground(theme, AppColor.adminAccent),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: S.posViewCart,
              onPressed: state.isPlacingOrder ? null : onOpen,
              style: IconButton.styleFrom(
                fixedSize: const Size(AppSizes.px48, AppSizes.px48),
                padding: EdgeInsets.zero,
              ),
              icon: AppIcon(
                AppIcons.shoppingBag01,
                size: AppSizes.px20,
                color: adminFlagForeground(theme, AppColor.adminAccent),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            FilledButton(
              key: const Key('pos-cart-confirm-order'),
              onPressed: state.isCartEmpty || state.isPlacingOrder
                  ? null
                  : onCheckout,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppSizes.px48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              child: Text(
                S.posPlaceOrder,
                style: const TextStyle(
                  fontSize: AppFontSizes.size11_5,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
