import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/presentation/manager/product_details/product_details_cubit.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_details_body.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_details_bottom_bar.dart';
import 'package:new_coffee/shared/utils/direction_aware_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class ProductDetailsPage extends StatefulWidget {
  const ProductDetailsPage({super.key, required this.product, this.heroTag});

  static const routeName = "productDetailsRoute";

  /// Marks the header's fading background so its opacity can be verified.
  static const headerBackgroundKey = Key('productDetailsHeaderBackground');

  final ProductModel product;
  final Object? heroTag;

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  /// One controller drives both the content scroll and the app bar, so the
  /// product name appears exactly when the hero starts sliding under it.
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (_scrollController.hasClients) {
      _scrollOffset.value = _scrollController.offset;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProductDetailsCubit(
        repository: context.read<CatalogRepository>(),
        productId: widget.product.id,
        branchId: context.read<BranchCubit>().state.selected?.id,
        initialProduct: widget.product,
      ),
      child: Builder(
        builder: (context) => BlocListener<BranchCubit, BranchState>(
          listenWhen: (previous, current) =>
              previous.selected?.id != current.selected?.id,
          listener: (context, state) =>
              context.read<ProductDetailsCubit>().setBranch(state.selected?.id),
          child: Scaffold(
            // The hero runs edge to edge behind the header, which is the whole
            // point of the collapsing layout: the picture is the backdrop and
            // the controls float over it instead of a solid bar cropping it.
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: AppColor.transparent,
              elevation: AppElevation.flat,
              scrolledUnderElevation: 0,
              centerTitle: true,
              automaticallyImplyLeading: false,
              // Opaque layer that fades in beneath the controls so the sheet
              // scrolling up under the bar is fully hidden once it appears.
              flexibleSpace: _FadingBarBackground(scrollOffset: _scrollOffset),
              // Same edge gap for both controls, so back and favourite sit the
              // same distance from their screen edges (RTL-aware).
              leadingWidth: 64,
              leading: Padding(
                padding: EdgeInsetsDirectional.only(start: AppSpacing.lg),
                child: _HeaderIconButton(
                  icon: DirectionAwareIcons.back(context),
                  tooltip: S.back,
                  onPressed: () => Navigator.maybePop(context),
                ),
              ),
              actionsPadding: EdgeInsetsDirectional.only(end: AppSpacing.lg),
              // Stays empty over the picture; the product name fades in once
              // the details sheet has scrolled up beneath the header.
              title: _FadingTitle(scrollOffset: _scrollOffset),
              actions: [
                BlocBuilder<FavoritesCubit, FavoritesState>(
                  builder: (context, favState) {
                    final isFavorite = favState.ids.contains(widget.product.id);
                    return _HeaderIconButton(
                      diameter: AppSizes.px40,
                      iconSize: AppSizes.px20,
                      // Active: the heart itself is coloured — a filled red
                      // heart (hugeicons ships no filled heart, hence the
                      // Material icon) on the same glassy circle as inactive.
                      icon: isFavorite
                          ? AppIcons.favouriteFilled
                          : AppIcons.favourite,
                      color: isFavorite
                          ? context.customerError
                          : context.customerOnSurfaceVariant,
                      backgroundColor: null,
                      onPressed: () => context.read<FavoritesCubit>().toggle(
                        widget.product.id,
                      ),
                    );
                  },
                ),
              ],
            ),
            // Keep the product hero as the first body pixel so it reaches the
            // top edge behind the transparent app bar without a blank section
            // inserted above the image.
            body: ProductDetailsBody(
              controller: _scrollController,
              heroTag: widget.heroTag,
            ),
            bottomNavigationBar: const ProductDetailsBottomBar(),
          ),
        ),
      ),
    );
  }
}

/// Route payload used by Modern product cards to carry the tapped card's
/// unique Hero identity into the full-bleed product image.
class ProductDetailsArgs {
  const ProductDetailsArgs({required this.product, required this.heroTag});

  final ProductModel product;
  final Object heroTag;
}

