import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';

part 'main_state.dart';

/// The tabs of the shell, in the order the bar shows them.
///
/// The enum is the order, so a screen that wants to land somewhere names the
/// place instead of counting: the home page switched to the catalogue by writing
/// `changeTab(1)`, which became the wrong tab the moment the bar was reordered.
/// [buildMainTabs] builds its pages in this same order, and adding a case there
/// does not compile until the new tab is written down here too.
enum MainTab { home, categories, cart, favorites, settings }

class MainCubit extends Cubit<MainState> {
  /// التبويبة التي تُفتح بها الصفحة الرئيسية عند إنشائها.
  ///
  /// وضع المعاينة (main_preview.dart) يضبطها قبل دفع MainRoute ليفتح إطار
  /// المعاينة على الصفحة التي طلبها المحرّر. الإنتاج لا يلمسها: تبقى 0،
  /// وهي الرئيسية كما اليوم.
  static int initialTab = 0;

  /// The preview (and any future deep link into a tab) opens the shell on a
  /// tab other than the first. The tab must count as visited from the start,
  /// or the IndexedStack shows an empty slot while the bar highlights it —
  /// which is exactly the blank categories page the simulator showed.
  ///
  /// التبويب الابتدائي يُعدّ مزورًا في المقابلة من اللحظة الأولى، وإلا رسم
  /// الهيكل خانة فارغة والشريط مُبرزًا التبويب — وهي الشاشة البيضاء التي
  /// ظهرت في محاكي المحرّر لصفحة التصنيفات.
  MainCubit({
    int? initialTab,
    this.refreshCategories,
    this.refreshHome,
    this.refreshCart,
    this.refreshFavorites,
    this.refreshSettings,
    this.onRefreshError,
  }) : super(_initialState(initialTab));

  final Future<void> Function()? refreshCategories;
  final Future<void> Function()? refreshHome;
  final Future<void> Function()? refreshCart;
  final Future<void> Function()? refreshFavorites;
  final Future<void> Function()? refreshSettings;
  final void Function(MainTab tab, Object error, StackTrace stackTrace)?
  onRefreshError;

  final Set<MainTab> _refreshing = <MainTab>{};
  final Set<MainTab> _refreshAgain = <MainTab>{};
  DateTime _lastHomeRefresh = DateTime.now();

  static MainState _initialState(int? requestedTab) {
    final tab = requestedTab ?? initialTab;
    final safeTab = tab >= 0 && tab < MainTab.values.length ? tab : 0;
    return MainState(index: safeTab, visited: {0, safeTab});
  }

  void changeTab(int index) {
    if (index < 0 || index >= MainTab.values.length || isClosed) return;
    final tab = MainTab.values[index];
    if (index == state.index) {
      // Re-selecting Categories is a deliberate way to return to its latest
      // catalogue snapshot. Other tabs keep their current scroll position and
      // refresh when the customer leaves and comes back.
      if (tab == MainTab.categories) _requestRefresh(tab);
      return;
    }

    if (tab == MainTab.home &&
        DateTime.now().difference(_lastHomeRefresh) >=
            CacheManager.defaultTtl) {
      _requestRefresh(MainTab.home);
    }
    if (tab != MainTab.home) _requestRefresh(tab);
    emit(state.withTab(index));
  }

  /// Revalidates tab data only while its screen is visible.
  void refreshVisibleTab() {
    if (isClosed || state.index < 0 || state.index >= MainTab.values.length) {
      return;
    }
    _requestRefresh(MainTab.values[state.index]);
  }

  /// Revalidates a specific tab after a scoped server-side invalidation.
  ///
  /// Realtime callers use this instead of refreshing the full shell. The
  /// existing per-tab in-flight fence still coalesces bursts into one trailing
  /// authoritative read.
  void refreshTab(MainTab tab) {
    if (isClosed) return;
    _requestRefresh(tab);
  }

  Future<void> Function()? _refreshFor(MainTab tab) => switch (tab) {
    MainTab.home => refreshHome,
    MainTab.categories => refreshCategories,
    MainTab.cart => refreshCart,
    MainTab.favorites => refreshFavorites,
    MainTab.settings => refreshSettings,
  };

  void _requestRefresh(MainTab tab) {
    final refresh = _refreshFor(tab);
    if (refresh == null || isClosed) return;
    if (tab == MainTab.home) _lastHomeRefresh = DateTime.now();
    if (!_refreshing.add(tab)) {
      // The current request may have started just before a resume, a reconnect,
      // or a successful write. Keep one trailing read so that request cannot
      // hide a newer server snapshot.
      _refreshAgain.add(tab);
      return;
    }
    unawaited(_runRefresh(tab, refresh));
  }

  Future<void> _runRefresh(MainTab tab, Future<void> Function() refresh) async {
    try {
      do {
        _refreshAgain.remove(tab);
        try {
          await refresh();
        } catch (error, stackTrace) {
          // Cubits that own visible loading/error state handle their own
          // failures. This catches callback failures too, so shell-triggered
          // fire-and-forget refreshes never become unhandled futures.
          if (!isClosed) {
            final report = onRefreshError;
            if (report == null) {
              addError(error, stackTrace);
            } else {
              try {
                report(tab, error, stackTrace);
              } catch (reportError, reportStackTrace) {
                addError(reportError, reportStackTrace);
              }
            }
          }
        }
      } while (!isClosed && _refreshAgain.remove(tab));
    } finally {
      _refreshing.remove(tab);
      _refreshAgain.remove(tab);
    }
  }
}
