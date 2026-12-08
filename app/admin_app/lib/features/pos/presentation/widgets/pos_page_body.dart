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
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

/// The point-of-sale workspace: the menu on one side and the live basket on
/// the other, or a floating basket that opens in a sheet on narrow screens.
class PosPageBody extends StatelessWidget {
  const PosPageBody({
    super.key,
    required this.state,
    required this.searchController,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onClearFilters,
    required this.onRefresh,
    required this.onBranchChanged,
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
    required this.onPaymentModeChanged,
    required this.onSplitCashChanged,
    required this.onSplitCardChanged,
    required this.onCheckout,
    required this.onOpenCart,
    required this.onShiftPressed,
    this.onCashReceivedChanged,
    this.onHoldOrder,
    this.onResumeHeldOrder,
    this.onDiscardHeldOrder,
    this.inlineError,
    this.checkoutError,
  });

  final PosState state;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onCategoryChanged;
  final VoidCallback onClearFilters;
  final VoidCallback onRefresh;
  final ValueChanged<String> onBranchChanged;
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
  final ValueChanged<PosPaymentMode> onPaymentModeChanged;
  final ValueChanged<double> onSplitCashChanged;
  final ValueChanged<double> onSplitCardChanged;
  final VoidCallback onCheckout;
  final VoidCallback onOpenCart;
  final VoidCallback onShiftPressed;
  final ValueChanged<double>? onCashReceivedChanged;
  final VoidCallback? onHoldOrder;
  final ValueChanged<String>? onResumeHeldOrder;
  final ValueChanged<String>? onDiscardHeldOrder;
  final String? inlineError;

  /// The reason the last checkout attempt was rejected.
  final String? checkoutError;

  /// Keep the basket beside the menu on tablets and desktops. The former
  /// 960px cutoff sent portrait tablets into the phone-style bottom sheet even
  /// though there was enough room for a compact two-column workspace.
  // Tablet portrait keeps the catalog roomy with a floating basket bar;
  // landscape tablets and desktops show the catalog and basket side by side.
  static const double _wideBreakpoint = 900;

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= _wideBreakpoint;
          final showBar = !wide && (!state.isCartEmpty || state.hasHeldOrders);
          final bottomInset = showBar ? 70.0 : 0.0;
          // A tablet's basket needs enough room for customer, table and note
          // controls to sit together; desktop keeps the catalog roomier.
          final cartWidth = constraints.maxWidth >= 1700
              ? (constraints.maxWidth * .34).clamp(560.0, 620.0).toDouble()
              : constraints.maxWidth >= 900 && constraints.maxWidth < 1100
              ? 500.0
              : (constraints.maxWidth * .34).clamp(320.0, 440.0).toDouble();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminPageHeader(
                title: S.pos,
                subtitle: S.posSubtitle,
                actions: [
                  _ShiftButton(state: state, onPressed: onShiftPressed),
                  _BranchPicker(state: state, onChanged: onBranchChanged),
                  AdminToolbarButton(
                    label: S.refresh,
                    icon: AppIcons.refresh,
                    busy: state.isRefreshing,
                    onPressed: onRefresh,
                  ),
                ],
              ),
              if (inlineError != null)
                AdminInlineError(message: inlineError!, onRetry: onRefresh),
              const SizedBox(height: AppSizes.px14),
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
                              child: _CartBar(state: state, onOpen: onOpenCart),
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
                    // On phones, two compact cards use the screen better than
                    // a single stretched tile. Keep one column only when the
                    // actual menu area is too narrow for readable controls.
                    final columns = constraints.maxWidth >= 1080
                        ? 4
                        : constraints.maxWidth >= 540
                        ? 3
                        : constraints.maxWidth >= 340
                        ? 2
                        : 1;
                    final cardHeight = constraints.maxWidth < 440
                        ? 236.0
                        : constraints.maxWidth < 700
                        ? 250.0
                        : 264.0;
                    return GridView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(bottom: bottomInset),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: cardHeight,
                        crossAxisSpacing: AppSizes.px12,
                        mainAxisSpacing: AppSizes.px12,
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
      onPaymentModeChanged: onPaymentModeChanged,
      onSplitCashChanged: onSplitCashChanged,
      onSplitCardChanged: onSplitCardChanged,
      onCashReceivedChanged: onCashReceivedChanged,
      onHoldOrder: onHoldOrder,
      onResumeHeldOrder: onResumeHeldOrder,
      onDiscardHeldOrder: onDiscardHeldOrder,
      onCheckout: onCheckout,
      checkoutError: checkoutError,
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
    return PopupMenuButton<String>(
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
                          size: AppSizes.px15,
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
      child: AdminToolbarSurface(
        label: branch.nameFor(AppLocale.instance.language),
        icon: AppIcons.store01,
        active: true,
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
      return AdminToolbarButton(
        key: const Key('pos-shift-button'),
        label: state.shiftKnown ? S.posShiftOpenAction : S.posShift,
        icon: AppIcons.cashier,
        busy: state.isLoadingShift,
        onPressed: onPressed,
      );
    }

    final accent = adminFlagForeground(theme, AppColor.adminAccent);
    final muted = adminMutedColor(theme);
    final metaStyle = TextStyle(
      color: muted,
      fontSize: AppFontSizes.size8_5,
      fontWeight: AppFontWeights.semiBold,
      height: AppTextHeights.line1_4,
    );

    return Material(
      key: const Key('pos-shift-button'),
      color: AppColor.transparent,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          constraints: const BoxConstraints(maxWidth: AppSizes.px240),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: adminFlagBackground(
              theme,
              AppColor.adminAccent,
              AppColor.adminAccentSurface,
            ),
            border: Border.all(
              color: AppColor.adminAccent.withValues(alpha: .45),
            ),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(AppIcons.cashier, size: AppSizes.px17, color: accent),
              const SizedBox(width: AppSizes.px8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.posShiftActive,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: accent,
                        fontSize: AppFontSizes.size10_5,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_4,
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
                            style: metaStyle,
                          ),
                        ),
                        const SizedBox(width: AppSizes.px4),
                        CurrencyIcon(size: AppSizes.px10, color: muted),
                        Flexible(
                          child: Text(
                            ' • ${S.posShiftSince(posClock(shift.openedAt))}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle,
                          ),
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
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({required this.state, required this.onOpen});

  final PosState state;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.cartSummary;
    return Material(
      color: AppColor.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        key: const Key('pos-cart-bar'),
        onTap: state.isPlacingOrder ? null : onOpen,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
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
                width: AppSizes.px38,
                height: AppSizes.px38,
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
                  size: AppSizes.px18,
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                ),
              ),
              const SizedBox(width: AppSizes.px10),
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
                        color: adminHeadingColor(theme),
                        fontSize: AppFontSizes.size11,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_4,
                      ),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            posAmount(summary.total),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: adminMutedColor(theme),
                              fontSize: AppFontSizes.size10,
                              fontWeight: AppFontWeights.semiBold,
                              height: AppTextHeights.line1_4,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSizes.px4),
                        const CurrencyIcon(size: AppSizes.px12),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSizes.px8),
              FilledButton(
                onPressed: state.isPlacingOrder ? null : onOpen,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                child: Text(
                  S.posViewCart,
                  style: const TextStyle(
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.semiBold,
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
