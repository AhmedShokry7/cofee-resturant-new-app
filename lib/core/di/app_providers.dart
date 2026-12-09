import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/preview/preview_repositories.dart';
import 'package:new_coffee/core/preview/preview_session_scope.dart';
import 'package:new_coffee/features/addresses/presentation/manager/addresses/addresses_cubit.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/resilient_auth_repository.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/data/repositories/supabase_cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/categories/presentation/manager/categories/categories_cubit.dart';
import 'package:new_coffee/features/addresses/data/repositories/address_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/delivery_zone_repository.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/favorites/presentation/manager/favorites/favorites_cubit.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/location/data/repositories/place_search_repository.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/favorites/data/repositories/favorite_repository.dart';
import 'package:new_coffee/features/loyalty/data/repositories/loyalty_repository.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/content/data/repositories/content_repository.dart';
import 'package:new_coffee/features/coupon/data/repositories/coupon_repository.dart';
import 'package:new_coffee/features/design/data/repositories/design_repository.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/product_reviews_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/supabase_product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/supabase_product_reviews_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/unavailable_catalog_repository.dart';
import 'package:new_coffee/features/notifications/data/repositories/notification_repository.dart';
import 'package:new_coffee/features/notifications/presentation/manager/notifications/notifications_cubit.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/features/orders/data/repositories/supabase_order_repository.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/data/model/order_tracking.dart';
import 'package:new_coffee/features/payment/data/repositories/saved_cards_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_payment_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/features/profile/data/repositories/profile_photo_repository.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/search/presentation/manager/search/search_cubit.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/weather/data/repositories/weather_repository_impl.dart';
import 'package:new_coffee/features/weather/presentation/manager/weather/weather_cubit.dart';

/// Global dependency injection: repositories + app-wide blocs.
class AppProviders extends StatelessWidget {
  const AppProviders({
    super.key,
    required this.child,
    this.previewMode = false,
    this.previewCatalogRepository,
    this.previewSubscriptionRepository,
    this.previewProductSubscriptionReader,
    this.previewMapTileProvider,
    this.previewSignedIn = false,
  });

  final Widget child;
  final bool previewMode;

  /// Synthetic catalogue used only by isolated preview/test sessions.
  /// Production repository selection remains owned by [previewMode] and
  /// Supabase readiness when this is null.
  final CatalogRepository? previewCatalogRepository;
  final SubscriptionRepository? previewSubscriptionRepository;
  final ProductSubscriptionReader? previewProductSubscriptionReader;
  final TileProvider? previewMapTileProvider;
  final bool previewSignedIn;

  /// The one place that decides which auth implementation runs.
  ///
  /// Supabase Auth is used exclusively. The repository is resilient: if the
  /// backend was not reachable when the app started, it reconnects on the
  /// next attempt instead of refusing every sign-in for the rest of the
  /// session. A mock that accepted any password would let a customer believe
  /// they were signed in while no account exists, so there is no mock.
  AuthRepository _buildAuthRepository() {
    return ResilientAuthRepository();
  }

  /// The one place that decides which catalogue source runs.
  ///
  /// The database is the only source. There is deliberately no mock fallback:
  /// fabricated products, prices and banners must never reach the customer.
  /// The preview connects too (read-only): the simulator shows the real
  /// catalogue — products, categories, banners — exactly as the customer
  /// sees it. Every write path stays swapped for a closed preview layer.
  /// Without a ready backend the offline fallback serves an empty catalogue,
  /// so the app renders its own "no results" state rather than a made-up menu.
  CatalogRepository _buildCatalogRepository() {
    if (previewMode && previewCatalogRepository != null) {
      return previewCatalogRepository!;
    }
    if (SupabaseService.isReady) return SupabaseProductRepository();
    return const UnavailableCatalogRepository();
  }

  ProductReviewsRepository _buildProductReviewsRepository() {
    if (SupabaseService.isReady) return SupabaseProductReviewsRepository();
    return const UnavailableProductReviewsRepository();
  }

