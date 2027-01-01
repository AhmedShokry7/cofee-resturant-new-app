import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';

import 'dart:async';

import 'package:new_coffee/features/design/data/brand_shortcut.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations
    show GlobalWidgetsLocalizations;
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/di/app_providers.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/locale_rebuild.dart';
import 'package:new_coffee/core/navigation/app_route_generator.dart';
import 'package:new_coffee/core/navigation/app_route_observer.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/navigation/root_navigator.dart';
import 'package:new_coffee/core/preview/preview_bridge.dart';
import 'package:new_coffee/core/startup/app_bootstrap.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/font_family_cubit.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/core/theme/theme_rebuild.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/design/data/design_applier.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_state.dart';
import 'package:new_coffee/features/notifications/presentation/manager/foreground_push_banners.dart';
import 'package:new_coffee/features/splash/presentation/views/splash_view.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';
import 'package:new_coffee/shared/widgets/loading/app_skeletonizer.dart';

/// The root of the customer app: the providers, the language, the theme and
/// the routing. Everything that had to happen before this exists is in
/// [bootstrapApp].
class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.currentRoute,
    this.onboardingDone = false,
    this.initialThemeMode,
    this.previewMode = false,
    this.initialDesign,
  });

  /// The route the saved session left the customer on.
  final String? currentRoute;

  /// Whether the customer already finished the onboarding.
  final bool onboardingDone;

  /// Preview-only starting mode sent by the visual editor. Normal launches
  /// leave it null so the customer's saved preference is still read.
  final ThemeMode? initialThemeMode;
  final bool previewMode;

  /// آخر مستند منشور صالح على الجهاز: بذرة [DesignCubit] حتى تُرسم
  /// الافتتاحية وبقية الشاشات بالمنشور من أول إطار.
  final PublishedDesign? initialDesign;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with TickerProviderStateMixin {
  final _foregroundBanners = ForegroundPushBanners();
  late final CartAnimationController _cartAnimationController =
      CartAnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _foregroundBanners.start();
  }

  @override
  void dispose() {
    _foregroundBanners.stop();
    _cartAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The dark-mode toggle and font family live above the providers, so they
    // can repaint the root before the settings tab even exists.
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeModeCubit>(
          lazy: false,
          create: (_) => ThemeModeCubit(initialMode: widget.initialThemeMode),
        ),
        BlocProvider<FontFamilyCubit>(
          lazy: false,
          create: (_) => FontFamilyCubit(),
        ),
      ],
      child: AppProviders(
        previewMode: widget.previewMode,
        initialDesign: widget.initialDesign,
        // A publish can happen while this app is in the background (the admin
        // editor is a separate app). Re-read on resume as a fallback even if
        // the Realtime channel was unavailable on that network.
        child: _PublishedDesignOnResume(
          preview: widget.previewMode,
          // Rebuilding MaterialApp alone does not re-localize the app: every route
          // hands the tree a `const` page (see `AppRoutes.routes`), and Flutter
          // skips the build of a child whose widget instance did not change. This
          // walks the tree once per language change so the screens that are already
          // composed read the copy the customer just chose, without losing a place
          // in a form or a scroll position.
          child: LocaleRebuild(
            child: AnimatedBuilder(
              animation: AppLocale.instance,
              builder: (context, _) => BlocBuilder<DesignCubit, DesignState>(
                // المستند وحده يبني الشاشة من جديد: قراءة لم تُغيّر دورًا ولا مقياسًا
                // ولا قسمًا لا تسأل الشجرة عن نفسها.
                buildWhen: (previous, next) => previous.design != next.design,
                builder: (context, design) =>
                    BlocBuilder<FontFamilyCubit, CustomerFontFamily>(
                      builder: (context, fontFamily) =>
                          BlocBuilder<ThemeModeCubit, ThemeMode>(
                            builder: (context, themeMode) {
                    // The design document repaints the colour roles on its own
                    // load; re-assert the dark roles here so a design refresh can
                    // never undo the saved dark choice.
                    context.read<ThemeModeCubit>().syncRoles();
                    // `ThemeRebuild` walks the tree after the mode flips so the
                    // screens that read `AppColor` directly repaint too.
                    return ToastificationWrapper(
                      config: const ToastificationConfig(
                        alignment: AlignmentDirectional.topCenter,
                        itemWidth: AppDimensions.toastWidth,
                        maxToastLimit: 4,
                      ),
                      child: ThemeRebuild(
                        child: MaterialApp(
                          // الاسم الذي نصّه الموظف يعلو على اسم الكود، ويُقرأ من لغة الهاتف.
                          title:
                              design.brandName(AppLocale.instance.isArabic) ??
                              S.appName,
                          themeMode: themeMode,
                          darkTheme: ThemeClass.dark(
                            radiusScale: design.theme.radiusScale,
                            spacingScale: design.theme.spacingScale,
                            preset: design.theme.preset,
                          ),
                          locale: AppLocale.instance.locale,
                          supportedLocales: const [Locale('ar'), Locale('en')],
                          localizationsDelegates: const [
                            GlobalMaterialLocalizations.delegate,
                            flutter_localizations
                                .GlobalWidgetsLocalizations
                                .delegate,
                            GlobalCupertinoLocalizations.delegate,
                          ],
                          debugShowCheckedModeBanner: false,
                          theme: ThemeClass.light(
                            radiusScale: design.theme.radiusScale,
                            spacingScale: design.theme.spacingScale,
                            preset: design.theme.preset,
                          ),
                          builder: (context, child) {
                            final dark =
                                Theme.of(context).brightness == Brightness.dark;
                            final overlay =
                                (dark
                                        ? SystemUiOverlayStyle.light
                                        : SystemUiOverlayStyle.dark)
                                    .copyWith(
                                      statusBarColor: Theme.of(context)
                                          .scaffoldBackgroundColor,
                                    );
                            return AnnotatedRegion<SystemUiOverlayStyle>(
                              value: overlay,
                              // One inherited Skeletonizer configuration for
                              // the whole customer app. It follows the active
                              // theme brightness, not the platform setting.
                              child: AppSkeletonConfig.install(
                                context: context,
                                child: DesignMotionScope(
                                  preset: design.theme.motionPreset,
                                  child: CartAnimationScope(
                                    controller: _cartAnimationController,
                                    child: applyDesignTextScale(
                                      context: context,
                                      factor: design.textFactor,
                                      child: Directionality(
                                        textDirection:
                                            AppLocale.instance.textDirection,
                                        child: child ?? const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                          navigatorKey: rootNavigatorKey,
                          scaffoldMessengerKey: rootScaffoldMessengerKey,
                          // The assistant FAB is owned by the Home page scaffold, not by
                          // a global overlay, so it can never duplicate or leak onto
                          // other screens.
                          navigatorObservers: [AppRouteObserver.instance],
                          // The customer preview starts on its requested route.
                          // SplashView deliberately waits while the editor bridge is
                          // active, because the editor must also be able to open splash
                          // as an explicit page.
                          initialRoute:
                              widget.previewMode && PreviewBridge().isActive
                              ? AppRoutes.initialRouteName(
                                  widget.currentRoute,
                                  onboardingDone: widget.onboardingDone,
                                )
                              : SplashView.routeName,
                          onGenerateRoute: (settings) {
                            final preset = design.theme.motionPreset;
                            final reducedMotion =
                                preset == DesignMotionPreset.reduced ||
                                WidgetsBinding
                                    .instance
                                    .platformDispatcher
                                    .accessibilityFeatures
                                    .disableAnimations;
                            final transitionDuration = reducedMotion
                                ? Duration.zero
                                : MotionTokens.forPreset(
                                    MotionTokens.routeTransition,
                                    preset,
                                  );

                            if (settings.name == SplashView.routeName) {
                              return CustomerPageRoute<void>(
                                settings: settings,
                                duration: transitionDuration,
                                builder: (_) => DesignScreenTheme(
                                  pageId: 'splash',
                                  child: SplashView(
                                    targetRoute: AppRoutes.initialRouteName(
                                      widget.currentRoute,
                                      onboardingDone: widget.onboardingDone,
                                    ),
                                  ),
                                ),
                              );
                            }
                            return AppRouteGenerator.onGenerateRoute(
                              settings,
                              transitionDuration: transitionDuration,
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }
}

/// Re-reads the published document when the customer returns to the app.
///
/// Lives under [AppProviders] so the [DesignCubit] is available in context.
/// The short in-memory cache is bypassed; the persisted offline copy is only
/// replaced when Supabase answers, exactly like every other read.
class _PublishedDesignOnResume extends StatefulWidget {
  const _PublishedDesignOnResume({required this.child, required this.preview});
  final bool preview;

  final Widget child;

  @override
  State<_PublishedDesignOnResume> createState() =>
      _PublishedDesignOnResumeState();
}

class _PublishedDesignOnResumeState extends State<_PublishedDesignOnResume>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLocale.instance.addListener(_syncShortcut);
    _syncShortcut();
  }

  @override
  void dispose() {
    AppLocale.instance.removeListener(_syncShortcut);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<DesignCubit>().load(forceRefresh: true);
    }
  }

  @override
  Widget build(BuildContext context) => BlocListener<DesignCubit, DesignState>(
    listener: (_, _) => _syncShortcut(),
    child: widget.child,
  );

  void _syncShortcut() {
    if (widget.preview || !mounted || !BrandShortcut.android) return;
    unawaited(BrandShortcut.update(context.read<DesignCubit>().state));
  }
}
