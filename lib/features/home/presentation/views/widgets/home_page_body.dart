import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/customer_bundles/presentation/views/home_personal_bundles_section.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/event_reminder_home_section.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/design_section_chrome.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_banner_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_bundles_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_categories_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_document_sections.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_header.dart';
import 'package:new_coffee/shared/widgets/shimmer/catalog_skeletons.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_popular_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_recommendations_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_search_bar.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_section.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/preview/preview_section.dart';

/// هل الكتلة الخضراء ما تزال تحت شريط الحالة الآن؟ تقرأها هيكل
/// التبديب الرئيسي لتلوين أيقونات الشريط: بيضاء فوق الأخضر، وداكنة
/// بعده. تُحدَّث من تمرير الصفحة في [HomePageBody] نفسها.
final ValueNotifier<bool> homeGreenContainsStatusBar = ValueNotifier(true);

class HomePageBody extends StatefulWidget {
  const HomePageBody({super.key});

  @override
  State<HomePageBody> createState() => _HomePageBodyState();
}

class _HomePageBodyState extends State<HomePageBody> {
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncGreenVisibility());
  }

  void _scheduleSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      _syncGreenVisibility();
    });
  }

  /// الكتلة الخضراء تحت الشريط ما دام أسفلها المرئي يتجاوز حافة
  /// شريط الحالة؛ ومتى مرّت كلها فوقه (أو فُكّت من الشجرة لبعدها
  /// عن المنظر) يقلب الشريط داكنًا على خلفية الصفحة العادية.
  void _syncGreenVisibility() {
    if (!mounted) return;
    final topInset = MediaQuery.paddingOf(context).top;
    var greenBottom = 0.0;
    var found = false;
    void visit(Element element) {
      if (element.widget is HomeHeader || element.widget is HomeSearchBar) {
        final renderObject = element.renderObject;
        if (renderObject is RenderBox && renderObject.hasSize) {
          final bottom = renderObject
              .localToGlobal(Offset(0, renderObject.size.height))
              .dy;
          if (bottom > greenBottom) greenBottom = bottom;
          found = true;
        }
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    final visible = found && greenBottom > topInset;
    if (homeGreenContainsStatusBar.value != visible) {
      homeGreenContainsStatusBar.value = visible;
    }
  }

  @override
  Widget build(BuildContext context) {
    // بلا حشو علوي: الكتلة الخضراء الأولى (الترويسة أو البحث) تمتد من خلف
    // شريط الحالة وتحسب حافته بنفسها، وحشو المنطقة الآمنة فوقها كان
    // سيترك شريطًا أبيض يقطعها عن أعلى الشاشة.
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        _scheduleSync();
        return false;
      },
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.contentMaxWidth,
            ),
            child: BlocBuilder<HomeCubit, HomeState>(
              builder: (context, state) {
                final isInitialLoading = state.isFirstLoad;
                // Total failure: nothing to show and no silent blank page. The
                // message names the degraded sections and offers a retry.
                if (!state.isLoading &&
                    state.error != null &&
                    state.hasNoContent) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          EmptyState(
                            icon: AppIcons.offline,
                            title: S.homeLoadError,
                            subtitle: state.error!,
                          ),
                          SizedBox(height: AppSpacing.md),
                          CustomBtn(
                            text: S.retry,
                            onPressed: () => context.read<HomeCubit>().load(
                              forceRefresh: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final isCatalogEmpty =
                    state.hasLoadedOnce &&
                    state.hasNoContent &&
                    !state.isPersonalBundlesLoading;
                final children = _homeChildren(
                  context.watch<DesignCubit>().state.homeSections,
                  state.eventReminders
                      .where(
                        (event) =>
                            (event.quotedStartAt ?? event.preferredStartAt)
                                .isAfter(DateTime.now()),
                      )
                      .toList(growable: false),
                  isCatalogEmpty: isCatalogEmpty,
                  onRetry: () =>
                      context.read<HomeCubit>().load(forceRefresh: true),
                );
                final renderedChildren = isInitialLoading
                    ? _homeLoadingComposition(children, state)
                    : children;
                final sectionChildren = _homeLoadingComposition(
                  renderedChildren,
                  state,
                );
                // الكتلة الخضراء أولى الصفحة تبدأ من حافة الشاشة العليا
                // فحشوها العلوي صفر؛ وغيرها يبقى كما كان: حافة شريط الحالة
                // زائد الحشو المعتاد تحتها.
                final firstIsGreen =
                    sectionChildren.isNotEmpty &&
                    _greenKind(sectionChildren.first) != _GreenKind.other;
                return ListView(
                  padding: EdgeInsets.only(
                    top: firstIsGreen
                        ? AppSpacing.none
                        : MediaQuery.paddingOf(context).top + AppSpacing.md,
                    bottom: AppSpacing.lg,
                  ),
                  children: sectionChildren,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// أقسام الجسم: ترتيب المستند الذي نشره الموظف إن كان، وإلا ترتيب اليوم.
///
/// الفراغ بين قسمين هو الحشو نفسه في الحالتين، فيبقى التبديل بين المنشور
/// والافتراضي تبديل ترتيب لا تبديل مسافات.
List<Widget> _homeChildren(
  List<PublishedSection> document,
  List<CustomerEventRequest> reminders, {
  required bool isCatalogEmpty,
  required VoidCallback onRetry,
}) {
  final sections = buildHomeDocumentSections(document);
  final pageSections = sections.isEmpty ? _defaultHomeSections : sections;
  if (isCatalogEmpty && sections.isEmpty) {
    // الكتلتان الخضراوان متجاورتان بلا فجوة كالكتلة الواحدة في الصفحة
    // الممتلئة، وحشو القسم عنهما مرفوع لتمتد الخضراء من حافة لحافة.
    return [
      const HomeHeader(),
      const HomeSearchBar(),
      SizedBox(height: AppSpacing.xs),
      HomeSection(child: _HomeCatalogEmptyState(onRetry: onRetry)),
    ];
  }
  final reminderIndex = _reminderIndex(
    document,
    pageSections,
    sections.isEmpty,
  );
  final children = <Widget>[
    ...pageSections.take(reminderIndex),
    if (reminders.isNotEmpty)
      HomeSection(child: EventReminderHomeSection(reminders: reminders)),
    ...pageSections.skip(reminderIndex),
    const HomeSection(child: HomePersonalBundlesSection()),
  ];
  return <Widget>[
    for (var index = 0; index < children.length; index++) ...<Widget>[
      if (index > 0)
        SizedBox(height: _gapBetween(children[index - 1], children[index])),
      children[index],
    ],
  ];
}

List<Widget> _homeLoadingComposition(List<Widget> sections, HomeState state) =>
    [for (final section in sections) _homeLoadingWidget(section, state)];

/// Walk the production wrappers added by the published design renderer. This
/// keeps loading presenters inside the same DesignSectionChrome, preview and
/// section geometry as the loaded page instead of silently skipping wrapped
/// dynamic sections.
Widget _homeLoadingWidget(Widget widget, HomeState state) => switch (widget) {
  HomeHeader _ || HomeSearchBar _ => widget,
  HomeBannerSection banner => AppSkeletonizer(
    enabled: banner.previewBanners == null && !state.isBannersResolved,
    child: banner,
  ),
  HomeSection section => HomeSection(
    key: section.key,
    child: _homeLoadingWidget(section.child, state),
  ),
  DesignSectionChrome chrome => DesignSectionChrome(
    key: chrome.key,
    section: chrome.section,
    child: _homeLoadingWidget(chrome.child, state),
  ),
  PreviewSectionTap preview => PreviewSectionTap(
    key: preview.key,
    section: preview.section,
    pageId: preview.pageId,
    child: _homeLoadingWidget(preview.child, state),
  ),
  HomeCategoriesSection _
      when state.categories.isEmpty && !state.isCategoriesResolved =>
    const HomeCategoriesSkeleton(),
  HomePopularSection _
      when state.popular.isEmpty &&
          state.cachedPresentationProducts.isEmpty &&
          !state.isPopularResolved =>
    const ProductsCarouselSkeleton(),
  HomeRecommendationsSection _
      when state.recommendationPool.isEmpty &&
          state.cachedPresentationProducts.isEmpty &&
          !state.isProductsResolved =>
    const ProductsCarouselSkeleton(),
  HomeBundlesSection bundleSection
      when state.bundles.isEmpty &&
          state.cachedPresentationBundles.isEmpty &&
          !state.isBundlesResolved =>
    HomeBundlesSection(
      key: bundleSection.key,
      title: bundleSection.title,
      showTitle: bundleSection.showTitle,
      titleStyle: bundleSection.titleStyle,
      forceSkeleton: true,
    ),
  HomePersonalBundlesSection personalBundles
      when SupabaseService.isSignedIn &&
          state.isPersonalBundlesLoading &&
          state.personalBundles.isEmpty =>
    HomePersonalBundlesSection(key: personalBundles.key, forceSkeleton: true),
  _ => widget,
};

/// الفراغ بين قسمين متجاورين.
///
/// الترويسة والبحث كتلة خضراء واحدة: متجاورين بلا فراغ أصلًا وإلا ظهر
/// خط أبيض يقطعهما، وبجوار البحث وحده فراغ ضيق كما كان، وغير ذلك الفراغ
/// الكبير المعتاد بين أقسام الصفحة.
double _gapBetween(Widget previous, Widget current) {
  final previousKind = _greenKind(previous);
  final currentKind = _greenKind(current);
  final fused =
      (previousKind == _GreenKind.header && currentKind == _GreenKind.search) ||
      (previousKind == _GreenKind.search && currentKind == _GreenKind.header);
  if (fused) return AppSpacing.none;
  // بانر منتصف الصفحة (بعد «الأكثر طلبًا»): فاصل ما قبله أكبر من فاصل ما
  // بعده الاسمي (8dp) لأن كروت «الأكثر طلبًا» تنتهي حادة عند حدها، بينما
  // تحت البانر يضيف ارتفاع سطر عنوان «ترشيحات لك» مسافة بصرية فوق
  // الفاصل الاسمي — فالـ12dp قبله تجعل المسافتين المرئيتين متساويتين.
  // إبقاء هذا القرار هنا يجعل الأقسام المنشورة والمتداخلة تتبع هندسة
  // الصفحة نفسها.
  if (currentKind == _GreenKind.banner && previousKind == _GreenKind.popular) {
    return AppSpacing.md;
  }
  // المسافة قبل البانر وبعده 8dp، أقل قليلًا من المسافة المعتادة بين
  // أقسام الصفحة.
  if (currentKind == _GreenKind.banner || previousKind == _GreenKind.banner) {
    return AppSpacing.sm;
  }
  // فوق «الأكثر طلبًا» نفس فراغ ما فوق «ترشيحات لك» (تحت البانر):
  // مسافتان متساويتان على توكن واحد.
  if (currentKind == _GreenKind.popular) return AppSpacing.md;
  if (previousKind == _GreenKind.search) return AppSpacing.md;
  if (currentKind == _GreenKind.search) return AppSpacing.xs;
  return AppSpacing.lg;
}

/// نوع القسم من زاوية الكتلة الخضراء، عبر أغلفة القسم والتصميم والمعاينة.
_GreenKind _greenKind(Widget widget) {
  var current = widget;
  while (true) {
    if (current is HomeHeader) return _GreenKind.header;
    if (current is HomeSearchBar) return _GreenKind.search;
    if (current is HomeBannerSection) return _GreenKind.banner;
    if (current is HomeCategoriesSection) return _GreenKind.categories;
    if (current is HomePopularSection) return _GreenKind.popular;
    if (current is PreviewSectionTap) {
      current = current.child;
    } else if (current is DesignSectionChrome) {
      current = current.child;
    } else if (current is HomeSection) {
      current = current.child;
    } else {
      return _GreenKind.other;
    }
  }
}

enum _GreenKind { header, search, banner, categories, popular, other }

class _HomeCatalogEmptyState extends StatelessWidget {
  const _HomeCatalogEmptyState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(AppSpacing.xl),
    decoration: BoxDecoration(
      color: AppColor.surfaceColor,
      border: Border.all(color: AppColor.borderColor),
      borderRadius: BorderRadius.circular(AppRadius.r24),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColor.primarySoft,
            shape: BoxShape.circle,
          ),
          child: SizedBox(
            width: AppSizes.px64,
            height: AppSizes.px64,
            child: Icon(
              AppIcons.coffee,
              size: AppSizes.px30,
              color: AppColor.primaryColor,
            ),
          ),
        ),
        SizedBox(height: AppSpacing.md),
        Text(
          S.noProductsYet,
          textAlign: TextAlign.center,
          style: AppFonts.semiBold18(context),
        ),
        SizedBox(height: AppSpacing.xs),
        Text(
          S.homeCatalogEmptyHint,
          textAlign: TextAlign.center,
          style: AppFonts.regular14(context)
              .copyWith(color: AppColor.textSecondary),
        ),
        SizedBox(height: AppSpacing.lg),
        CustomOutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(AppIcons.refresh),
          label: Text(S.retry),
        ),
      ],
    ),
  );
}

int _reminderIndex(
  List<PublishedSection> document,
  List<Widget> renderedSections,
  bool isDefault,
) {
  if (isDefault) {
    final index = renderedSections.indexWhere(
      (section) =>
          section is HomeBannerSection &&
          section.placement == BannerPlacement.hero,
    );
    return index < 0 ? 0 : index + 1;
  }
  var sourceIndex = document.indexWhere(
    (section) =>
        section.visible &&
        section.type == DesignWidgetTypes.bannerCarousel &&
        BannerPlacement.fromStorage(section.property('displayLocation')) ==
            BannerPlacement.hero,
  );
  if (sourceIndex < 0) {
    sourceIndex = document.indexWhere(
      (section) =>
          section.visible && section.type == DesignWidgetTypes.bannerCarousel,
    );
  }
  if (sourceIndex < 0) return 0;
  return buildHomeDocumentSections(
    document.take(sourceIndex + 1).toList(growable: false),
  ).length;
}

/// ترتيب الصفحة كما كان قبل الاستوديو، مكتوبًا في مصدره.
///
/// هو ما يُرسم حين لا مستند منشور، وحين لا يحمل المستند صفحة رئيسية يقرأها
/// الهاتف، وحين لا يبقى من أقسامها قسم يُرسم — فالصفحة التي لا بحث فيها ولا
/// بانير لا تسأل الزبون عن طلب، والمحرّر لا يسمح أصلًا بإخفاء عناصرها الثابتة.
/// حرس التطابق في `test/home_section_order_parity_test.dart` يربطه بالمستند
/// الافتراضي في اللوحة، فلا ينقلب أحد الطرفين عن الآخر بغير قرار.
const List<Widget> _defaultHomeSections = <Widget>[
  // بلا حشو قسم: الترويسة والبحث يرسمان الكتلة الخضراء بعرض الشاشة
  // وحشوهما الأفقي الداخلي كافٍ، وحشو القسم فوقهما يقطع امتدادها.
  HomeHeader(),
  HomeSearchBar(),
  HomeBannerSection(),
  HomeSection(child: HomeCategoriesSection()),
  HomeSection(child: HomePopularSection()),
  HomeSection(child: HomeBannerSection(placement: BannerPlacement.inline)),
  HomeSection(child: HomeRecommendationsSection()),
  HomeSection(child: HomeBundlesSection()),
];
