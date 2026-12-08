import 'package:new_coffee/core/theme/semantic_colors.dart';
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
import 'package:new_coffee/features/home/presentation/views/widgets/home_banner_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_bundles_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_categories_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_document_sections.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_header.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_loading_view.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_popular_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_recommendations_section.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_search_bar.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_section.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/preview/preview_section.dart';

class HomePageBody extends StatelessWidget {
  const HomePageBody({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppBreakpoints.contentMaxWidth,
          ),
          child: BlocBuilder<HomeCubit, HomeState>(
            builder: (context, state) {
              // First load: every section is empty, so show skeletons that mirror
              // the real sections instead of a blank page with one spinner.
              if (state.isFirstLoad) {
                return HomeLoadingView(
                  showPersonalBundles: SupabaseService.isSignedIn,
                );
              }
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
              return ListView(
                padding: HomeSection.bodyPadding,
                children: _homeChildren(
                  context,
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
                ),
              );
            },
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
  BuildContext context,
  List<PublishedSection> document,
  List<CustomerEventRequest> reminders, {
  required bool isCatalogEmpty,
  required VoidCallback onRetry,
}) {
  final sections = buildHomeDocumentSections(context, document);
  final pageSections = sections.isEmpty ? _defaultHomeSections : sections;
  if (isCatalogEmpty && sections.isEmpty) {
    return [
      const HomeSection(child: HomeHeader()),
      SizedBox(height: AppSpacing.xs),
      const HomeSection(child: HomeSearchBar()),
      SizedBox(height: AppSpacing.xs),
      HomeSection(child: _HomeCatalogEmptyState(onRetry: onRetry)),
    ];
  }
  final reminderIndex = _reminderIndex(
    context,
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
        SizedBox(
          height:
              _isSearchSection(children[index - 1]) ||
                  _isSearchSection(children[index])
              ? AppSpacing.xs
              : AppSpacing.lg,
        ),
      children[index],
    ],
  ];
}

bool _isSearchSection(Widget widget) {
  final section = widget is PreviewSectionTap ? widget.child : widget;
  return section is HomeSection && section.child is HomeSearchBar;
}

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
              color: context.customerPrimary,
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
              .copyWith(color: context.customerOnSurfaceVariant),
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
  BuildContext context,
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
    context,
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
  HomeSection(child: HomeHeader()),
  HomeSection(child: HomeSearchBar()),
  HomeBannerSection(),
  HomeSection(child: HomeCategoriesSection()),
  HomeSection(child: HomePopularSection()),
  HomeSection(child: HomeBannerSection(placement: BannerPlacement.inline)),
  HomeSection(child: HomeRecommendationsSection()),
  HomeSection(child: HomeBundlesSection()),
];
