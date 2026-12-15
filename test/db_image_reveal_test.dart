import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/shared/widgets/db_image_network_cached_impl.dart';

void main() {
  final png = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/bZcAAAAASUVORK5CYII=',
    ),
  );

  testWidgets('newly decoded image reveals without changing its geometry', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 128,
            height: 96,
            child: DbImageReveal(
              image: MemoryImage(png),
              alreadyDecoded: false,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
    final box = find.byType(DbImageReveal);
    expect(tester.getSize(box), const Size(128, 96));
    final reveal = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(reveal.duration, const Duration(milliseconds: 180));
    expect(reveal.opacity, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getSize(box), const Size(128, 96));
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );
  });

  testWidgets('decoded cache hits and reduced motion paint immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: DesignMotionScope(
            preset: DesignMotionPreset.standard,
            child: Scaffold(
              body: SizedBox(
                width: 128,
                height: 96,
                child: DbImageReveal(
                  image: MemoryImage(png),
                  alreadyDecoded: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final reveal = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(reveal.duration, Duration.zero);
    expect(reveal.opacity, 1);
    expect(tester.getSize(find.byType(DbImageReveal)), const Size(128, 96));
  });

  testWidgets('memory cached image does not replay its reveal', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 128,
          height: 96,
          child: DbImageReveal(image: MemoryImage(png), alreadyDecoded: true),
        ),
      ),
    );
    final reveal = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(reveal.duration, Duration.zero);
    expect(reveal.opacity, 1);
  });

  testWidgets('DbImage decodes at physical layout dimensions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 3),
          child: Scaffold(
            body: SizedBox(
              width: 100,
              height: 50,
              child: DbImage(
                image:
                    '${AppConfig.supabaseUrl}/storage/v1/object/public/test/photo.jpg',
              ),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<DbCachedNetworkImage>(
      find.byType(DbCachedNetworkImage),
    );
    expect(image.memCacheWidth, 300);
    expect(image.memCacheHeight, 150);
  });
}
