import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';

import 'golden_harness.dart';

import 'package:admin_app/features/visual_editor/data/visual_editor_repository.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/features/visual_editor/domain/design_contract.dart';
import 'package:admin_app/features/visual_editor/domain/design_document_codec.dart';
import 'package:admin_app/features/visual_editor/domain/design_document_merge.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/pages/visual_editor_page.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/preview_panel.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/studio_single_row_toolbar.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_right_inspector.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// مستودع زائف مستقل: لا يلمس شبكة، ويجعل التهيئة تنجح فورًا.
class _FakeVisualEditorRepository extends VisualEditorRepository {
  _FakeVisualEditorRepository({this.rejectPublish = false});

  final bool rejectPublish;
  int saveCalls = 0;
  final List<Map<String, dynamic>> publishedDocuments = [];
  Map<String, dynamic>? draft;

  @override
  Future<EditorDraft?> loadDraft() async => null;

  @override
  Future<PageSaveResult> saveDraft(
    Map<String, List<EditableComponent>> componentsByPage, {
    DesignTheme theme = DesignTheme.none,
    Map<String, int> knownRevisions = const {},
    bool force = false,
  }) async {
    saveCalls++;
    draft = DesignDocumentMerge.withPages(
      base: draft,
      pages: componentsByPage,
      theme: theme,
    );
    return PageSaveResult(
      savedRevisions: {
        for (var i = 0; i < componentsByPage.keys.length; i++)
          componentsByPage.keys.elementAt(i): i + 1,
      },
      savedAt: DateTime(2026, 1, 1),
    );
  }

  @override
  Future<PublishedVersionInfo> publishPages({
    required Set<String> pageIds,
    Map<String, int> knownRevisions = const {},
    bool force = false,
    String? name,
    String? note,
  }) => publishDesign(
    DesignDocumentMerge.publishedWithPages(
      publishedBase: null,
      draft: draft,
      pageIds: pageIds,
    ),
    name: name,
    note: note,
  );

  @override
  Future<PublishedVersionInfo> publishDesign(
    Map<String, dynamic> designDocument, {
    String? name,
    String? note,
  }) async {
    if (rejectPublish) {
      throw StateError('missing permission: design.publish');
    }
    publishedDocuments.add(designDocument);
    return PublishedVersionInfo(
      id: 'version-1',
      versionNumber: 1,
      publishedAt: DateTime(2026, 1, 2),
      schemaVersion: 2,
    );
  }

  @override
  Future<List<PublishedVersionInfo>> listVersions({int limit = 30}) async => [
    PublishedVersionInfo(
      id: 'version-1',
      versionNumber: 1,
      publishedAt: DateTime(2026, 1, 2),
      schemaVersion: 2,
    ),
  ];

  @override
  Future<Map<String, dynamic>?> getVersionDocument(String versionId) async =>
      null;

  @override
  Future<PublishedVersionInfo> restoreVersion(String versionId) async =>
      PublishedVersionInfo(
        id: 'version-2',
        versionNumber: 2,
        publishedAt: DateTime(2026, 1, 3),
        schemaVersion: 2,
      );

  @override
  Future<List<DesignTemplateInfo>> listTemplates() async => const [];

  @override
  Future<Map<String, dynamic>?> getTemplateDocument(String templateId) async =>
      null;

  @override
  Future<DesignTemplateInfo> saveTemplate({
    String? id,
    required String name,
    required Map<String, dynamic> document,
  }) async => DesignTemplateInfo(
    id: id ?? 'template-1',
    name: name,
    schemaVersion: 2,
    updatedAt: DateTime(2026, 1, 3),
  );

  @override
  Future<void> deleteTemplate(String templateId) async {}

  @override
  Future<void> discardDraft() async {}
}

/// اختبار توزيع واجهة المحرر: شريط أدوات واحد علوي، ثم لوحة الطبقات
/// والمسرح والمفتش في العرض العريض، وأزرار طافية في العرض الضيق — بلا قصّ.
VisualEditorPage _page({bool canPublish = true}) {
  return VisualEditorPage(
    cubit: VisualEditorCubit(repository: _FakeVisualEditorRepository()),
    canPublish: canPublish,
  );
}

