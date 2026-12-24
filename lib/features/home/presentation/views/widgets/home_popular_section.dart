import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_products_carousel.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';
import 'package:new_coffee/shared/widgets/loading/skeleton_placeholders.dart';

/// Products ranked by completed sales across all branches and sales channels.
class HomePopularSection extends StatelessWidget {
  const HomePopularSection({
    super.key,
    this.title,
    this.maxItems = 10,
    this.showPrice = true,
    this.showViewMore = true,
    this.titleStyle,
  });

  final String? title;
  final int maxItems;
  final bool showPrice;
  final bool showViewMore;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeCubit>().state;
    final loading = state.popular.isEmpty && !state.isPopularResolved;
    final products = loading ? SkeletonPlaceholders.products(4) : state.popular;
    if (products.isEmpty) {
      // Ranked sections are legitimately empty until there are sales; hide the
      // header rather than showing an empty carousel.
      return const SizedBox.shrink();
    }
    return AppSkeletonizer(
      enabled: loading,
      child: HomeProductsCarousel(
        title: title?.trim().isNotEmpty == true ? title!.trim() : S.popular,
        products: products,
        isPlaceholder: loading,
        maxItems: maxItems,
        showPrice: showPrice,
        showViewMore: showViewMore,
        titleStyle: titleStyle,
      ),
    );
  }
}
