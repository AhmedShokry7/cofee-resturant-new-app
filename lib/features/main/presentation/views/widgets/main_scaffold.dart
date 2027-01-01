import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';

import 'dart:async';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';

import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/addresses/presentation/manager/addresses/addresses_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_page_body.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/main/data/customer_shell_realtime_feed.dart';
import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_bottom_bar.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_tabs.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/exit_confirmation_dialog.dart';
import 'package:new_coffee/features/notifications/data/services/push_service.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';

/// The five tabs and the bar between them.
///
/// The shell also owns the two things that can only happen once the app is
/// really on screen: the screen a tapped notification asked for.
class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with WidgetsBindingObserver {
  bool _exitDialogOpen = false;
  CustomerShellRealtimeFeed? _customerFeed;

  Future<void> _handleBack() async {
    if (_exitDialogOpen) return;
    _exitDialogOpen = true;
    final isArabic = AppLocale.instance.isArabic;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ExitConfirmationDialog(
        isArabic: isArabic,
        onStay: () => Navigator.of(dialogContext).pop(false),
        onExit: () => Navigator.of(dialogContext).pop(true),
      ),
    );
    _exitDialogOpen = false;
    if (shouldExit == true) await SystemNavigator.pop();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PushService.activateMainShell(this);
    // Wait for the first frame so a notification can navigate from a ready
    // navigator.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _startCustomerFeed();

