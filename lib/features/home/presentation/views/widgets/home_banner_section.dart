import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/manager/banner/banner_cubit.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/banner_details_page.dart';
import 'package:new_coffee/features/home/presentation/views/banner_opener.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_dots.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_image.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';
import 'package:new_coffee/shared/widgets/loading/skeleton_placeholders.dart';

class HomeBannerSection extends StatelessWidget {
  const HomeBannerSection({
    super.key,
    this.autoplay = true,
    this.height,
    this.placement = BannerPlacement.hero,
    this.radius = AppRadius.none,
    this.showDots = true,
    this.previewBanners,
  });

  final bool autoplay;
  final double? height;
  final BannerPlacement placement;

  /// تقويس زوايا كل بانر. الغائب صفر كما كان.
  final double radius;
  final bool showDots;

  /// Draft-only list supplied by the visual editor. Null keeps production
  /// behavior and reads the customer's published banner list.
  final List<BannerModel>? previewBanners;

  @override
  Widget build(BuildContext context) {
    final homeState = context.watch<HomeCubit>().state;
    // A preview section owns its draft list. In the live home screen, the top
    // carousel reads only its placement-specific collection.
    final liveBanners =
        previewBanners ??
        switch (placement) {
          BannerPlacement.hero => homeState.heroBanners,
          BannerPlacement.inline => homeState.inlineBanners,
        };
    final banners = liveBanners;
    if (banners.isEmpty) {
      if (previewBanners != null) return const SizedBox.shrink();
      final home = context.read<HomeCubit>().state;
      final unresolved = !home.isBannersResolved;
      if (!unresolved) return const SizedBox.shrink();
      return AppSkeletonizer(
        child: Column(
          children: [
            SizedBox(
              height: height ?? AppDimensions.homeBannerHeight,
              width: double.infinity,
              child: BannerImage(
                banner: SkeletonPlaceholders.banner(),
                borderRadius: radius,
              ),
            ),
            if (showDots) ...[
              SizedBox(height: AppSpacing.md),
              const BannerDots(count: 3, current: 0),
            ],
          ],
        ),
      );
    }
    return BlocProvider(
      create: (context) =>
          BannerCubit(length: banners.length, autoplay: autoplay),
      child: _BannerCarousel(
        banners: banners,
        height: height,
        radius: radius,
        showDots: showDots,
      ),
    );
  }
}

class _BannerCarousel extends StatefulWidget {
  const _BannerCarousel({
    required this.banners,
    this.height,
    this.radius = AppRadius.none,
    this.showDots = true,
  });

  final List<BannerModel> banners;
  final double? height;
  final double radius;
  final bool showDots;

  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  final PageController _controller = PageController();

  /// How long one auto-advance takes.
  ///
  /// This is the perceived "transition time" of the carousel, so it is kept
  /// short: past roughly a third of a second the slide starts to feel like a
  /// wait rather than a cut. The curve arrives quickly and settles, which reads
  /// as noticeably snappier at the same duration.
  static const _transition = MotionTokens.pageSlide;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BannerCubit, BannerState>(
      listenWhen: (previous, current) => previous.index != current.index,
      listener: (context, state) {
        if (!_controller.hasClients) return;
        if (_controller.page?.round() == state.index) return;
        _controller.animateToPage(
          state.index,
          duration: _transition,
          curve: MotionTokens.entranceCurve,
        );
      },
      child: Column(
        children: [
          SizedBox(
            // سقف التطبيق للارتفاع: قيمة مستند أكبر من التوكن تُقصّ
            // عنده، وأصغر منه أو غائبة تبقى كما هي.
            height: (widget.height ?? AppDimensions.homeBannerHeight)
                .clamp(AppSpacing.none, AppDimensions.homeBannerHeight)
                .toDouble(),
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.banners.length,
              onPageChanged: (index) =>
                  context.read<BannerCubit>().jumpTo(index),
              itemBuilder: (context, index) {
                final banner = widget.banners[index];
                return Semantics(
                  link: true,
                  label: banner.title,
                  child: Material(
                    color: AppColor.transparent,
                    child: InkWell(
                      // The banner's own target - category, product, bundle,
                      // address - and the banner page for a row that points at
                      // nothing the app can open.
                      onTap: () => openBanner(
                        context,
                        banner,
                        fallback: () => Navigator.of(context).pushNamed(
                          BannerDetailsPage.routeName,
                          arguments: banner,
                        ),
                      ),
                      child: BannerImage(
                        banner: banner,
                        borderRadius: widget.radius,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (widget.showDots && widget.banners.length > 1) ...[
            SizedBox(height: AppSpacing.md),
            BlocBuilder<BannerCubit, BannerState>(
              builder: (context, state) => BannerDots(
                count: widget.banners.length,
                current: state.index,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
