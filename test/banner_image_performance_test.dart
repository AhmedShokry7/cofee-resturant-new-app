import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/banner_image.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

void main() {
  const banner = BannerModel(id: 'banner-1', image: '');

  testWidgets('home banner decode target follows physical slot pixels', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 576);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 192), devicePixelRatio: 3),
          child: const SizedBox(
            width: 360,
            height: 192,
            child: BannerImage(banner: banner),
          ),
        ),
      ),
    );

    final image = tester.widget<DbImage>(find.byType(DbImage));
    expect(image.memCacheWidth, 1080);
    expect(image.memCacheHeight, 576);
  });

  testWidgets('large banner decode hints stay capped', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(6000, 384);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(3000, 192),
            devicePixelRatio: 2,
          ),
          child: const SizedBox(
            width: 3000,
            height: 192,
            child: BannerImage(banner: banner),
          ),
        ),
      ),
    );

    final image = tester.widget<DbImage>(find.byType(DbImage));
    expect(image.memCacheWidth, 4096);
    expect(image.memCacheHeight, 384);
  });
}
