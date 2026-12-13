import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/menu/data/model/product_review.dart';
import 'package:new_coffee/features/menu/data/repositories/product_reviews_repository.dart';
import 'package:new_coffee/features/menu/presentation/manager/product_reviews/product_reviews_cubit.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Small, cache-backed rating summary used beside the product heading.
class ProductReviewRatingBadge extends StatelessWidget {
  const ProductReviewRatingBadge({
    super.key,
    required this.averageRating,
    required this.reviewCount,
  });

  final double averageRating;
  final int reviewCount;

  @override
  Widget build(BuildContext context) {
    if (reviewCount <= 0 || averageRating <= 0) return const SizedBox.shrink();
    final rating = averageRating.toStringAsFixed(1);
    return Semantics(
      label: '${S.averageOutOfFive(rating)}, ${S.reviewsCount(reviewCount)}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            AppIcons.star,
            size: AppSizes.px16,
            color: AppColor.primaryColor,
          ),
          SizedBox(width: AppSpacing.xs),
          Text(
            rating,
            style: AppFonts.semiBold14(context)
                .copyWith(color: AppColor.textSecondary),
          ),
          SizedBox(width: AppSpacing.xs),
          Text(
            '(${S.reviewsCount(reviewCount)})',
            style: AppFonts.regular12(context)
                .copyWith(color: AppColor.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Published review summary and newest customer reviews for one product.
class ProductReviewsSection extends StatelessWidget {
  const ProductReviewsSection({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProductReviewsCubit(
        repository:
            context.read<ProductReviewsRepository?>() ??
            const UnavailableProductReviewsRepository(),
        productId: productId,
      ),
      child: const _ProductReviewsList(),
    );
  }
}

class _ProductReviewsList extends StatelessWidget {
  const _ProductReviewsList();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductReviewsCubit, ProductReviewsState>(
      builder: (context, state) {
        if (state.status == ProductReviewsStatus.loading) {
          return const SizedBox.shrink();
        }
        if (state.status == ProductReviewsStatus.failed) {
          return _ReviewsError(
            onRetry: context.read<ProductReviewsCubit>().load,
          );
        }
        if (state.summary.isEmpty) return const SizedBox.shrink();

        final rating = state.summary.averageRating.toStringAsFixed(1);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(S.customerReviews, style: AppFonts.semiBold18(context)),
            SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  AppIcons.star,
                  size: AppSizes.px20,
                  color: AppColor.primaryColor,
                ),
                SizedBox(width: AppSpacing.xs),
                Text(rating, style: AppFonts.semiBold18(context)),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    S.averageOutOfFive(rating),
                    style: AppFonts.regular14(context),
                  ),
                ),
                Text(
                  S.reviewsCount(state.summary.reviewCount),
                  style: AppFonts.regular14(context)
                      .copyWith(color: AppColor.textSecondary),
                ),
              ],
            ),
            SizedBox(height: AppSpacing.md),
            for (final review in state.reviews) ...[
              _ReviewCard(review: review),
              SizedBox(height: AppSpacing.sm),
            ],
            if (state.loadMoreFailed) ...[
              Text(
                S.reviewsLoadFailed,
                style: AppFonts.regular14(context)
                    .copyWith(color: AppColor.errorColor),
              ),
              SizedBox(height: AppSpacing.xs),
            ],
            if (state.hasMore)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CustomTextButton(
                  onPressed: state.isLoadingMore
                      ? null
                      : () => context.read<ProductReviewsCubit>().loadMore(),
                  child: state.isLoadingMore
                      ? const SizedBox.square(
                          dimension: AppSizes.px20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(state.loadMoreFailed ? S.retry : S.viewMore),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final ProductReview review;

  @override
  Widget build(BuildContext context) {
    final title = review.titleFor(arabic: AppLocale.instance.isArabic).trim();
    final body = review.bodyFor(arabic: AppLocale.instance.isArabic).trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r16),
        border: Border.all(color: AppColor.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.reviewerName ?? S.anonymousReviewer,
                  style: AppFonts.semiBold14(context),
                ),
              ),
              if (review.verifiedPurchase)
                Semantics(
                  label: S.verifiedPurchase,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.checkmark,
                        size: AppSizes.px14,
                        color: AppColor.successColor,
                      ),
                      SizedBox(width: AppSpacing.xxs),
                      Text(
                        S.verifiedPurchase,
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.successColor),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          SizedBox(height: AppSpacing.xs),
          Semantics(
            label: S.starRatingLabel(review.rating),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var star = 1; star <= 5; star++)
                  Icon(
                    AppIcons.star,
                    size: AppSizes.px14,
                    color: star <= review.rating
                        ? AppColor.primaryColor
                        : AppColor.borderColor,
                  ),
              ],
            ),
          ),
          if (title.isNotEmpty) ...[
            SizedBox(height: AppSpacing.xs),
            Text(title, style: AppFonts.semiBold14(context)),
          ],
          if (body.isNotEmpty) ...[
            SizedBox(height: AppSpacing.xs),
            Text(body, style: AppFonts.regular14(context)),
          ],
        ],
      ),
    );
  }
}

class _ReviewsError extends StatelessWidget {
  const _ReviewsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(S.customerReviews, style: AppFonts.semiBold18(context)),
      SizedBox(height: AppSpacing.xs),
      Text(S.reviewsLoadFailed, style: AppFonts.regular14(context)),
      CustomTextButton(onPressed: onRetry, child: Text(S.retry)),
    ],
  );
}
