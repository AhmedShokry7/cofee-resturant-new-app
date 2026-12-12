import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/bundles/presentation/manager/bundle_details/bundle_details_cubit.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/shared/widgets/animated_add_to_cart_button.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/shared/widgets/shimmer/page_skeletons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

class BundleDetailsPage extends StatelessWidget {
  const BundleDetailsPage({super.key, required this.bundle});

  static const routeName = "bundleDetailsRoute";

  final BundleModel bundle;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => BundleDetailsCubit(
        repository: context.read<CatalogRepository>(),
        bundle: bundle,
        branchId: context.read<BranchCubit>().state.selected?.id,
      ),
      child: Builder(
        builder: (context) => BlocListener<BranchCubit, BranchState>(
          listenWhen: (previous, current) =>
              previous.selected?.id != current.selected?.id,
          listener: (context, state) =>
              context.read<BundleDetailsCubit>().setBranch(state.selected?.id),
          child: Scaffold(
            appBar: AppBar(
              leading: const AppBackButton(),
              title: Text(bundle.title),
            ),
            body: const _BundleDetailsBody(),
            bottomNavigationBar: Container(
              padding: EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColor.cardSurface,
                border: Border(top: BorderSide(color: AppColor.borderColor)),
              ),
              child: BlocBuilder<BundleDetailsCubit, BundleDetailsState>(
                builder: (context, state) => AnimatedAddToCartButton(
                  label: S.addBundleToCart,
                  enabled: state.products.isNotEmpty,
                  onAdd: () async => _addBundle(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Adds the bundle as one cart line. The shared button owns the success
  /// animation, so there is no separate SnackBar here.
  Future<void> _addBundle(BuildContext context) async {
    final cubit = context.read<BundleDetailsCubit>();
    final shares = cubit.sharesFor();
    final cart = context.read<CartCubit>();
    final components = <CartBundleComponent>[
      for (final product in cubit.state.products)
        CartBundleComponent(
          productId: product.id,
          quantity: bundle.components
              .firstWhere((item) => item.productId == product.id)
              .quantity,
          unitPrice: shares[product.id] ?? product.price,
        ),
    ];
    cart.addBundle(
      bundleId: bundle.id,
      title: bundle.title,
      image: _cartImage(cubit.state.products),
      price: cubit.effectivePriceFor(),
      components: components,
      quantity: 1,
    );
  }

  /// Picture shown for the cart line.
  ///
  /// `catalog.bundles.image_url` is usually null, and the bundle pages
  /// themselves already fall back to the first component's picture — so the
  /// cart must do the same or the line renders the "no image" placeholder.
  String _cartImage(List<ProductModel> products) {
    final own = bundle.image.trim();
    if (own.isNotEmpty) return own;
    for (final product in products) {
      final fallback = product.displayImageUrl;
      if (fallback != null && fallback.trim().isNotEmpty) return fallback;
    }
    return '';
  }
}

class _BundleDetailsBody extends StatelessWidget {
  const _BundleDetailsBody();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BundleDetailsCubit, BundleDetailsState>(
      builder: (context, state) {
        if (state.isLoading && state.products.isEmpty) {
          return const BundleDetailsSkeleton();
        }
        if (state.error != null && state.products.isEmpty) {
          return Center(child: Text(S.bundleLoadFailed));
        }

        final cubit = context.read<BundleDetailsCubit>();
        final original = cubit.originalTotalFor();
        final bundlePrice = cubit.effectivePriceFor();
        final savings = cubit.savingsFor();
        final quantityById = {
          for (final component in state.bundle.components)
            component.productId: component.quantity,
        };
        return ListView(
          padding: AppLayout.pageBody,
          children: [
            // بيانات الباقة كلها مكان صورة الغلاف: العنوان والوصف
            // وعدد المنتجات والدورية والتجديد والصلاحية إن وُجدت.
            _BundleDataCard(bundle: state.bundle),
            SizedBox(height: AppSpacing.lg),
            Text(S.whatsInside, style: AppFonts.semiBold16(context)),
            SizedBox(height: AppSpacing.sm),
            for (final product in state.products)
              Container(
                margin: EdgeInsets.only(bottom: AppSpacing.sm),
                padding: EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColor.cardSurface,
                  borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
                  border: Border.all(color: AppColor.borderColor),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.r8),
                      child: SizedBox(
                        height: AppSpacing.xxxl,
                        width: AppSpacing.xxxl,
                        child: ProductImageView(product: product),
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: AppFonts.medium14(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: AppSpacing.xxs),
                          // كمية هذا المنتج في الباقة واضحة تحت اسمه:
                          // «الكمية: ×2» حتى يعرف العميل كم حبة سيأخذ.
                          Text(
                            '${S.quantity}: ×${quantityById[product.id] ?? 1}',
                            style: AppFonts.regular12(context)
                                .copyWith(color: AppColor.greyColor),
                          ),
                        ],
                      ),
                    ),
                    PriceLabel(
                      amount: product.price,
                      style: AppFonts.semiBold14(context)
                          .copyWith(color: AppColor.greyColor),
                      iconSize: 14,
                      iconColor: AppColor.greyColor,
                    ),
                  ],
                ),
              ),
            SizedBox(height: AppSpacing.md),
            // The before/after rows only mean something when the bundle really
            // costs less than buying its products apart.
            if (original > bundlePrice) ...[
              _PriceRow(label: S.originalTotal, amount: original, struck: true),
              SizedBox(height: AppSpacing.xs),
            ],
            _PriceRow(
              label: S.bundlePrice,
              amount: bundlePrice,
              highlighted: true,
            ),
            if (savings > 0) ...[
              SizedBox(height: AppSpacing.xs),
              _PriceRow(label: S.youSave, amount: savings, highlighted: true),
            ],
          ],
        );
      },
    );
  }
}

