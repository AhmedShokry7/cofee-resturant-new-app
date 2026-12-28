import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_scaffold.dart';
import 'package:new_coffee/features/categories/presentation/manager/categories/categories_cubit.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';

/// The screen the customer lands on: one tab of the app at a time, with the
/// bar that moves between them.
class MainPage extends StatelessWidget {
  const MainPage({super.key, this.initialTab});

  /// Optional shell tab selected by a notification destination.
  final int? initialTab;

  static const routeName = "mainRoute";

  static int? notificationTabIndex(Object? value) => switch (value) {
    'home' => 0,
    'categories' => 1,
    'cart' => 2,
    'favorites' => 3,
    'settings' => 4,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => MainCubit(
        initialTab: initialTab,
        // Resolve feature providers when the callback runs. Method tear-offs
        // would create unopened tabs and their branch listeners at shell entry.
        refreshCategories: () => context.read<CategoriesCubit>().load(),
        refreshHome: () => context.read<HomeCubit>().load(forceRefresh: true),
        refreshCart: () => context.read<CartCubit>().load(),
        refreshFavorites: () => context.read<FavoritesCubit>().load(),
        refreshSettings: () => context.read<CurrentUserCubit>().load(),
      ),
      child: const MainScaffold(),
    );
  }
}
