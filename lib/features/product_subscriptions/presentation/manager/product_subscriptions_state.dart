import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';

enum ProductSubscriptionsStatus { initial, loading, loaded, failure }

enum ProductSubscriptionsError { load, action }

class ProductSubscriptionsState {
  const ProductSubscriptionsState({
    this.status = ProductSubscriptionsStatus.initial,
    this.items = const [],
    this.error,
  });

  final ProductSubscriptionsStatus status;
  final List<ProductSubscription> items;
  final ProductSubscriptionsError? error;

  ProductSubscriptionsState copyWith({
    ProductSubscriptionsStatus? status,
    List<ProductSubscription>? items,
    ProductSubscriptionsError? error,
    bool clearError = false,
  }) => ProductSubscriptionsState(
    status: status ?? this.status,
    items: items ?? this.items,
    error: clearError ? null : error ?? this.error,
  );
}