      // A push that opened the app waits here, because there was no navigator
      // to show its screen when the tap arrived. The main page is the last stop
      // of the splash, so this is the first moment the screen can be shown.
      final route = PushService.takePendingRoute();
      if (route != null) {
        Navigator.of(context)
            .pushNamed(route.route, arguments: route.arguments);
      }
    });
  }

  void _startCustomerFeed() {
    if (!SupabaseService.isReady || _customerFeed != null) return;
    _customerFeed = CustomerShellRealtimeFeed(
      client: SupabaseService.client,
      onInvalidated: _handleFeedInvalidation,
      onReconnected: _handleFeedReconnection,
    );
    _syncCustomerFeedScope();
  }

  void _syncCustomerFeedScope([MainState? state]) {
    final feed = _customerFeed;
    if (!mounted || feed == null) return;
    final shell = state ?? context.read<MainCubit>().state;
    if (shell.index < 0 || shell.index >= MainTab.values.length) return;
    unawaited(
      feed
          .updateScope(
            tab: MainTab.values[shell.index],
            branchId: context.read<BranchCubit>().state.selected?.id,
          )
          .catchError((Object _, StackTrace _) {}),
    );
  }

  void _handleFeedInvalidation(Set<CustomerShellRealtimeEffect> effects) {
    if (!mounted) return;
    if (effects.contains(CustomerShellRealtimeEffect.tab)) {
      final shell = context.read<MainCubit>().state;
      if (shell.index >= 0 && shell.index < MainTab.values.length) {
        context.read<MainCubit>().refreshTab(MainTab.values[shell.index]);
      }
    }
    if (effects.contains(CustomerShellRealtimeEffect.storefront)) {
      unawaited(context.read<BranchCubit>().load());
      final loyalty = context.maybeRead<LoyaltyCubit>();
      if (loyalty != null) unawaited(loyalty.load());
    }
    if (effects.contains(CustomerShellRealtimeEffect.profile)) {
      unawaited(context.read<CurrentUserCubit>().load());
    }
    if (effects.contains(CustomerShellRealtimeEffect.addresses)) {
      final addresses = context.maybeRead<AddressesCubit>();
      if (addresses != null) unawaited(addresses.load());
    }
    if (effects.contains(CustomerShellRealtimeEffect.loyalty)) {
      final loyalty = context.maybeRead<LoyaltyCubit>();
      if (loyalty != null) unawaited(loyalty.load());
    }
  }

  void _handleFeedReconnection() {
    if (!mounted) return;
    final shell = context.read<MainCubit>().state;
    final branches = context.read<BranchCubit>();
    final previousBranchId = branches.state.selected?.id;
    unawaited(
      branches.load().then((_) {
        if (!mounted ||
            shell.index < 0 ||
            shell.index >= MainTab.values.length) {
          return;
        }
        // A changed selection already invalidates the branch-aware Cubits.
        // When the selected ID is unchanged, refresh the active tab to recover
        // storefront edits missed during the disconnect.
        if (branches.state.selected?.id == previousBranchId) {
          context.read<MainCubit>().refreshVisibleTab();
        }
      }),
    );
    // Reconcile shared customer state after the socket was away, even if the
    // missed event happened while another shell tab was selected.
    unawaited(context.read<CurrentUserCubit>().load());
    if (shell.index == MainTab.home.index) {
      context.maybeRead<LoyaltyCubit>()?.load();
    }
    if (shell.index == MainTab.settings.index) {
      context.maybeRead<AddressesCubit>()?.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PushService.deactivateMainShell(this);
    final feed = _customerFeed;
    _customerFeed = null;
    if (feed != null) unawaited(feed.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<MainCubit>().refreshVisibleTab();
    }
  }

  static const _pageIds = [
    'home',
    'categories',
    'cart',
    'favourites',
    'settings',
  ];
  Widget _scaffold(
    BuildContext context,
    MainState state,
    List<MainTabView> tabs,
  ) => Scaffold(
    // A tab is built only after the customer opens it, and stays built
    // afterwards, so switching away never loses its state.
    body: IndexedStack(
      index: state.index,
      children: [
        for (var i = 0; i < tabs.length; i++)
          state.isBuilt(i)
              ? DesignScreenTheme(pageId: _pageIds[i], child: tabs[i].page)
              : const SizedBox.shrink(),
      ],
    ),
    bottomNavigationBar: DesignScreenTheme(
      pageId: _pageIds[state.index],
      child: MainBottomBar(
        tabs: tabs,
        currentIndex: state.index,
        onTap: (index) => context.read<MainCubit>().changeTab(index),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tabs = buildMainTabs();
    return MultiBlocListener(
      listeners: [
        BlocListener<MainCubit, MainState>(
          listenWhen: (previous, current) => previous.index != current.index,
          listener: (context, state) => _syncCustomerFeedScope(state),
        ),
        BlocListener<BranchCubit, BranchState>(
          listenWhen: (previous, current) =>
              previous.selected?.id != current.selected?.id,
          listener: (context, _) => _syncCustomerFeedScope(),
        ),
      ],
      child: BlocBuilder<MainCubit, MainState>(
        builder: (context, state) {
          return PopScope<void>(
            canPop: ModalRoute.of(context)?.canPop ?? true,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _handleBack();
            },
            // أيقونات شريط الحالة تتبع الكتلة الخضراء في الرئيسية:
            // بيضاء ما دامت الكتلة تحت الشريط، وداكنة على خلفية الصفحة
            // العادية بعد أن تمرّ فوقه (وفي الوضع الداكن تبقى فاتحة
            // لأن ما تحتها داكن أصلًا). الشرط على التبويب المختار لا
            // على وجود الصفحة في الشجرة، لأن التبويبات المخفية باقية
            // فيها بـ IndexedStack.
            child: state.index == 0
                ? ValueListenableBuilder<bool>(
                    valueListenable: homeGreenContainsStatusBar,
                    builder: (context, greenOnTop, _) {
                      final isDark =
                          Theme.of(context).brightness == Brightness.dark;
                      // فوق الأخضر: أيقونات بيضاء على شفافية. بعده في
                      // الوضع الفاتح: أيقونات داكنة على شفافية أيضًا.
                      // وفي الداكن تبقى فاتحة لأن ما تحتها داكن أصلًا.
                      final style = (greenOnTop || isDark)
                          ? SystemUiOverlayStyle.light.copyWith(
                              statusBarColor: AppColor.transparent,
                            )
                          : SystemUiOverlayStyle.dark.copyWith(
                              statusBarColor: AppColor.transparent,
                            );
                      return AnnotatedRegion<SystemUiOverlayStyle>(
                        value: style,
                        child: _scaffold(context, state, tabs),
                      );
                    },
                  )
                : _scaffold(context, state, tabs),
          );
        },
      ),
    );
  }
}
