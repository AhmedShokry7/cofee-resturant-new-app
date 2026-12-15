import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/bundles/data/bundle_pricing.dart'
    as pricing;
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/bundles/presentation/views/bundle_details_page.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_section_title.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/shared/widgets/animated_add_to_cart_button.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/expandable_transition.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';
import 'package:new_coffee/shared/widgets/loading/skeleton_placeholders.dart';

class HomeBundlesSection extends StatelessWidget {
  const HomeBundlesSection({
    super.key,
    this.title,
    this.showTitle = true,
    this.titleStyle,
    this.forceSkeleton = false,
  });

  final String? title;
  final bool showTitle;
  final TextStyle? titleStyle;
  final bool forceSkeleton;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<HomeCubit>().state;
    final useCached =
        state.bundles.isEmpty &&
        (!state.isBundlesResolved ||
            state.degradedSections.contains('bundles')) &&
        state.cachedPresentationBundles.isNotEmpty;
    final showLoading =
        forceSkeleton &&
        state.bundles.isEmpty &&
        state.cachedPresentationBundles.isEmpty;
    final bundles = showLoading
        ? SkeletonPlaceholders.bundles(3)
        : useCached
        ? [
            for (final bundle in state.cachedPresentationBundles)
              bundle.toCardModel(),
          ]
        : state.bundles;
    if (bundles.isEmpty) return const SizedBox.shrink();
    return AppSkeletonizer(
      enabled: showLoading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle)
            HomeSectionTitle(
              title: title?.trim().isNotEmpty == true
                  ? title!.trim()
                  : S.bundles,
              titleStyle: titleStyle,
            ),
          SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: AppDimensions.bundleSectionHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: bundles.length,
              separatorBuilder: (context, index) =>
                  SizedBox(width: AppSpacing.lg),
              itemBuilder: (context, index) =>
                  _BundleCard(bundle: bundles[index], index: index),
            ),
          ),
        ],
      ),
    );
  }
}

/// كارت باقة بخلفية ملونة متناوبة: شارة الأيقونة وزر الإضافة في صف
/// أعلى الكارت، ثم العنوان والوصف، ومميزات الباقة (عدد المنتجات
/// والدورية والتجديد) شرائح تحت بعضها عموديًا، والسعر في الأسفل
/// وصورة الباقة ملتصقة بأسفل طرفه المقابل.
/// الأولى كريمية والثانية خضراء داكنة بتدرج الهيدر نفسه.
class _BundleCard extends StatelessWidget {
  const _BundleCard({required this.bundle, required this.index});

  final BundleModel bundle;
  final int index;

