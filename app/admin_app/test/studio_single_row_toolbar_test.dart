import 'package:admin_app/features/visual_editor/data/visual_editor_repository.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/preview_panel.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/studio_canvas.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/studio_single_row_toolbar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository implements VisualEditorRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final direction in TextDirection.values) {
    for (final width in [390.0, 1024.0, 1440.0, 1920.0]) {
      testWidgets('single row at $width in $direction', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final cubit = VisualEditorCubit(repository: _Repository());
        addTearDown(cubit.close);
        PreviewDevice? selectedDevice;
        String? selectedPage;
        bool? selectedMode;
        var assistantOpened = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: Column(
                  children: [
                    StudioSingleRowToolbar(
                      state: cubit.state,
                      cubit: cubit,
                      canPublish: false,
                      imagePermissions: const {},
                      saving: false,
                      saved: false,
                      onSave: () {},
                      onOpenAssistant: () => assistantOpened = true,
                      onPageChanged: (v) => selectedPage = v,
                    ),
                    Expanded(
                      child: StudioCanvas(
                        state: cubit.state,
                        cubit: cubit,
                        device: PreviewDevice.phone,
                        interactive: false,
                        reloadToken: 0,
                        onDevice: (v) => selectedDevice = v,
                        onInteractive: (v) => selectedMode = v,
                        onReload: () {},
                        onSelection: (_) {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        const ids = ['pages', 'more', 'save', 'publish'];
        for (final id in ids) {
          expect(
            find.byKey(ValueKey('studio-tool-$id')).hitTestable(),
            findsOneWidget,
          );
        }
        final centers = [
          for (final id in ids)
            tester.getCenter(find.byKey(ValueKey('studio-tool-$id'))),
        ];
        for (var i = 1; i < centers.length; i++) {
          expect(centers[i].dy, closeTo(centers.first.dy, 0.1));
          expect(
            direction == TextDirection.rtl
                ? centers[i].dx < centers[i - 1].dx
                : centers[i].dx > centers[i - 1].dx,
            isTrue,
          );
        }
        final publish = find.descendant(
          of: find.byKey(const ValueKey('studio-tool-publish')),
          matching: find.byType(TextButton),
        );
        expect(tester.widget<TextButton>(publish).onPressed, isNull);
        await tester.tap(find.byKey(const ValueKey('studio-tool-more')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.adminAssistantOpen));
        await tester.pumpAndSettle();
        expect(assistantOpened, isTrue);
        await tester.tap(find.byTooltip(S.studioDevice));
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .text(
                S.studioName(
                  PreviewDevice.phoneSmall.name,
                  PreviewDevice.phoneSmall.label,
                ),
              )
              .last,
        );
        await tester.pumpAndSettle();
        expect(selectedDevice, PreviewDevice.phoneSmall);
        await tester.tap(find.byKey(const ValueKey('studio-tool-pages')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('studio-choice-categories')),
        );
        await tester.pumpAndSettle();
        expect(selectedPage, 'categories');
        await tester.tap(find.byTooltip(S.studioPreview));
        await tester.pumpAndSettle();
        expect(selectedMode, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
