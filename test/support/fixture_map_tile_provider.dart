import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Small generated street tile used by offline Customer route renders.
/// It never opens an HTTP client or resolves a hosted map URL.
class FixtureMapTileProvider extends TileProvider {
  FixtureMapTileProvider._(this._pngBytes);

  final Uint8List _pngBytes;

  static Future<FixtureMapTileProvider> create() async {
    const size = 256.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      const ui.Rect.fromLTWH(0, 0, size, size),
    );
    canvas.drawColor(const ui.Color(0xffe8eee2), ui.BlendMode.src);

    final park = ui.Paint()..color = const ui.Color(0xffd4e4c9);
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        const ui.Rect.fromLTWH(18, 24, 75, 54),
        const ui.Radius.circular(12),
      ),
      park,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(
        const ui.Rect.fromLTWH(158, 166, 78, 61),
        const ui.Radius.circular(12),
      ),
      park,
    );

    final river = ui.Path()
      ..moveTo(-15, 196)
      ..cubicTo(46, 150, 63, 223, 122, 175)
      ..cubicTo(177, 127, 206, 153, 275, 89);
    canvas.drawPath(
      river,
      ui.Paint()
        ..color = const ui.Color(0xffb9d9df)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = ui.StrokeCap.round,
    );

    final localRoads = ui.Paint()
      ..color = const ui.Color(0xfffbfaf5)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = ui.StrokeCap.round;
    for (final x in [112.0, 145.0, 220.0]) {
      canvas.drawLine(
        ui.Offset(x, -8),
        ui.Offset(x - 28, size + 8),
        localRoads,
      );
    }
    for (final y in [92.0, 132.0, 238.0]) {
      canvas.drawLine(
        ui.Offset(-8, y),
        ui.Offset(size + 8, y + 12),
        localRoads,
      );
    }
    final mainRoad = ui.Paint()
      ..color = const ui.Color(0xfffffff9)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = ui.StrokeCap.round;
    canvas.drawLine(
      const ui.Offset(22, 256),
      const ui.Offset(198, 0),
      mainRoad,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return FixtureMapTileProvider._(
      Uint8List.fromList(data!.buffer.asUint8List()),
    );
  }

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_pngBytes);
}