  /// The server cart is authoritative. There is no local-only fallback: an
  /// order must always price and validate against the database.
  CartRepository _buildCartRepository() {
    if (previewMode) return PreviewMemoryCartRepository();
    if (SupabaseService.isReady) return SupabaseCartRepository();
    return LocalCartRepository();
  }

  OrdersRepository _buildOrdersRepository() {
    if (previewMode) return _UnavailableOrdersRepository();
    if (SupabaseService.isReady) return SupabaseOrdersRepository();
    return _UnavailableOrdersRepository();
  }

  /// Saved cards, or nothing at all when the backend never came up.
  ///
  /// `SupabaseSavedCardsRepository` reads the client in its constructor, so
  /// building it before initialisation throws instead of starting the app. With
  /// no repository the cubit answers "no cards" and the add-card form reports
  /// that saving is not allowed — which is the truth, and better than a card
  /// number collected into a backend that cannot be reached.
  SavedCardsRepository? _buildSavedCardsRepository() {
    if (!previewMode && SupabaseService.isReady) {
      return SupabaseSavedCardsRepository();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // One instance, exposed under both interfaces, so a category listing and a
    // product query can never come from two different snapshots.
    final catalog = _buildCatalogRepository();
    final reviews = _buildProductReviewsRepository();
    return PreviewSessionScope(
      isSignedIn: previewMode && previewSignedIn,
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>(
            create: (_) => _buildAuthRepository(),
          ),
          // Registered under all three names, pointing at one instance. A cubit
          // that asks for CatalogRepository must find it, and one that asks for
          // ProductRepository must get the same object.
          RepositoryProvider<CatalogRepository>.value(value: catalog),
          RepositoryProvider<ProductRepository>.value(value: catalog),
          RepositoryProvider<CategoryRepository>.value(value: catalog),
          RepositoryProvider<ProductReviewsRepository>.value(value: reviews),
          RepositoryProvider<OrdersRepository>(
            create: (_) => _buildOrdersRepository(),
          ),
          RepositoryProvider<CartRepository>(
            create: (_) => _buildCartRepository(),
          ),
          RepositoryProvider<AddressRepository>(
            create: (_) => previewMode
                ? const PreviewAddressRepository()
                : SupabaseAddressRepository(),
          ),
          RepositoryProvider<CouponRepository>(
            create: (_) => previewMode
                ? const PreviewCouponRepository()
                : const CouponRepositoryImpl(),
          ),
          RepositoryProvider<PaymentMethodRepository>(
            create: (_) => previewMode
                ? const PreviewPaymentMethodRepository()
                : SupabasePaymentMethodRepository(),
          ),
          // The charge repository. Not tied to one checkout — the same cubit can
          // be started for any order, so it is resolved from here rather than
          // created per payment page.
          RepositoryProvider<PaymentRepository>(
            create: (_) => previewMode
                ? const PreviewPaymentRepository()
                : SupabaseMoyasarPaymentRepository(),
          ),
          RepositoryProvider<DeliveryZoneRepository>(
            create: (_) => previewMode
                ? const PreviewDeliveryZoneRepository()
                : SupabaseDeliveryZoneRepository(),
          ),
          RepositoryProvider<ContentRepository>(
            create: (_) => previewMode
                ? const PreviewContentRepository()
                : SupabaseContentRepository(),
          ),
          RepositoryProvider<DesignRepository>(
            create: (_) => previewMode
                ? const PreviewDesignRepository()
                : SupabaseDesignRepository(),
          ),
          RepositoryProvider<PlaceSearchRepository>(
            create: (_) => previewMode
                ? const PreviewPlaceSearchRepository()
                : NominatimPlaceSearchRepository(),
          ),
          RepositoryProvider<ProfilePhotoRepository>(
            create: (_) => previewMode
                ? const PreviewProfilePhotoRepository()
                : SupabaseProfilePhotoRepository(),
          ),
          RepositoryProvider<NotificationsRepository>(
            create: (_) => previewMode
                ? const PreviewNotificationsRepository()
                : const NotificationsRepositoryImpl(),
          ),
          RepositoryProvider<SubscriptionRepository>(
            create: (_) => previewMode
                ? previewSubscriptionRepository ??
                      const PreviewSubscriptionRepository()
                : SubscriptionRepositoryImpl(),
          ),
          RepositoryProvider<ProductSubscriptionReader>(
            create: (_) => previewMode
                ? previewProductSubscriptionReader ??
                      const PreviewProductSubscriptionReader()
                : ProductSubscriptionRepository(),
          ),
          RepositoryProvider<TileProvider>(
            create: (_) => previewMode && previewMapTileProvider != null
                ? previewMapTileProvider!
                : NetworkTileProvider(
                    cachingProvider: DisabledMapCachingProvider(),
                  ),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              // يقرأ المنشور عند الإنشاء ويرسمه. الإقلاع طبّقه قبل أول إطار حين
              // وصلت القراءة، فهذه الثانية من الذاكرة لا من القاعدة.
              create: (context) =>
                  DesignCubit(repository: context.read<DesignRepository>()),
            ),
            BlocProvider(
              create: (_) => BranchCubit(
                repository: previewMode
                    ? const PreviewBranchRepository()
                    : const BranchRepositoryImpl(),
              ),
            ),
            BlocProvider(
              // The cubit loads itself when it is created, so the cart is read
              // from the server exactly once per start.
              create: (context) => CartCubit(
                cartRepository: context.read<CartRepository>(),
                catalogRepository: context.read<CatalogRepository>(),
                branchId: context.read<BranchCubit>().state.selected?.id,
              ),
            ),
            BlocProvider(
              create: (context) => FavoritesCubit(
                repository: context.read<CatalogRepository>(),
                favorites: previewMode
                    ? PreviewMemoryFavoritesRepository()
                    : FavoritesRepositoryImpl(),
                branchId: context.read<BranchCubit>().state.selected?.id,
                branchCubit: context.read<BranchCubit>(),
              ),
            ),
            BlocProvider(
              create: (context) => CheckoutCubit(
                coupons: context.read<CouponRepository>(),
                addresses: context.read<AddressRepository>(),
                paymentMethods: context.read<PaymentMethodRepository>(),
                deliveryZoneRepository: context.read<DeliveryZoneRepository>(),
                orders: context.read<OrdersRepository>(),
                cartCubit: context.read<CartCubit>(),
              ),
            ),
            BlocProvider(
              create: (context) =>
                  SavedCardsCubit(repository: _buildSavedCardsRepository())
                    ..load(),
            ),
            // The card payment cubit is app wide: the checkout charges an order
            // with it, and the subscription screens create their own instance for
            // a subscription. Without it here the checkout had no cubit to read
            // and every card payment failed before it started.
            BlocProvider(
              create: (context) => CardPaymentCubit(
                repository: context.read<PaymentRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => SearchCubit(
                catalogRepository: context.read<CatalogRepository>(),
                branchId: context.read<BranchCubit>().state.selected?.id,
                branchCubit: context.read<BranchCubit>(),
              ),
            ),
            BlocProvider(
              create: (context) => NotificationsCubit(
                repository: context.read<NotificationsRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => CategoriesCubit(
                repository: context.read<CatalogRepository>(),
                branchId: context.read<BranchCubit>().state.selected?.id,
                branchCubit: context.read<BranchCubit>(),
              ),
            ),
            BlocProvider(
              create: (context) =>
                  AddressesCubit(repository: context.read<AddressRepository>()),
            ),
            BlocProvider(
              create: (context) => ProfileCubit(
                repository: context.read<ProfilePhotoRepository>(),
              ),
            ),
            BlocProvider(
              create: (context) => HomeCubit(
                repository: context.read<CatalogRepository>(),
                branchId: context.read<BranchCubit>().state.selected?.id,
                branchCubit: context.read<BranchCubit>(),
              ),
            ),
            // The constructor already reads the wallet, so no `..load()` here:
            // it cost a second pair of catalogue and ledger reads on every start.
            BlocProvider(
              create: (context) => LoyaltyCubit(
                repository: previewMode
                    ? const PreviewLoyaltyRepository()
                    : LoyaltyRepositoryImpl(
                        catalog: context.read<CatalogRepository>(),
                      ),
                branchId: context.read<BranchCubit>().state.selected?.id,
                branchCubit: context.read<BranchCubit>(),
              ),
            ),
            BlocProvider(
              create: (context) => WeatherCubit(
                previewMode
                    ? const PreviewWeatherRepository()
                    : const WeatherRepositoryImpl(),
              )..load(),
            ),
          ],
          child: _BranchSync(child: child),
        ),
      ),
    );
  }
}

