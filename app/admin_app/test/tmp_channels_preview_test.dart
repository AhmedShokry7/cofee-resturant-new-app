import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/dashboard/domain/entities/admin_dashboard_channel_slice.dart';
import 'package:admin_app/features/dashboard/domain/entities/admin_dashboard_metrics.dart';
import 'package:admin_app/features/dashboard/presentation/widgets/dashboard_channels_card.dart';
import 'package:admin_app/shared/widgets/admin_panel_row.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/core/theme/theme_class.dart';

Future<void> _loadFonts() async {
  final loader = FontLoader('IBM Plex Sans Arabic');
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-$name.ttf'));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadFonts);
  testWidgets('channel card grows with taller neighbor', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    tester.view.physicalSize = const Size(1500, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final metrics = AdminDashboardMetrics(
      channels: <AdminDashboardChannelSlice>[
        AdminDashboardChannelSlice(channel: 'pickup', orders: 3, revenue: 150),
        AdminDashboardChannelSlice(channel: 'dine_in', orders: 1, revenue: 50),
        AdminDashboardChannelSlice(
          channel: 'delivery',
          orders: 4,
          revenue: 100,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 1400,
              child: RepaintBoundary(
                key: const ValueKey('shot'),
                child: AdminPanelRow(
                  equalHeights: true,
                  children: [
                    DashboardChannelsCard(metrics: metrics),
                    const AdminSectionCard(
                      title: 'Tall neighbor',
                      child: SizedBox(height: 570),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('C:/Users/Ahmed/AppData/Local/Temp/channels_large.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
