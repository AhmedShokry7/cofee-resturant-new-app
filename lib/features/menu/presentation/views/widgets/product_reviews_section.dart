import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/menu/data/repositories/product_reviews_repository.dart';
import 'package:new_coffee/features/menu/presentation/manager/product_reviews/product_reviews_cubit.dart';

/// A compact product rating placed with the product heading.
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
      child: const _ProductRating(),
    );
  }
}

class _ProductRating extends StatelessWidget {
  const _ProductRating();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductReviewsCubit, ProductReviewsState>(
      builder: (context, state) {
        if (state.status != ProductReviewsStatus.ready ||
            state.summary.isEmpty) {
          return const SizedBox.shrink();
        }

        final rating = state.summary.averageRating.toStringAsFixed(1);
        return Semantics(
          label: S.averageOutOfFive(rating),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                AppIcons.star,
                size: AppSizes.px16,
                color: context.customerPrimary,
              ),
              SizedBox(width: AppSpacing.xs),
              Text(
                rating,
                style: AppFonts.semiBold14(context)
                    .copyWith(color: context.customerOnSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }
}