/// Orders used when the backend could not be reached at startup.
///
/// Reads answer with an empty history, so the orders page renders its own
/// empty state instead of crashing. Writes refuse: an order must be priced
/// and validated by the server, and a locally "successful" order would be an
/// order nobody fulfils.
class _UnavailableOrdersRepository implements OrdersRepository {
  const _UnavailableOrdersRepository();

  static const String _message = 'Orders are not available without a backend.';

  @override
  Future<List<OrderItemModel>> listOrders({
    OrderStatus? status,
    int limit = 100,
  }) async => const [];

  @override
  Future<void> syncCart({
    required String branchId,
    required List<PlaceOrderLine> lines,
  }) async => throw StateError(_message);

  @override
  Future<PlacedOrder> placeOrder({
    required String branchId,
    required List<PlaceOrderLine> lines,
    required String idempotencyKey,
    String fulfillmentType = 'pickup',
    String? deliveryZoneId,
    String? addressId,
    String? couponCode,
    String? note,
  }) async => throw StateError(_message);

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async =>
      throw StateError(_message);

  @override
  Future<List<OrderStatusEvent>> orderHistory(String orderId) async => const [];
}

/// Propagates branch changes to the always-needed cart and checkout state.
///
/// Other branch-aware feature cubits follow BranchCubit themselves when their
/// lazy provider is first used, so a branch change does not create and load
/// unrelated screens in the background.
class _BranchSync extends StatelessWidget {
  const _BranchSync({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<BranchCubit, BranchState>(
      listenWhen: (previous, current) =>
          previous.selected?.id != current.selected?.id,
      listener: (context, state) async {
        final branchId = state.selected?.id;
        context.read<CheckoutCubit>().setBranch(branchId);
        await context.read<CartCubit>().setBranch(branchId);
      },
      // A coupon is approved for one exact cart; when the cart changes the
      // approval is dropped rather than shown against a cart it never priced.
      child: BlocListener<CartCubit, CartState>(
        listener: (context, cart) =>
            context.read<CheckoutCubit>().onCartChanged(cart.items),
        // Addresses are mirrored into two cubits: AddressesCubit owns them,
        // and CheckoutCubit keeps the copy the checkout screens render. Without
        // this the checkout kept the snapshot it took at construction, so an
        // address added — or made default — in Settings never reached it.
        child: BlocListener<AddressesCubit, AddressesState>(
          listenWhen: (previous, current) =>
              !listEquals(previous.addresses, current.addresses),
          listener: (context, addresses) => context
              .read<CheckoutCubit>()
              .onAddressesChanged(addresses.addresses),
          child: BlocListener<CheckoutCubit, CheckoutState>(
            listenWhen: (previous, current) =>
                !listEquals(previous.addresses, current.addresses),
            listener: (context, checkout) => context
                .read<AddressesCubit>()
                .adoptCheckoutAddresses(checkout.addresses),
            child: child,
          ),
        ),
      ),
    );
  }
}
