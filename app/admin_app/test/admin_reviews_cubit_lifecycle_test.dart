import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/reviews/data/models/admin_review.dart';
import 'package:admin_app/features/reviews/data/models/admin_review_metrics.dart';
import 'package:admin_app/features/reviews/domain/repositories/review_repository.dart';
import 'package:admin_app/features/reviews/presentation/manager/admin_reviews_cubit.dart';

class _DeferredReviewRepository implements ReviewRepository {
  final reviews = Completer<List<AdminReview>>();
  final metrics = Completer<AdminReviewMetrics>();

  @override
  Future<List<AdminReview>> loadReviews() => reviews.future;

  @override
  Future<AdminReviewMetrics> loadMetrics() => metrics.future;

  @override
  Future<ReviewMutationOutcome> setPublished(
    String reviewId,
    bool published,
  ) async => ReviewMutationOutcome.failed;

  @override
  Future<ReviewMutationOutcome> deleteReview(String reviewId) async =>
      ReviewMutationOutcome.failed;
}

void main() {
  test('review reads completing after close are ignored', () async {
    final repository = _DeferredReviewRepository();
    final cubit = AdminReviewsCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();

    repository.reviews.complete(const <AdminReview>[]);
    repository.metrics.complete(AdminReviewMetrics.empty);
    await load;

    expect(cubit.isClosed, isTrue);
  });
}