  @override
  Widget build(BuildContext context) {
    final animationAnchor = CartAnimationAnchor();
    final cubit = context.read<HomeCubit>();
    final bundleImage = bundle.image.trim();
    final original = bundle.presentationOnly
        ? 0.0
        : cubit.originalTotalFor(bundle);
    final bundlePrice = bundle.presentationOnly
        ? double.nan
        : pricing.bundleEffectivePrice(bundle, cubit.state.bundleProducts);
    final hasAllProducts =
        bundle.components.isNotEmpty &&
        bundle.components.every(
          (component) =>
              cubit.state.bundleProducts.containsKey(component.productId),
        );
    // لوحة ألوان متناوبة من أربع خلفيات: كريمية، خضراء داكنة
    // متدرجة، ذهبية، وخضراء فاتحة — تتكرر بالترتيب على الكروت.
    final (
      :isGradient,
      :bgColor,
      :titleColor,
      :subColor,
      :priceColor,
      :saveBgColor,
      :saveFgColor,
      :badgeBgColor,
      :badgeIconColor,
    ) = switch (index % 4) {
      1 => (
        isGradient: true,
        bgColor: AppColor.transparent,
        titleColor: AppColor.whiteColor,
        subColor: AppColor.whiteMuted,
        priceColor: AppColor.whiteColor,
        saveBgColor: AppColor.brandGold,
        saveFgColor: AppColor.homeHeaderEnd,
        badgeBgColor: AppColor.whiteColor,
        badgeIconColor: AppColor.homeHeaderEnd,
      ),
      2 => (
        isGradient: false,
        bgColor: AppColor.brandGold,
        titleColor: AppColor.modernTextPrimary,
        subColor: AppColor.modernTextPrimary,
        priceColor: AppColor.modernTextPrimary,
        saveBgColor: AppColor.homeHeaderEnd,
        saveFgColor: AppColor.whiteColor,
        badgeBgColor: AppColor.whiteColor,
        badgeIconColor: AppColor.homeHeaderEnd,
      ),
      3 => (
        isGradient: false,
        bgColor: AppColor.primarySoft,
        titleColor: AppColor.textPrimary,
        subColor: AppColor.textSecondary,
        priceColor: AppColor.primaryColor,
        saveBgColor: AppColor.primaryColor,
        saveFgColor: AppColor.whiteColor,
        badgeBgColor: AppColor.brandGold.withValues(alpha: 0.18),
        badgeIconColor: AppColor.primaryColorDeep,
      ),
      _ => (
        isGradient: false,
        bgColor: AppColor.modernBackground,
        titleColor: AppColor.modernTextPrimary,
        subColor: AppColor.modernTextSecondary,
        priceColor: AppColor.primaryColor,
        saveBgColor: AppColor.primaryColor,
        saveFgColor: AppColor.whiteColor,
        badgeBgColor: AppColor.brandGold.withValues(alpha: 0.18),
        badgeIconColor: AppColor.primaryColorDeep,
      ),
    };
    final radius = BorderRadius.circular(AppRadius.r20);
    // لون زخارف خلفية الكارت: أبيض خافت على الخلفيتين الغامقتين
    // (التدرج والذهبية)، ولون العلامة خافتًا على الفاتحتين.
    final decorColor = (isGradient || index % 4 == 2)
        ? AppColor.whiteColor
        : AppColor.primaryColor;
    // العدد يمثل المنتجات المختلفة، أما كمية كل منتج فتظهر في التفاصيل.
    final itemsCount = bundle.components.length;
    final productsLabel = itemsCount == 0
        ? null
        : Formatters.productsCountLabel(itemsCount);
    // مميزات الباقة في قائمة واحدة تُرسم تحت بعضها عموديًا، لا شرائح
    // متجاورة بالعرض.
    final featureChips = <Widget>[
      if (productsLabel != null)
        _BundleMetaChip(
          icon: AppIcons.package,
          label: productsLabel,
          background: badgeBgColor,
          foreground: badgeIconColor,
        ),
    ];
    return IgnorePointer(
      ignoring: bundle.presentationOnly,
      child: ExpandableBundleTransition(
        bundle: bundle,
        borderRadius: radius,
        fallback: () =>
            Navigator.of(context)
                .pushNamed(BundleDetailsPage.routeName, arguments: bundle),
        childBuilder: (context, open, slotTag, suppressGlobalKeys) => Semantics(
          link: true,
          label: bundle.title,
          child: Material(
            color: bgColor,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: open,
              borderRadius: radius,
              // العرض من التوكن صراحة: القائمة الأفقية تعطي عرضًا غير
              // محدود، وبدونه تنهار مرونة صفوف السعر داخل الكارت.
              child: SizedBox(
                width: AppDimensions.bundleCardWidth,
                child: Stack(
                  children: [
                    if (isGradient)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            // تدرج قطري يعطي سطح الأخضر عمقًا كالمرجع
                            // بدل شريط عمودي مسطح.
                            gradient: LinearGradient(
                              colors: [
                                AppColor.homeHeaderMid,
                                AppColor.homeHeaderEnd,
                              ],
                              begin: AlignmentDirectional.topStart,
                              end: AlignmentDirectional.bottomEnd,
                            ),
                          ),
                        ),
                      ),
                    _BundleDecorations(color: decorColor),
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: AppSpacing.md,
                        end: AppSpacing.md,
                        top: AppSpacing.sm,
                        bottom: AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // شارة الأيقونة في البداية وزر الإضافة في النهاية على
                          // نفس الصف أعلى الكارت، بمسافة بينهما توزّع الطرفين،
                          // وحجم الشارة نفس حجم الزر المرئي.
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _BundleBadge(
                                background: badgeBgColor,
                                iconColor: badgeIconColor,
                                glyph: AppIcons.bundle,
                              ),
                              AnimatedAddToCartIconButton(
                                enabled:
                                    hasAllProducts && !bundle.presentationOnly,
                                size: AppDimensions.addToCartButtonCard,
                                tapTargetSize: AppDimensions.tapTargetPreferred,
                                animationAnchor: animationAnchor,
                                additionSpec: CartAdditionSpec.bundle(
                                  getCart: () => context.read<CartCubit>(),
                                  bundleId: bundle.id,
                                ),
                                onAdd: () async => _addBundle(context, cubit),
                              ),
                            ],
                          ),
                          SizedBox(height: AppSpacing.xxs),
                          Text(
                            bundle.title,
                            style: AppFonts.semiBold16(context)
                                .copyWith(color: titleColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: AppSpacing.xxs),
                          Text(
                            bundle.subtitle,
                            style: AppFonts.regular12(context)
                                .copyWith(color: subColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (featureChips.isNotEmpty) ...[
                            SizedBox(height: AppSpacing.sm),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final (index, chip)
                                    in featureChips.indexed) ...[
                                  if (index > 0)
                                    SizedBox(height: AppSpacing.xs),
                                  chip,
                                ],
                              ],
                            ),
                          ],
                          const Spacer(),
                          // السعر في الأسفل، والسعر القديم مشطوب عند التخفيض.
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (bundle.presentationOnly)
                                Text(
                                  S.pricePending,
                                  style: AppFonts.semiBold18(context)
                                      .copyWith(color: priceColor),
                                )
                              else if (original > bundlePrice) ...[
                                SizedBox(height: AppSpacing.xxs),
                                PriceLabel(
                                  amount: original,
                                  style: AppFonts.regular12(context).copyWith(
                                    color: subColor,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                  iconSize: AppSizes.px12,
                                  iconColor: subColor,
                                ),
                              ],
                              SizedBox(height: AppSpacing.xxs),
                              if (!bundle.presentationOnly)
                                PriceLabel(
                                  amount: bundlePrice,
                                  style: AppFonts.semiBold18(context)
                                      .copyWith(color: priceColor),
                                  iconSize: AppSizes.px18,
                                  iconColor: priceColor,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (bundleImage.isNotEmpty)
                      PositionedDirectional(
                        // صورة الباقة تُرسم بعد النص لتبقى في المقدمة عند التقاطع.
                        end: AppSpacing.xxs,
                        bottom: AppSpacing.xxs,
                        child: IgnorePointer(
                          child: SizedBox(
                            width: AppSizes.px100,
                            height: AppSizes.px130,
                            // Dropped while the transition runs (its GlobalKey
                            // would duplicate in the package's collapsed copy).
                            child: suppressGlobalKeys
                                ? DbImage(image: bundleImage)
                                : animationAnchor.wrap(
                                    DbImage(image: bundleImage),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addBundle(BuildContext context, HomeCubit home) async {
    final products = home.state.bundleProducts;
    final shares = pricing.bundleShares(bundle, products);
    final components = <CartBundleComponent>[
      for (final component in bundle.components)
        CartBundleComponent(
          productId: component.productId,
          quantity: component.quantity,
          unitPrice:
              shares[component.productId] ??
              products[component.productId]!.price,
        ),
    ];
    final firstProduct = products[bundle.components.first.productId]!;
    context.read<CartCubit>().addBundle(
      bundleId: bundle.id,
      title: bundle.title,
      image: bundle.image.trim().isNotEmpty
          ? bundle.image
          : firstProduct.displayImageUrl ?? firstProduct.image,
      price: pricing.bundleEffectivePrice(bundle, products),
      components: components,
      quantity: 1,
    );
  }
}

/// زخارف خلفية كارد الباقة: دوائر وحلقات خافتة بلون [color] مقصوصة
/// بحواف الكارت، خلف الصورة والمحتوى جميعًا.
class _BundleDecorations extends StatelessWidget {
  const _BundleDecorations({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          PositionedDirectional(
            top: -AppSizes.px28,
            end: -AppSizes.px20,
            child: _BundleDecorCircle(
              size: AppSizes.px96,
              color: color,
              filled: true,
            ),
          ),
          PositionedDirectional(
            top: AppSpacing.xxl,
            end: AppSpacing.sm,
            child: _BundleDecorCircle(size: AppSizes.px44, color: color),
          ),
          PositionedDirectional(
            bottom: -AppSizes.px20,
            start: -AppSizes.px16,
            child: _BundleDecorCircle(size: AppSizes.px64, color: color),
          ),
          PositionedDirectional(
            bottom: AppSizes.px96 - AppSpacing.sm,
            start: AppSpacing.lg,
            child: _BundleDecorCircle(
              size: AppSizes.px10,
              color: color,
              filled: true,
              alpha: 0.16,
            ),
          ),
        ],
      ),
    );
  }
}

/// دائرة زخرفية واحدة في خلفية الكارت: ممتلئة أو مفرّغة بحدّ.
class _BundleDecorCircle extends StatelessWidget {
  const _BundleDecorCircle({
    required this.size,
    required this.color,
    this.filled = false,
    this.alpha,
  });

  final double size;
  final Color color;
  final bool filled;
  final double? alpha;

  @override
  Widget build(BuildContext context) {
    final tint = color.withValues(alpha: alpha ?? (filled ? 0.08 : 0.14));
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? tint : AppColor.transparent,
          border: filled
              ? null
              : Border.all(color: tint, width: AppSizes.px1_5),
        ),
      ),
    );
  }
}

/// شارة أيقونة الكارت في أعلاه: دائرة بلون الخلفية الحالية من
/// لوحة الكارت — خفيفة على الفاتح وبيضاء على الغامق والذهبي.
class _BundleBadge extends StatelessWidget {
  const _BundleBadge({
    required this.background,
    required this.iconColor,
    required this.glyph,
  });

  final Color background;
  final Color iconColor;
  final IconData glyph;

  @override
  Widget build(BuildContext context) {
    return Container(
      // حجم الشارة نفس حجم زر الإضافة المرئي في الكارت.
      width: AppDimensions.addToCartButtonCard,
      height: AppDimensions.addToCartButtonCard,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(glyph, size: AppSizes.px18, color: iconColor),
    );
  }
}

/// شريحة معلومة واحدة من بيانات الباقة: عدد المنتجات أو دوريتها
/// أو تجديدها التلقائي، بخلفية الشارة نفسها في لوحة الكارت.
class _BundleMetaChip extends StatelessWidget {
  const _BundleMetaChip({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSizes.px12, color: foreground),
          SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: AppFonts.of(
              context,
              size: AppFontSizes.size11,
              weight: AppFontWeights.medium,
            ).copyWith(color: foreground),
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}
