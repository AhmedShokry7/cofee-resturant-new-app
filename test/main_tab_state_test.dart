import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';

/// Which tabs may be built used to live in a list the widget mutated inside
/// `build()`. It is state, so the cubit owns it now.
void main() {
  test('only the home tab is built before the customer taps', () {
    final cubit = MainCubit();
    addTearDown(cubit.close);

    expect(cubit.state.index, 0);
    expect(cubit.state.isBuilt(0), isTrue);
    expect(cubit.state.isBuilt(1), isFalse);
  });

  test('a visited tab stays built when the customer moves on', () {
    final cubit = MainCubit();
    addTearDown(cubit.close);

    cubit.changeTab(2);
    cubit.changeTab(4);
    cubit.changeTab(1);

    expect(cubit.state.index, 1);
    expect([0, 1, 2, 3, 4].map(cubit.state.isBuilt), [
      true,
      true,
      true,
      false,
      true,
    ]);
  });

  test('re-selecting the current tab changes nothing', () {
    final cubit = MainCubit();
    addTearDown(cubit.close);
    cubit.changeTab(3);
    final afterFirst = cubit.state;

    cubit.changeTab(3);

    expect(identical(cubit.state, afterFirst), isTrue);
  });

  test(
    'category tab activation and foreground resume refresh its data',
    () async {
      var refreshes = 0;
      final cubit = MainCubit(
        refreshCategories: () async {
          refreshes++;
        },
      );
      addTearDown(cubit.close);

      cubit.changeTab(MainTab.categories.index);
      cubit.changeTab(MainTab.categories.index);
      cubit.refreshVisibleTab();

      await Future<void>.delayed(Duration.zero);
      expect(refreshes, 2);

      cubit.changeTab(MainTab.home.index);
      cubit.refreshVisibleTab();

      await Future<void>.delayed(Duration.zero);
      expect(refreshes, 2);
    },
  );

  test(
    'home tab re-entry uses its snapshot; resume and invalidation refresh',
    () async {
      var refreshes = 0;
      final cubit = MainCubit(
        refreshHome: () async {
          refreshes++;
        },
      );
      addTearDown(cubit.close);

      cubit.changeTab(MainTab.home.index);
      expect(refreshes, 0);

      cubit.changeTab(MainTab.categories.index);
      cubit.changeTab(MainTab.home.index);
      cubit.refreshVisibleTab();
      cubit.changeTab(MainTab.home.index);
      cubit.refreshTab(MainTab.home);

      await Future<void>.delayed(Duration.zero);
      expect(refreshes, 2);
    },
  );

  test('invalid tab indices do not mutate shell state or request data', () {
    var refreshes = 0;
    final cubit = MainCubit(
      refreshHome: () async {
        refreshes++;
      },
      refreshCategories: () async {
        refreshes++;
      },
      refreshCart: () async {
        refreshes++;
      },
      refreshFavorites: () async {
        refreshes++;
      },
      refreshSettings: () async {
        refreshes++;
      },
    );
    addTearDown(cubit.close);
    final before = cubit.state;

    cubit.changeTab(-1);
    cubit.changeTab(MainTab.values.length);

    expect(identical(cubit.state, before), isTrue);
    expect(refreshes, 0);
  });

  test('each non-home tab refreshes when entered and when resumed', () async {
    final refreshes = <MainTab, int>{};
    Future<void> refresh(MainTab tab) async {
      refreshes.update(tab, (count) => count + 1, ifAbsent: () => 1);
    }

    final cubit = MainCubit(
      refreshCategories: () => refresh(MainTab.categories),
      refreshCart: () => refresh(MainTab.cart),
      refreshFavorites: () => refresh(MainTab.favorites),
      refreshSettings: () => refresh(MainTab.settings),
    );
    addTearDown(cubit.close);

    for (final tab in MainTab.values.skip(1)) {
      cubit.changeTab(tab.index);
      cubit.refreshVisibleTab();
    }
    await Future<void>.delayed(Duration.zero);

    expect(refreshes, {
      MainTab.categories: 2,
      MainTab.cart: 2,
      MainTab.favorites: 2,
      MainTab.settings: 2,
    });
  });

  test('a targeted invalidation refreshes only its named tab', () async {
    final refreshes = <MainTab, int>{};
    Future<void> refresh(MainTab tab) async {
      refreshes.update(tab, (count) => count + 1, ifAbsent: () => 1);
    }

    final cubit = MainCubit(
      refreshHome: () => refresh(MainTab.home),
      refreshCategories: () => refresh(MainTab.categories),
      refreshCart: () => refresh(MainTab.cart),
      refreshFavorites: () => refresh(MainTab.favorites),
      refreshSettings: () => refresh(MainTab.settings),
    );
    addTearDown(cubit.close);

    cubit.refreshTab(MainTab.favorites);
    await Future<void>.delayed(Duration.zero);

    expect(refreshes, {MainTab.favorites: 1});
  });

  test('overlapping refresh requests retain one trailing refresh', () async {
    final first = Completer<void>();
    var refreshes = 0;
    final cubit = MainCubit(
      refreshCart: () {
        refreshes++;
        return refreshes == 1 ? first.future : Future<void>.value();
      },
    );
    addTearDown(cubit.close);

    cubit.changeTab(MainTab.cart.index);
    cubit.refreshVisibleTab();
    cubit.refreshVisibleTab();
    await Future<void>.delayed(Duration.zero);
    expect(refreshes, 1);

    first.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(refreshes, 2);
  });

  test('callback errors are observed by the Cubit and do not escape', () async {
    Object? observedError;
    StackTrace? observedStack;
    MainTab? observedTab;
    final cubit = MainCubit(
      refreshCart: () async => throw StateError('offline'),
      onRefreshError: (tab, error, stackTrace) {
        observedTab = tab;
        observedError = error;
        observedStack = stackTrace;
      },
    );
    addTearDown(cubit.close);
    cubit.changeTab(MainTab.cart.index);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.index, MainTab.cart.index);
    expect(observedTab, MainTab.cart);
    expect(observedError, isA<StateError>());
    expect(observedStack, isNotNull);
  });
}
