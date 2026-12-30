import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/shared/widgets/admin_directory_page_layout.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';

void main() {
  testWidgets('a regular desktop canvas shows complete directory rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminPageFrame(
            child: AdminDirectoryPageLayout(
              sections: const [SizedBox(height: 100)],
              directory: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 1,
                  mainAxisExtent: 360,
                  mainAxisSpacing: AppSpacing.md,
                ),
                itemCount: 2,
                itemBuilder: (context, index) =>
                    SizedBox.expand(key: Key('directory-card-$index')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final directory = tester.getRect(find.byType(GridView));
    final lastCard = tester.getRect(find.byKey(const Key('directory-card-1')));
    expect(lastCard.bottom, lessThanOrEqualTo(directory.bottom));
    expect(tester.takeException(), isNull);
  });
}
