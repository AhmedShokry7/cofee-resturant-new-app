import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_format.dart';
import 'package:admin_app/shared/widgets/admin_record_grid.dart';

class BannerRecords extends StatelessWidget {
  const BannerRecords({
    super.key,
    required this.banners,
    this.search = '',
    this.onEdit,
    this.onDelete,
    this.onTogglePublished,
    this.onChangeImage,
  });

  /// Every loaded banner; the list filters them with [search].
  final List<AdminBanner> banners;

  /// The word the admin is looking for.
  final String search;

  final ValueChanged<AdminBanner>? onEdit;
  final ValueChanged<AdminBanner>? onDelete;
  final ValueChanged<AdminBanner>? onTogglePublished;
  final ValueChanged<AdminBanner>? onChangeImage;

  List<AdminBanner> get _filtered {
    final q = search.trim().toLowerCase();
    if (q.isEmpty) return banners;
    return banners
        .where(
          (b) =>
              b.titleAr.toLowerCase().contains(q) ||
              b.titleEn.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final banners = _filtered;
    if (banners.isEmpty) {
      return Center(
        child: Text(
          S.noBannersFound,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColor.greyColor),
        ),
      );
    }

    return AdminRecordGrid(
      itemCount: banners.length,
      cardExtent: (_) => AppDimensions.bannerCardExtent,
      idealCardWidth: AppDimensions.bannerCardIdealWidth,
      maxColumns: AppDimensions.bannerCardMaxColumns,
      itemBuilder: (context, index) {
        final banner = banners[index];
        return _BannerCard(
          banner: banner,
          onEdit: onEdit == null ? null : () => onEdit!(banner),
          onDelete: onDelete == null ? null : () => onDelete!(banner),
          onTogglePublished: onTogglePublished == null
              ? null
              : () => onTogglePublished!(banner),
          onChangeImage: onChangeImage == null
              ? null
              : () => onChangeImage!(banner),
        );
      },
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    required this.banner,
    this.onEdit,
    this.onDelete,
    this.onTogglePublished,
    this.onChangeImage,
  });

  final AdminBanner banner;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onTogglePublished;
  final VoidCallback? onChangeImage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = AppLocale.instance.language;
    final subtitle = language.isArabic ? banner.subtitleAr : banner.subtitleEn;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppDimensions.recordCardRadius),
        border: Border.all(color: AppColor.recordBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: onChangeImage,
            child: SizedBox(
              height: AppDimensions.bannerCardImageHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColor.imagePlaceholder,
                    child: banner.imageUrl.trim().isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: banner.imageUrl,
                            fit: BoxFit.fill,
                            memCacheWidth: 900,
                            errorWidget: (_, _, _) =>
                                const Center(child: Icon(AppIcons.imageAdd01)),
                          )
                        : const Center(child: Icon(AppIcons.imageAdd01)),
                  ),
                  if (onChangeImage != null)
                    PositionedDirectional(
                      end: AppSpacing.sm,
                      bottom: AppSpacing.sm,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface.withValues(
                            alpha: .94,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                AppIcons.imageAdd01,
                                size: AppSizes.px16,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Text(S.changeImage),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          banner.titleFor(language),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        ),
                      ),
                      if (onTogglePublished != null)
                        Switch.adaptive(
                          value: banner.isPublished,
                          onChanged: (_) => onTogglePublished!(),
                        ),
                    ],
                  ),
                  if (subtitle != null && subtitle.trim().isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColor.greyColor,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${S.targetType}: ${bannerTargetTypeLabel(banner.targetType)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColor.greyColor,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${bannerDisplayLocationLabel(banner.displayLocation)}  •  '
                    '${S.sortOrder}: ${localizeDigits('${banner.sortOrder}')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColor.greyColor,
                    ),
                  ),
                  const Spacer(),
                  if (onEdit != null || onDelete != null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (onEdit != null)
                          IconButton(
                            tooltip: S.edit,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              AppIcons.edit01,
                              size: AppSizes.px18,
                            ),
                            onPressed: onEdit,
                          ),
                        if (onDelete != null)
                          IconButton(
                            tooltip: S.delete,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(
                              AppIcons.delete01,
                              size: AppSizes.px18,
                              color: AppColor.errorColor,
                            ),
                            onPressed: onDelete,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
