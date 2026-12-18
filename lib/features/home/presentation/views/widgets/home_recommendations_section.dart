import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_products_carousel.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/weather/presentation/manager/weather/weather_cubit.dart';

class HomeRecommendationsSection extends StatelessWidget {
  const HomeRecommendationsSection({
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
    return BlocBuilder<WeatherCubit, WeatherState>(
      builder: (context, weatherState) {
        final home = context.watch<HomeCubit>().state;
        final favoriteIds = context.select((FavoritesCubit c) => c.state.ids);

        // Only offer the seasonal subtitle once the pool has actually loaded,
        // otherwise the heading promises picks that are not there yet.
        final weather = weatherState is WeatherLoaded
            ? weatherState.weather
            : null;
        final hasWeather =
            weather != null && home.recommendationPool.isNotEmpty;
        final hasPurchaseHistory = home.purchaseCategoryCounts.isNotEmpty;
        final pending =
            home.recommendationPool.isEmpty &&
            (!home.isProductsResolved ||
                home.degradedSections.contains('products')) &&
            home.cachedPresentationProducts.isNotEmpty;
        final products = pending
            ? [
                for (final product in home.cachedPresentationProducts)
                  product.toCardModel(),
              ]
            : home.recommendations(
                weather: weather,
                favoriteIds: favoriteIds,
                purchaseCategoryCounts: home.purchaseCategoryCounts,
              );

        return HomeProductsCarousel(
          title: title?.trim().isNotEmpty == true
              ? title!.trim()
              : S.recommendations,
          subtitle: hasPurchaseHistory && hasWeather
              ? S.purchaseAndWeatherPicks
              : hasPurchaseHistory
              ? S.purchaseBasedPicks
              : !hasWeather
              ? null
              : weather.isHot
              ? S.hotDayPicks
              : S.coldDayPicks,
          products: products,
          pricePending: pending,
          maxItems: maxItems,
          showPrice: showPrice,
          showViewMore: showViewMore,
          titleStyle: titleStyle,
        );
      },
    );
  }
}
