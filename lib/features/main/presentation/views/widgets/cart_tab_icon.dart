import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';

/// The cart tab carries the item count, so it rebuilds with the cart alone
/// rather than with every tab bar rebuild.
class CartTabIcon extends StatelessWidget {
  const CartTabIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final animation = CartAnimationScope.maybeOf(context);
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cartState) {
        final icon = Icon(AppIcons.cart);
        final target = animation == null
            ? icon
            : CartAnimationTarget(controller: animation, child: icon);
        return AnimatedCartBadge(count: cartState.count, child: target);
      },
    );
  }
}
