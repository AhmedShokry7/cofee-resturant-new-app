import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cached_network_image/cached_network_image.dart';

import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_avatar_image.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('a storage path never becomes a broken request', (tester) async {
    // `identity.profiles.avatar_url` holds a path inside the private avatars
    // bucket; the dashboard must show the placeholder instead of fetching it.
    await tester.pumpWidget(
      wrap(const AdminAvatarImage(url: 'a1b2-c3d4/avatar.jpg')),
    );

    expect(find.byIcon(AppIcons.user), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty or missing value shows the placeholder', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const AdminAvatarImage()));
    expect(find.byIcon(AppIcons.user), findsOneWidget);

    await tester.pumpWidget(wrap(const AdminAvatarImage(url: '   ')));
    expect(find.byIcon(AppIcons.user), findsOneWidget);
  });

  testWidgets('a fetched photo fills the circle like the customer app', (
    tester,
  ) async {
    // Same rendering as the customer app's profile photo: a CircleAvatar
    // background image, whose cover fit fills the circle instead of
    // letterboxing a wide photo into bands above and below.
    await tester.pumpWidget(
      wrap(
        const AdminAvatarImage(
          url: 'https://example.invalid/avatar.jpg',
          size: 44,
        ),
      ),
    );
    await tester.pump();

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundImage, isA<CachedNetworkImageProvider>());
    expect(avatar.radius, 22);
  });

  testWidgets('the circle keeps the size the caller asked for', (tester) async {
    await tester.pumpWidget(wrap(const AdminAvatarImage(url: null, size: 32)));
    final size = tester.getSize(find.byType(AdminAvatarImage));
    expect(size.width, 32);
    expect(size.height, 32);
  });
}