/// Opaque header surface that fades in as the hero is scrolled away.
///
/// It fills the whole app bar (status bar included) and sits behind the back,
/// title and favourite controls, so once visible nothing scrolls through it.
class _FadingBarBackground extends StatelessWidget {
  const _FadingBarBackground({required this.scrollOffset});

  final ValueListenable<double> scrollOffset;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).brightness == Brightness.dark
        ? AppColor.darkSurface
        : AppColor.cardSurface;
    // Mirrors the hero height in [ProductDetailsBody]. Starts before the title
    // so the name always lands on a solid surface, never on the photo.
    final heroHeight = AppDimensions.productHeroHeight;
    final start = heroHeight * 0.3;
    final end = heroHeight * 0.6;

    return ValueListenableBuilder<double>(
      valueListenable: scrollOffset,
      builder: (context, offset, _) {
        final progress = ((offset - start) / (end - start)).clamp(0.0, 1.0);
        return SizedBox.expand(
          child: DecoratedBox(
            key: ProductDetailsPage.headerBackgroundKey,
            decoration: BoxDecoration(
              color: surface.withValues(alpha: progress),
              border: Border(
                bottom: BorderSide(
                  color: AppColor.borderColor.withValues(alpha: progress),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The product name shown in the header once the hero is covered.
///
/// Hidden while the picture is on screen and faded in as the rounded details
/// sheet climbs past the header, so the name never sits on top of the photo.
class _FadingTitle extends StatelessWidget {
  const _FadingTitle({required this.scrollOffset});

  final ValueListenable<double> scrollOffset;

  @override
  Widget build(BuildContext context) {
    // Mirrors the hero height in [ProductDetailsBody]; fade over the last
    // stretch of it so the title is fully readable by the time it shows.
    final heroHeight = AppDimensions.productHeroHeight;
    final start = heroHeight * 0.5;
    final end = heroHeight * 0.8;

    return BlocBuilder<ProductDetailsCubit, ProductDetailsState>(
      builder: (context, state) {
        return ValueListenableBuilder<double>(
          valueListenable: scrollOffset,
          builder: (context, offset, child) {
            final progress = ((offset - start) / (end - start)).clamp(0.0, 1.0);
            return Opacity(opacity: progress, child: child);
          },
          child: Text(
            state.product?.name ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppFonts.semiBold16(context),
          ),
        );
      },
    );
  }
}

/// Circular, translucent control that floats over the hero image.
///
/// The back and favorite buttons share it so the header reads as one glassy
/// overlay on the picture rather than a solid bar sitting on top of it. It is
/// intentionally a round surface wrapping an [IconButton], keeping the same
/// favourite semantics (icon + colour) the rest of the app relies on.
class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onPressed,
    this.diameter = AppSizes.px40,
    this.iconSize = AppSizes.px20,
    this.color,
    this.backgroundColor,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final double diameter;
  final double iconSize;

  /// Null falls back to the current mode's primary text colour, so the header
  /// buttons follow the dark-mode toggle instead of a frozen constant.
  final Color? color;

  /// Null keeps the glassy white circle the header overlay is made of. The
  /// favourite button hands it a solid red when active, so the whole button
  /// carries the colour rather than the heart alone.
  final Color? backgroundColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: SizedBox.square(
        dimension: AppSizes.px40,
        child: Material(
          color: AppColor.transparent,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Center(
              child: Material(
                color:
                    backgroundColor ??
                    AppColor.whiteColor.withValues(
                      alpha: AppOpacity.glassControl,
                    ),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                elevation: AppElevation.raised,
                shadowColor: AppColor.shadowStrong,
                child: SizedBox.square(
                  dimension: diameter,
                  child: Center(
                    child: Tooltip(
                      message: tooltip ?? '',
                      child: Icon(
                        icon,
                        size: iconSize,
                        // The control keeps a near-white glass circle over the
                        // hero in both themes, so its fallback glyph must stay
                        // dark in both themes as well.
                        color: color ?? AppColor.blackDefault,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
