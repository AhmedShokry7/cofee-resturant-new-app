import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/menu/data/model/product_review.dart';
import 'package:new_coffee/features/menu/data/repositories/product_reviews_repository.dart';
import 'package:new_coffee/features/menu/presentation/manager/product_reviews/product_reviews_cubit.dart';

class _DeferredReviews implements ProductReviewsRepository {
  final summaryRequest = Completer<ProductReviewSummary>();

  @override
  Future<ProductReviewSummary> getSummary(String productId) =>
      summaryRequest.future;

  @override
  Future<List<ProductReview>> getReviews(
    String productId, {
    int limit = 5,
    int offset = 0,
  }) async => const <ProductReview>[];
}

void main() {
  test('review reads completing after close are ignored', () async {
    final repository = _DeferredReviews();
    final cubit = ProductReviewsCubit(
      repository: repository,
      productId: 'product-1',
    );
    final load = cubit.load();
    await cubit.close();
    final closedState = cubit.state;

    repository.summaryRequest.complete(const ProductReviewSummary());
    await load;
    await Future<void>.delayed(Duration.zero);

    expect(identical(cubit.state, closedState), isTrue);
  });
}
