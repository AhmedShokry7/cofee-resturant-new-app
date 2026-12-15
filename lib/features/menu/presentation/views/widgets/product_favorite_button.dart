import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

class ProductFavoriteButton extends StatelessWidget {
  const ProductFavoriteButton({
    super.key,
    required this.product,
    this.size = AppDimensions.addToCartButtonCard,
    this.placeholder = false,
  });

  final ProductModel product;
  final double size;

  /// Renders the same visual footprint without watching favorites or
  /// registering a mutation callback. Used only by loading skeletons.
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    if (placeholder) {
      return SizedBox.square(
        dimension: AppSizes.px48,
        child: Center(
          child: _FavoriteVisual(
            size: size,
            icon: AppIcons.favourite,
            color: AppColor.greyColor,
          ),
        ),
      );
    }
    final isFavorite = context.watch<FavoritesCubit>().state.ids.contains(
      product.id,
    );

    final label = isFavorite ? S.removeFromFavorites : S.addToFavorites;
    return Semantics(
      button: true,
      selected: isFavorite,
      label: label,
      child: Tooltip(
        message: label,
        child: SizedBox.square(
          dimension: AppSizes.px48,
          child: Material(
            color: AppColor.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.read<FavoritesCubit>().toggle(product.id),
              child: Center(
                // The 36 px surface is the same diameter as the cart circle;
                // its independent 48 px hit target keeps it easy to tap.
                child: _FavoriteVisual(
                  size: size,
                  icon: isFavorite
                      ? AppIcons.favouriteFilled
                      : AppIcons.favourite,
                  color: isFavorite ? AppColor.errorColor : AppColor.greyColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteVisual extends StatelessWidget {
  const _FavoriteVisual({
    required this.size,
    required this.icon,
    required this.color,
  });

  final double size;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColor.whiteColor.withValues(alpha: 0.9),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: AnimatedSwitcher(
        duration: reducedMotion ? Duration.zero : MotionTokens.stateChange,
        switchInCurve: MotionTokens.overshootCurve,
        switchOutCurve: MotionTokens.easeInCurve,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: Icon(icon, key: ValueKey(icon), size: size * 0.55, color: color),
      ),
    );
  }
}