/// بطاقة بيانات الباقة الكاملة في أعلى التفاصيل مكان صورة الغلاف:
/// العنوان والوصف، ثم صفوف البيانات المنشورة — عدد المنتجات
/// بعدد المنتجات المختلفة، والدورية، والتجديد التلقائي، ونافذة
/// الصلاحية — ويظهر كل صف فقط إن وُجدت بياناته في المستند.
class _BundleDataCard extends StatelessWidget {
  const _BundleDataCard({required this.bundle});

  final BundleModel bundle;

  @override
  Widget build(BuildContext context) {
    final itemsCount = bundle.components.length;
    final periodLabel = switch (bundle.periodType) {
      'monthly' => S.monthlyBundle,
      'weekly' => S.weeklyBundle,
      'daily' => S.dailyBundle,
      'yearly' => S.yearlyBundle,
      _ => null,
    };
    return Container(
      padding: EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
        border: Border.all(color: AppColor.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bundle.title, style: AppFonts.semiBold20(context)),
          if (bundle.subtitle.trim().isNotEmpty) ...[
            SizedBox(height: AppSpacing.xs),
            Text(
              bundle.subtitle,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.greyColor),
            ),
          ],
          if (itemsCount > 0) ...[
            SizedBox(height: AppSpacing.md),
            _DataRow(
              label: S.productsCount,
              value: Formatters.productsCountLabel(itemsCount),
              highlighted: true,
            ),
          ],
          // الدورية والتجديد في سطر واحد صريح: «شهرية — تجديد
          // تلقائي»، حتى يقرأ العميل طبيعة الباقة مرة واحدة بلا
          // التباس نعم/لا في صف منفصل.
          if (periodLabel != null) ...[
            SizedBox(height: AppSpacing.xs),
            _DataRow(
              label: S.periodLabel,
              value: bundle.autoRenew
                  ? '$periodLabel — ${S.autoRenewAvailable}'
                  : periodLabel,
              highlighted: true,
            ),
          ] else if (bundle.autoRenew) ...[
            SizedBox(height: AppSpacing.xs),
            _DataRow(
              label: S.autoRenewAvailable,
              value: S.yes,
              highlighted: true,
            ),
          ],
          if (bundle.startsAt != null) ...[
            SizedBox(height: AppSpacing.xs),
            _DataRow(
              label: S.validFrom,
              value: Formatters.date(bundle.startsAt!),
            ),
          ],
          if (bundle.endsAt != null) ...[
            SizedBox(height: AppSpacing.xs),
            _DataRow(
              label: S.validUntil,
              value: Formatters.date(bundle.endsAt!),
            ),
          ],
        ],
      ),
    );
  }
}

class _DataRow extends StatelessWidget {
  const _DataRow({
    required this.label,
    required this.value,
    this.highlighted = false,
  });

  final String label;
  final String value;

  /// القيمة البارزة (الدورية وعدد المنتجات) بخط أكبر ولون العلامة
  /// حتى تُقرأ المعلومة الأساسية في البطاقة من أول نظرة.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.greyColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            style:
                (highlighted
                        ? AppFonts.semiBold16(context)
                        : AppFonts.semiBold14(context))
                    .copyWith(
                      color: highlighted
                          ? AppColor.primaryColor
                          : AppColor.textPrimary,
                    ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.amount,
    this.struck = false,
    this.highlighted = false,
  });

  final String label;
  final double amount;
  final bool struck;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final valueStyle = AppFonts.semiBold16(context).copyWith(
      color: highlighted ? AppColor.primaryColor : AppColor.blackColor,
      decoration: struck ? TextDecoration.lineThrough : null,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.greyColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Flexible(
          child: PriceLabel(
            amount: amount,
            style: valueStyle,
            iconSize: valueStyle.fontSize,
            iconColor: valueStyle.color,
          ),
        ),
      ],
    );
  }
}