Future<void> _pumpAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
      home: SizedBox(
        width: size.width,
        height: size.height,
        child: Scaffold(body: _page()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadGoldenFonts);
  testWidgets(
    'edit a real label, save, change it again and publish only that page',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _FakeVisualEditorRepository();
      final editor = VisualEditorCubit(repository: repository);
      addTearDown(editor.close);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ar'), Locale('en')],
          home: Scaffold(body: VisualEditorPage(cubit: editor)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-tool-pages')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-choice-cart')));
      await tester.pumpAndSettle();
      final arabic = find.descendant(
        of: find.byType(VisualEditorRightInspector),
        matching: find.byWidgetPredicate(
          (w) => w is TextField && w.textDirection == TextDirection.rtl,
        ),
      );
      expect(arabic, findsOneWidget);
      await tester.enterText(arabic, 'سلتي');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(PreviewPanel),
          matching: find.text('سلتي'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('studio-tool-save')));
      await tester.pumpAndSettle();
      expect(repository.saveCalls, 1);
      expect(repository.publishedDocuments, isEmpty);
      expect(editor.state.isDirty, isFalse);
      await tester.enterText(arabic, 'سلة الطلبات');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-tool-publish')));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)).first,
        'Cart version',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: dialog, matching: find.text(S.visualEditorPublish)),
      );
      await tester.pumpAndSettle();
      expect(repository.saveCalls, 2);
      final document = repository.publishedDocuments.single;
      // The Customer cart widget test renders this same published document.
      expect(
        document,
        jsonDecode(
          File('test/fixtures/published_cart.json').readAsStringSync(),
        ),
      );
      expect(DesignDocumentCodec.validate(document), isNull);
      final result = DesignDocumentCodec.parseDocument(document);
      expect(result.keys, ['cart']);
      final label = result['cart']!.singleWhere(
        (n) => n.componentId == 'cart_label_cart',
      );
      expect(label.properties['text_ar'], 'سلة الطلبات');
      expect(label.properties['text_en'], 'Cart');
      expect(find.text(S.visualEditorPublishSuccess), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final (width, height, language, dark, scale) in [
    (1440, 900, AppLanguage.arabic, false, 1.0),
    (1152, 800, AppLanguage.english, true, 1.0),
    (360, 800, AppLanguage.arabic, false, 1.0),
    (320, 640, AppLanguage.english, true, 1.4),
  ]) {
    testWidgets('studio $width × $height $language dark=$dark scale=$scale', (
      tester,
    ) async {
      AppLocale.instance.debugSet(language);
      addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
      tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final cubit = VisualEditorCubit(
        repository: _FakeVisualEditorRepository(),
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? ThemeClass.dark() : ThemeClass.light(),
            locale: AppLocale.instance.locale,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(body: VisualEditorPage(cubit: cubit)),
          ),
        ),
      );
      Future<void> check(String step) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        const directory = String.fromEnvironment('EDITOR_CAPTURE_DIR');
        if (directory.isEmpty) return;
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final frame = await boundary.toImage();
          final png = await frame.toByteData(format: ui.ImageByteFormat.png);
          frame.dispose();
          await File('$directory/studio-$width-$step.png')
              .writeAsBytes(png!.buffer.asUint8List());
        });
      }

      await check('home');
      expect(
        find.byKey(const ValueKey('studio-tool-publish')).hitTestable(),
        findsOneWidget,
      );
      if (width < 600) {
        await tester.tap(find.byTooltip(S.visualEditorLayers));
        await tester.pumpAndSettle();
        final search = cubit.state
            .getComponentsForPage('home')
            .firstWhere((node) => node.componentType == 'searchBar');
        await tester.tap(find.byKey(ValueKey(search.componentId)));
        await check('search');
      }
      expect(find.text(S.inspectorSearchHint), findsOneWidget);
      expect(find.byKey(const ValueKey('inspector-all-pad')), findsNothing);
      expect(find.byType(Slider), findsNothing);
      Future<void> tapControl(String id) async {
        final control = find.byKey(ValueKey(id));
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tapControl('inspector-toggle-spacing');
      final padding = find.descendant(
        of: find.byKey(const ValueKey('inspector-all-pad')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(padding);
      await tester.enterText(padding, '١٢');
      await check('spacing');
      for (final side in ['Top', 'Bottom', 'Left', 'Right']) {
        expect(cubit.state.selectedComponent!.properties['pad$side'], 12);
      }
      final increase = find.descendant(
        of: find.byKey(const ValueKey('inspector-all-pad')),
        matching: find.byTooltip(S.inspectorIncrease),
      );
      await tester.ensureVisible(increase);
      await tester.tap(increase);
      await tester.pumpAndSettle();
      expect(cubit.state.selectedComponent!.properties['padLeft'], 13);
      cubit.undo();
      await tester.pumpAndSettle();
      expect(cubit.state.selectedComponent!.properties['padLeft'], 12);
      await tapControl('inspector-split-pad');
      final left = find.descendant(
        of: find.byKey(const ValueKey('inspector-side-padLeft')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(left);
      await tester.enterText(left, '18');
      await tester.pumpAndSettle();
      expect(cubit.state.selectedComponent!.properties['padLeft'], 18);
      expect(cubit.state.selectedComponent!.properties['padRight'], 12);
      await tapControl('inspector-toggle-spacing');
      await tapControl('inspector-toggle-spacing');
      expect(tester.widget<TextField>(left).controller!.text, '18');
      cubit.undo();
      await tester.pumpAndSettle();
      expect(cubit.state.selectedComponent!.properties['padLeft'], 12);
      cubit.undo();
      await tester.pumpAndSettle();
      for (final side in ['Top', 'Bottom', 'Left', 'Right']) {
        expect(cubit.state.selectedComponent!.properties['pad$side'], isNull);
      }
      await tapControl('inspector-toggle-spacing');
      await tapControl('inspector-toggle-colors');
      await tester.ensureVisible(find.byType(Slider));
      await check('colors');
      await tester.tap(find.byType(Slider));
      await tester.pumpAndSettle();
      expect(
        cubit.state.selectedComponent!.properties['opacity'],
        closeTo(.5, .03),
      );
      cubit.undo();
      await tester.pumpAndSettle();
      await tapControl('inspector-toggle-colors');
      await tapControl('inspector-toggle-border');
      await tapControl('inspector-split-radius');
      await tester.ensureVisible(
        find.byKey(const ValueKey('inspector-side-radiusBR')),
      );
      await check('corners');
      if (width < 600) {
        await tester.tap(find.byTooltip(S.visualEditorLayers));
        await check('layers');
        await tester.tap(find.byKey(const ValueKey('home_header_0')));
        await check('inspector');
        expect(find.byType(VisualEditorRightInspector), findsOneWidget);
        await tester.tap(find.byTooltip(S.studioPreview));
        await check('preview');
      }
      await tester.tap(find.byKey(const ValueKey('studio-tool-pages')));
      await check('picker');
      await tester.enterText(find.byType(TextField).last, 'see_all_products');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('studio-choice-see_all_products')),
      );
      await check('products');
      expect(cubit.state.previewPageId, 'see_all_products');
      if (width < 600) {
        await tester.tap(find.byTooltip(S.visualEditorLayers));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const ValueKey('studio-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'text');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-choice-text')));
      await tester.pumpAndSettle();
      expect(cubit.state.selectedComponent?.componentType, 'text');
      final text = find.descendant(
        of: find.byType(VisualEditorRightInspector),
        matching: find.byWidgetPredicate(
          (w) => w is TextField && w.textDirection == TextDirection.rtl,
        ),
      );
      await tester.enterText(text, 'اختيارات اليوم');
      await tester.pumpAndSettle();
      expect(
        cubit.state.selectedComponent?.properties['text_ar'],
        'اختيارات اليوم',
      );
      if (width < 600) {
        await tester.tap(find.byTooltip(S.studioPreview));
        await tester.pumpAndSettle();
      }
      expect(
        find.descendant(
          of: find.byType(PreviewPanel),
          matching: find.text('اختيارات اليوم'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('each editable screen opens its own preview and properties', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final editor = VisualEditorCubit(repository: _FakeVisualEditorRepository());
    addTearDown(editor.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ar'), Locale('en')],
        home: Scaffold(body: VisualEditorPage(cubit: editor)),
      ),
    );
    await tester.pumpAndSettle();
    for (final page in EditorPages.pages.where((page) => page.isEditable)) {
      editor.loadPage(page.pageId);
      await tester.pumpAndSettle();
      expect(editor.state.previewPageId, page.pageId);
      expect(find.byType(PreviewPanel), findsOneWidget);
      if (editor.state.selectedComponent != null) {
        expect(editor.state.selectedComponent!.pageId, page.pageId);
      }
      expect(tester.takeException(), isNull, reason: page.pageId);
    }
    expect(editor.state.isDirty, isFalse);
  });
  testWidgets('العرض العريض: شريط الأدوات واللوحات والمعاينة كلها موجودة', (
    tester,
  ) async {
    await _pumpAt(tester, const Size(1400, 900));

    // شريط الأدوات العلوي بحتوائه كاملًا.
    expect(find.byType(StudioSingleRowToolbar), findsOneWidget);
    expect(find.text(S.studioTitle), findsOneWidget);
    expect(find.text(S.visualEditorPublish), findsOneWidget);
    expect(find.byTooltip(S.visualEditorPreviewLanguage), findsOneWidget);
    expect(find.byTooltip(S.visualEditorPreviewTheme), findsOneWidget);
    // المنتصف: المعاينة الحيّة.
    expect(find.byType(PreviewPanel), findsOneWidget);
    // لوحة الطبقات والمفتش على الأطراف.
    expect(find.text(S.visualEditorLayers), findsOneWidget);
    expect(find.byType(VisualEditorRightInspector), findsOneWidget);
  });

  testWidgets('حساب محرر التصميم لا ينشر بلا صلاحية النشر', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeVisualEditorRepository(rejectPublish: true);
    final cubit = VisualEditorCubit(repository: repository);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
        home: Scaffold(body: VisualEditorPage(cubit: cubit, canPublish: false)),
      ),
    );
    await tester.pumpAndSettle();

    final publishButton = tester.widget<TextButton>(
      find.descendant(
        of: find.byKey(const ValueKey('studio-tool-publish')),
        matching: find.byType(TextButton),
      ),
    );
    expect(publishButton.onPressed, isNull);
    expect(repository.publishedDocuments, isEmpty);
  });

  testWidgets('العرض المتوسط: نفس التوزيع الثلاثي بأعمدة أضيق', (tester) async {
    await _pumpAt(tester, const Size(1024, 800));
    expect(find.byType(StudioSingleRowToolbar), findsOneWidget);
    expect(find.text(S.studioTitle), findsOneWidget);
    expect(find.byType(PreviewPanel), findsOneWidget);
    // اللوحات طافية في العرض المتوسط: خصائص تظهر بعد فتحها.
    expect(find.byTooltip(S.visualEditorProperties), findsOneWidget);
    await tester.tap(find.byTooltip(S.visualEditorProperties));
    await tester.pumpAndSettle();
    expect(find.byType(VisualEditorRightInspector), findsOneWidget);
  });

  testWidgets('العرض الضيق: المعاينة وأزرار اللوحات الطافية', (tester) async {
    await _pumpAt(tester, const Size(600, 800));
    // المعاينة موجودة والشريط الأفقي يبقى (كل الأدوات لا تُفقد).
    expect(find.byType(PreviewPanel), findsOneWidget);
    expect(find.byType(StudioSingleRowToolbar), findsOneWidget);
    // أدوات المعاينة نفسها تبقى متاحة في الشريط الضيق.
    expect(find.byTooltip(S.visualEditorPreviewLanguage), findsOneWidget);
    expect(find.byTooltip(S.visualEditorPreviewTheme), findsOneWidget);
    // أزرار اللوحات الطافية للطبقات والخصائص.
    expect(find.byTooltip(S.visualEditorLayers), findsOneWidget);
    expect(find.byTooltip(S.visualEditorProperties), findsOneWidget);
  });

  testWidgets('لوحة الطبقات تفتح في العرض الضيق وتغلق الخصائص', (tester) async {
    ComponentRegistry.initialize();
    await _pumpAt(tester, const Size(600, 800));

    await tester.tap(find.byTooltip(S.visualEditorLayers));
    await tester.pumpAndSettle();
    // اللوحة الطافية مفتوحة تعرض شريط بحثها فوق المسرح.
    expect(find.text(S.studioFindLayer), findsOneWidget);
  });
}
