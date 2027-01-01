import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:admin_app/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:admin_app/features/auth/presentation/bloc/auth_event.dart';
import 'package:admin_app/features/auth/presentation/bloc/auth_state.dart';
import 'package:admin_app/main.dart' as app;
import 'package:admin_app/features/catalog/presentation/widgets/product_card_image.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_product_cubit.dart';
import 'package:admin_app/features/dashboard/presentation/manager/admin_dashboard_state.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_product_state.dart';
import 'package:admin_app/features/catalog/presentation/manager/admin_category_state.dart';
import 'package:admin_app/features/customers/presentation/manager/admin_customer_state.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_inventory_state.dart';
import 'package:admin_app/features/inventory/presentation/manager/admin_stock_movements_state.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_desktop_layout.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_mobile_layout.dart';
import 'package:admin_app/features/shell/presentation/models/admin_shell_layout_data.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

// Start the real app. Record numeric timings only, never auth payloads.
Future<void> main() => profileWindows(app.main);

Future<void> profileWindows(Future<void> Function() launch) async {
  final timer = Stopwatch()..start();
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final output = File('${Directory.systemTemp.path}/admin-profile-$pid.jsonl');
  void record(String phase, [Map<String, Object> data = const {}]) {
    output.writeAsStringSync(
      '${jsonEncode({'event': phase, 'ms': timer.elapsedMilliseconds, 'rss': ProcessInfo.currentRss, ...data})}\n',
      mode: FileMode.append,
    );
  }

  final observer = _Observer((phase) => record(phase));
  Bloc.observer = observer;
  final frames = <ui.FrameTiming>[];
  binding.addTimingsCallback(frames.addAll);
  unawaited(
    binding.waitUntilFirstFrameRasterized.then((_) => record('firstRaster')),
  );
  Timer.periodic(const Duration(seconds: 3), (_) {
    if (frames.isEmpty) return;
    record('frames', {
      'ui': [for (final f in frames) f.buildDuration.inMicroseconds],
      'raster': [for (final f in frames) f.rasterDuration.inMicroseconds],
    });
    frames.clear();
  });
  await launch();
  if (Platform.environment['ADMIN_PROFILE_NAVIGATION'] != '1') return;
  await binding.waitUntilFirstFrameRasterized;
  record('navigationEnabled');
  AdminShellLayoutData? layout(Element element) {
    final widget = element.widget;
    if (widget is AdminDesktopLayout) return widget.data;
    if (widget is AdminMobileLayout) return widget.data;
    AdminShellLayoutData? result;
    element.visitChildren((child) {
      result ??= layout(child);
    });
    return result;
  }

  for (var attempt = 0; attempt < 150; attempt++) {
    if (layout(binding.rootElement!) != null) break;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await Future<void>.delayed(const Duration(milliseconds: 3200));
  if (layout(binding.rootElement!) == null) {
    record('blocked');
    return;
  }
  record('start');
  if (Platform.environment['ADMIN_PROFILE_SCROLL'] == '1') {
    final data = layout(binding.rootElement!)!;
    if (!data.destinations.any((d) => d.id == 'products')) {
      record('blocked');
      return;
    }
    data.onSelected('products');
    await binding.endOfFrame;
    await Future<void>.delayed(const Duration(seconds: 4));
    final catalog = observer.catalog;
    if (catalog == null || catalog.isClosed) {
      record('blocked');
      return;
    }
    // Pin the loaded page count before comparing eager and lazy layouts.
    for (var i = 0; i < 3 && catalog.state.hasMore; i++) {
      await catalog.loadMore();
      await binding.endOfFrame;
    }
    await Future<void>.delayed(const Duration(seconds: 3));
    final dimensions = <String>[];
    ScrollPosition? position;
    void inspect(Element element) {
      if (element.widget is ProductCardImage) {
        position ??= Scrollable.maybeOf(element)?.position;
        final pixels =
            (element.size!.width * MediaQuery.devicePixelRatioOf(element))
                .ceil();
        void images(Element child) {
          final raw = child.widget;
          if (raw is RawImage && raw.image != null) {
            dimensions.add('$pixels/${raw.image!.width}/${raw.image!.height}');
          }
          child.visitChildren(images);
        }

        element.visitChildren(images);
        return;
      }
      element.visitChildren(inspect);
    }

    inspect(binding.rootElement!);
    final scroll = position;
    record('images', {
      'loaded': catalog.state.products.length,
      'dimensions': dimensions,
      'bytes': PaintingBinding.instance.imageCache.currentSizeBytes,
    });
    if (scroll == null || scroll.maxScrollExtent <= 0) {
      record('blocked');
      return;
    }
    for (var i = 0; i < 3; i++) {
      for (final offset in [
        scroll.maxScrollExtent.clamp(0.0, 3200.0).toDouble(),
        0.0,
      ]) {
        await scroll.animateTo(
          offset,
          duration: const Duration(seconds: 2),
          curve: Curves.linear,
        );
      }
      record('scrolled', {
        'loaded': catalog.state.products.length,
        'bytes': PaintingBinding.instance.imageCache.currentSizeBytes,
      });
    }
    await Future<void>.delayed(const Duration(seconds: 4));
    record('complete');
    return;
  }
  if (Platform.environment['ADMIN_PROFILE_SEARCH'] == '1') {
    final data = layout(binding.rootElement!)!;
    if (!data.destinations.any((d) => d.id == 'products')) {
      record('blocked');
      return;
    }
    data.onSelected('products');
    await binding.endOfFrame;
    await Future<void>.delayed(const Duration(seconds: 3));
    for (var i = 0; i < 5; i++) {
      final controller = layout(binding.rootElement!)!.searchController;
      record('query');
      controller.update('profile-fixture-$i');
      await Future<void>.delayed(const Duration(seconds: 2));
      record('clear');
      controller.clear();
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    record('complete');
    return;
  }
  for (var round = 0; round < 3; round++) {
    for (final id in [
      'products',
      'customers',
      'inventory',
      'stockMovements',
      'categories',
      'more',
      'dashboard',
    ]) {
      final data = layout(binding.rootElement!);
      if (data == null || !data.destinations.any((d) => d.id == id)) continue;
      final watch = Stopwatch()..start();
      data.onSelected(id);
      await binding.endOfFrame;
      final us = watch.elapsedMicroseconds;
      if (layout(binding.rootElement!)?.selectedId == id) {
        record(id, {'us': us, 'round': round});
      }
      await Future<void>.delayed(const Duration(milliseconds: 1400));
    }
    record('round');
  }
  await Future<void>.delayed(const Duration(seconds: 4));
  record('complete');
}

class _Observer extends BlocObserver {
  AdminProductCubit? catalog;
  _Observer(this.record);
  final void Function(String) record;

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    if (event is AuthSignInSubmitted) record('submit');
    super.onEvent(bloc, event);
  }

  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    final next = change.nextState;
    if (bloc is AdminProductCubit) catalog = bloc;
    if (next is AdminDashboardState) record('dashboard.${next.status.name}');
    if (next is AdminCustomerState) record('customers.${next.status.name}');
    if (next is AdminInventoryState) record('inventory.${next.status.name}');
    if (next is AdminStockMovementsState) {
      record('stockMovements.${next.status.name}');
    }
    if (next is AdminCategoryState) record('categories.${next.status.name}');
    if (next is AdminProductState) record('products.${next.status.name}');
    if (bloc is! AuthBloc) return;
    if (next is AuthSignedIn || (next is AuthSignedOut && !next.isSubmitting)) {
      final phase = next is AuthSignedIn ? 'signedIn' : 'login';
      record(phase);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => record('${phase}Frame'),
      );
    }
  }
}
