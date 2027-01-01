import 'package:admin_app/features/visual_editor/presentation/widgets/source_editor_dialog.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_toolbar.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/studio_dialog_widgets.dart';
import 'package:admin_app/features/visual_editor/data/visual_editor_repository.dart';
import 'package:admin_app/features/visual_editor/domain/design_contract.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/presentation/pages/visual_editor_page.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/templates_dialog.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/theme_studio_dialog.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';

/// رفض النشر كان يُكتب في الحالة ولا يُعرض: الشاشة تبقى جاهزة والقشرة لا
/// تقرأ إلا خطأ الحالة الكامل، فيضغط الموظف «نشر» ولا يعرف السبب أبدًا.
class _RejectingRepository extends VisualEditorRepository {
  _RejectingRepository(this.error);

  final String error;
  final versions = <PublishedVersionInfo>[];
  final Map<String, Map<String, dynamic>> templates = {};
  final Map<String, DesignThemePresetInfo> themePresets = {};
  final List<String> restoredVersionIds = [];
  final List<String> modernApprovalNotes = [];

  @override
  Future<EditorDraft?> loadDraft() async => null;

  @override
  Future<PageSaveResult> saveDraft(
    Map<String, List<EditableComponent>> componentsByPage, {
    DesignTheme theme = DesignTheme.none,
    Map<String, int> knownRevisions = const {},
    bool force = false,
  }) async =>
      PageSaveResult(savedRevisions: const {}, savedAt: DateTime(2026, 1, 1));

  @override
  Future<PublishedVersionInfo> publishDesign(
    Map<String, dynamic> designDocument, {
    String? name,
    String? note,
  }) async => throw StateError('design document cannot be published: $error');

  @override
  Future<PublishedVersionInfo> publishPages({
    required Set<String> pageIds,
    Map<String, int> knownRevisions = const {},
    bool force = false,
    String? name,
    String? note,
  }) async => throw StateError('design document cannot be published: $error');

  @override
  Future<List<PublishedVersionInfo>> listVersions({int limit = 30}) async =>
      versions;

  @override
  Future<Map<String, dynamic>?> getVersionDocument(String versionId) async =>
      null;

  @override
  Future<PublishedVersionInfo> restoreVersion(String versionId) async {
    restoredVersionIds.add(versionId);
    return PublishedVersionInfo(
      id: 'restored-version',
      versionNumber: 12,
      publishedAt: DateTime(2026, 12, 7),
      schemaVersion: 3,
    );
  }

  @override
  Future<void> updateVersionDetails(
    String versionId,
    String? name,
    String? note,
  ) async {}

  @override
  Future<void> deleteVersion(String versionId) async {}

  @override
  Future<List<DesignTemplateInfo>> listTemplates() async => [
    for (final entry in templates.entries)
      DesignTemplateInfo(
        id: entry.key,
        name: entry.value['name'] as String,
        schemaVersion: entry.value['schema_version'] as int,
      ),
  ];

  @override
  Future<Map<String, dynamic>?> getTemplateDocument(String templateId) async =>
      templates[templateId]?['document'] as Map<String, dynamic>?;

  @override
  Future<DesignTemplateInfo> saveTemplate({
    String? id,
    required String name,
    required Map<String, dynamic> document,
  }) async {
    final id = 'theme-${templates.length + 1}';
    templates[id] = {
      'name': name,
      'schema_version': document['schema_version'] as int,
      'document': document,
    };
    return DesignTemplateInfo(
      id: id,
      name: name,
      schemaVersion: document['schema_version'] as int,
    );
  }

  @override
  Future<void> deleteTemplate(String templateId) async {
    templates.remove(templateId);
  }

  @override
  Future<List<DesignThemePresetInfo>> listThemePresets() async =>
      themePresets.values.toList(growable: false);

  @override
  Future<DesignThemePresetInfo> saveThemePreset({
    String? id,
    required String name,
    required DesignTheme theme,
  }) async {
    final preset = DesignThemePresetInfo(
      id: id ?? 'theme-${themePresets.length + 1}',
      name: name,
      theme: theme,
      schemaVersion: theme.requiresV3 ? 3 : 2,
    );
    themePresets[preset.id] = preset;
    return preset;
  }

  @override
  Future<void> deleteThemePreset(String presetId) async {
    themePresets.remove(presetId);
  }

  @override
  Future<void> setModernThemeApproval({
    required bool approved,
    required String note,
  }) async {
    if (!approved) throw StateError('Unexpected approval revocation');
    modernApprovalNotes.add(note);
  }

  @override
  Future<void> discardDraft() async {}
}

Future<void> pumpEditor(
  WidgetTester tester,
  VisualEditorCubit cubit, {
  Size size = const Size(1400, 900),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: VisualEditorPage(cubit: cubit)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('device upload needs no URL and cancelling preserves the logo', (
    tester,
  ) async {
    final cubit = VisualEditorCubit(
      repository: _RejectingRepository('page_key'),
    );
    addTearDown(cubit.close);
    const url = 'https://example.com/logo.png';
    var picks = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => ThemeStudioDialog(
                  initialTheme: cubit.theme,
                  cubit: cubit,
                  pickLogo: () async => ++picks == 1 ? url : null,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(S.visualEditorBrandLogoUrl), findsNothing);
    final upload = find.byKey(const ValueKey('brand-upload-device'));
    expect(find.text(S.uploadFromDevice).hitTestable(), findsOneWidget);
    await tester.tap(upload);
    await tester.pumpAndSettle();
    expect(cubit.theme.logoUrl, url);
    await tester.tap(upload);
    await tester.pumpAndSettle();
    expect(picks, 2);
    expect(cubit.theme.logoUrl, url);
    await tester.tap(find.byKey(const ValueKey('brand-url-toggle')));
    await tester.pumpAndSettle();
    expect(find.text(url), findsOneWidget);
  });
  testWidgets('identity starts with the logo and compact editable color rows', (
    tester,
  ) async {
    final cubit = VisualEditorCubit(
      repository: _RejectingRepository('page_key'),
    );
    addTearDown(cubit.close);
    tester.view.physicalSize = const Size(681, 991);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    ThemeStudioDialog(initialTheme: cubit.theme, cubit: cubit),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('studio-role-primary'));
    expect(find.text(S.visualEditorBrandNameAr).hitTestable(), findsOneWidget);
    expect(tester.getSize(first).height, lessThan(100));
    await tester.tap(find.text(S.studioAppColors).first);
    await tester.pumpAndSettle();
    expect(first.hitTestable(), findsOneWidget);
    await tester.tap(first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('admin-color-hex')),
      '#457ABC',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.visualEditorColorConfirm));
    await tester.pumpAndSettle();
    expect(cubit.theme.colors[DesignColorRole.primary], '#457ABC');
    expect(
      find.descendant(of: first, matching: find.text('#457ABC')),
      findsOneWidget,
    );
  });

  test('version restore delegates to the secured publish RPC', () async {
    final repository = _RejectingRepository('page_key');
    final cubit = VisualEditorCubit(repository: repository);
    addTearDown(cubit.close);

    final restored = await cubit.restoreVersion('version-11');

    expect(repository.restoredVersionIds, ['version-11']);
    expect(restored?.versionNumber, 12);
    expect(restored?.id, 'restored-version');
  });

  testWidgets('رفض النشر يظهر للموظف برسالة تشرح ما يفعله', (tester) async {
    final cubit = VisualEditorCubit(
      repository: _RejectingRepository('page_key'),
    );
    await pumpEditor(tester, cubit);

    await cubit.publish();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.textContaining('migration 244'),
      findsOneWidget,
      reason: 'رمز page_key الخام لا يقول للموظف شيئًا',
    );
  });

  testWidgets('رفض صلاحية النشر يشرح الصلاحية المطلوبة', (tester) async {
    final cubit = VisualEditorCubit(
      repository: _RejectingRepository('missing permission: design.publish'),
    );
    await pumpEditor(tester, cubit);

    await cubit.publish();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('design.publish'), findsOneWidget);
  });

  testWidgets('رمز رفض غير معروف لا يكشف نص القاعدة', (tester) async {
    final cubit = VisualEditorCubit(
      repository: _RejectingRepository('some_new_code'),
    );
    await pumpEditor(tester, cubit);

    await cubit.publish();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.textContaining('تعذر النشر بسبب خطأ غير متوقع'),
      findsOneWidget,
    );
    expect(find.textContaining('some_new_code'), findsNothing);
  });

  group('حوارات المحرر', () {
    testWidgets('templates and versions filter names and notes', (
      tester,
    ) async {
      final repo = _RejectingRepository('page_key');
      repo.templates['first'] = {'name': 'Autumn', 'schema_version': 1};
      repo.templates['second'] = {'name': 'Spring', 'schema_version': 1};
      repo.versions.addAll([
        PublishedVersionInfo(
          id: 'one',
          versionNumber: 1,
          publishedAt: DateTime(2026),
          schemaVersion: 1,
          name: 'Winter',
          note: 'Holiday',
        ),
        PublishedVersionInfo(
          id: 'two',
          versionNumber: 2,
          publishedAt: DateTime(2026),
          schemaVersion: 1,
          name: 'Summer',
        ),
      ]);
      final cubit = VisualEditorCubit(repository: repo);
      await pumpEditor(tester, cubit);
      final context = tester.element(find.byType(VisualEditorPage));
      showVisualEditorTemplates(context, cubit);
      await tester.pumpAndSettle();
      final search = find.descendant(
        of: find.byType(StudioSearch),
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'SPR');
      await tester.pumpAndSettle();
      expect(find.text('Spring'), findsOneWidget);
      expect(find.text('Autumn'), findsNothing);
      Navigator.pop(tester.element(find.byType(VisualEditorPage)));
      await tester.pumpAndSettle();
      showVisualEditorVersions(
        tester.element(find.byType(VisualEditorPage)),
        cubit,
        canPublish: false,
      );
      await tester.pumpAndSettle();
      await tester.enterText(search, 'holiday');
      await tester.pumpAndSettle();
      expect(find.text('Winter'), findsOneWidget);
      expect(find.text('Summer'), findsNothing);
    });
    testWidgets(
      'JSON formatting and cancelling discard leave the draft intact',
      (tester) async {
        final cubit = VisualEditorCubit(
          repository: _RejectingRepository('page_key'),
        );
        await pumpEditor(tester, cubit);
        final context = tester.element(find.byType(VisualEditorPage));
        final original = cubit.currentDesignDocument;
        showVisualEditorJsonEditor(context, cubit);
        await tester.pumpAndSettle();
        final field = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(field, '{\n]');
        await tester.tap(find.text(S.studioFormat));
        await tester.pumpAndSettle();
        expect(find.text(S.studioJsonLine(2)), findsOneWidget);
        await tester.enterText(field, '{"a":1}');
        await tester.tap(find.text(S.studioFormat));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(field).controller!.text,
          contains('  "a": 1'),
        );
        await tester.tap(find.text(S.cancel));
        await tester.pumpAndSettle();
        confirmVisualEditorDiscard(
          tester.element(find.byType(VisualEditorPage)),
          cubit,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.cancel));
        await tester.pumpAndSettle();
        expect(cubit.currentDesignDocument, original);
      },
    );
    testWidgets('فتح القوالب لا يسقط بغياب المزوّد في مسار الحوار', (
      tester,
    ) async {
      final cubit = VisualEditorCubit(
        repository: _RejectingRepository('page_key'),
      );
      await pumpEditor(tester, cubit);

      await tester.tap(find.byTooltip('Templates'));
      await tester.pumpAndSettle();

      expect(find.byType(TemplatesDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('فتح استوديو الثيم لا يسقط بغياب المزوّد في مسار الحوار', (
      tester,
    ) async {
      final cubit = VisualEditorCubit(
        repository: _RejectingRepository('page_key'),
      );
      await pumpEditor(tester, cubit);

      await tester.ensureVisible(
        find.byKey(const ValueKey('studio-tool-identity')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-tool-identity')));
      await tester.pumpAndSettle();

      expect(find.byType(ThemeStudioDialog), findsOneWidget);
      await tester.tap(find.text(S.studioPresets).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Classic').first);
      await tester.pumpAndSettle();
      expect(find.text('Modern'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Theme Studio color controls reflow at compact width and 2x text',
      (tester) async {
        final cubit = VisualEditorCubit(
          repository: _RejectingRepository('page_key'),
        );
        addTearDown(cubit.close);
        tester.view.physicalSize = const Size(360, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => ThemeStudioDialog(
                      initialTheme: cubit.theme,
                      cubit: cubit,
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('studio-role-primary')),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final grid = tester.getRect(
          find.byKey(const ValueKey('theme-color-grid')),
        );
        final dialog = tester.getRect(find.byType(ThemeStudioDialog));
        expect(grid.left, greaterThanOrEqualTo(dialog.left));
        expect(grid.right, lessThanOrEqualTo(dialog.right));
        expect(
          find.byKey(const ValueKey('studio-role-primary')).hitTestable(),
          findsOneWidget,
        );
      },
    );

    testWidgets('invalid minimum app version blocks theme save', (
      tester,
    ) async {
      final cubit = VisualEditorCubit(
        repository: _RejectingRepository('page_key'),
      );
      await pumpEditor(tester, cubit);
      await tester.ensureVisible(
        find.byKey(const ValueKey('studio-tool-identity')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-tool-identity')));
      await tester.pumpAndSettle();

      final versionField = find.byKey(
        const ValueKey('theme-minimum-app-version'),
      );
      await tester.enterText(versionField, '01.2.0');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save'))
            .onPressed,
        isNull,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Theme Studio edits a preset override for the selected screen',
      (tester) async {
        final cubit = VisualEditorCubit(
          repository: _RejectingRepository('page_key'),
        );
        addTearDown(cubit.close);
        await pumpEditor(tester, cubit);
        await tester.ensureVisible(
          find.byKey(const ValueKey('studio-tool-identity')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('studio-tool-identity')));
        await tester.pumpAndSettle();

        final screenPreset = find.byKey(const ValueKey('theme-screen-preset'));
        await tester.ensureVisible(screenPreset);
        await tester.pumpAndSettle();
        await tester.tap(screenPreset);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Modern').last);
        await tester.pumpAndSettle();

        final background = find.byKey(
          const ValueKey('page-color-home-screenBackground'),
        );
        await tester.ensureVisible(background);
        await tester.pumpAndSettle();
        await tester.tap(background);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('admin-color-hex')),
          '#F0EEDD',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.visualEditorColorConfirm));
        await tester.pumpAndSettle();
        expect(cubit.screenColors('home')['screenBackground'], '#F0EEDD');
        expect(cubit.screenColors('checkout'), isEmpty);
        expect(cubit.theme.screenPresets['home'], DesignPreset.modern);
        expect(cubit.theme.presetForScreen('home'), DesignPreset.modern);
        expect(cubit.theme.presetForScreen('checkout'), cubit.theme.preset);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Theme Studio copies and validates theme-only JSON', (
      tester,
    ) async {
      final cubit = VisualEditorCubit(
        repository: _RejectingRepository('page_key'),
      );
      addTearDown(cubit.close);
      String? clipboardText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText =
                  (call.arguments as Map<Object?, Object?>)['text'] as String?;
              return null;
            }
            if (call.method == 'Clipboard.getData') {
              return {'text': clipboardText};
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await pumpEditor(tester, cubit);
      await tester.ensureVisible(
        find.byKey(const ValueKey('studio-tool-identity')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-tool-identity')));
      await tester.pumpAndSettle();
      final globalPreset = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(globalPreset);
      await tester.pumpAndSettle();
      await tester.tap(globalPreset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modern').last);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('theme-compatibility-summary')),
        findsOneWidget,
      );
      expect(find.text(S.visualEditorThemeSchema(3)), findsOneWidget);
      expect(find.text(S.visualEditorModernApprovalRequired), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('theme-export-json')));
      await tester.pumpAndSettle();
      expect(clipboardText, contains('"schema_version": 3'));
      expect(clipboardText, contains('"preset": "modern"'));

      clipboardText =
          '{"schema_version":3,"theme":{"preset":"modern",'
          '"spacing_scale":"spacious"}}';
      await tester.tap(find.byKey(const ValueKey('theme-import-json')));
      await tester.pumpAndSettle();
      expect(cubit.theme.preset, DesignPreset.modern);
      expect(cubit.theme.spacingScale, DesignSpacingScale.spacious);

      final importedTheme = cubit.theme;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      clipboardText =
          '{"schema_version":3,"theme":{"preset":"arbitrary-code"}}';
      await tester.tap(find.byKey(const ValueKey('theme-import-json')));
      await tester.pumpAndSettle();
      expect(cubit.theme, importedTheme);
      expect(tester.takeException(), isNull);
    });

    testWidgets('owner records audited Modern approval without publishing', (
      tester,
    ) async {
      final repository = _RejectingRepository('page_key');
      final cubit = VisualEditorCubit(repository: repository);
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => ThemeStudioDialog(
                    initialTheme: cubit.theme,
                    cubit: cubit,
                    isOwner: true,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final preset = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(preset);
      await tester.pumpAndSettle();
      await tester.tap(preset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modern').last);
      await tester.pumpAndSettle();

      final note = find.byKey(const ValueKey('modern-approval-note'));
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      await tester.enterText(note, 'Reviewed the customer preview');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('modern-approval-submit')));
      await tester.pumpAndSettle();

      expect(repository.modernApprovalNotes, ['Reviewed the customer preview']);
      expect(find.text(S.visualEditorModernApprovalSaved), findsOneWidget);
      expect(find.textContaining('not published'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Theme Studio saves, applies, and deletes a shared preset', (
      tester,
    ) async {
      final cubit = VisualEditorCubit(
        repository: _RejectingRepository('page_key'),
      );
      addTearDown(cubit.close);
      await pumpEditor(tester, cubit);
      await tester.ensureVisible(
        find.byKey(const ValueKey('studio-tool-identity')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('studio-tool-identity')));
      await tester.pumpAndSettle();

      final globalPreset = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(globalPreset);
      await tester.pumpAndSettle();
      await tester.tap(globalPreset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modern').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('theme-preset-name')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('theme-preset-name')),
        'Modern QA copy',
      );
      await tester.tap(find.byKey(const ValueKey('theme-preset-save')));
      await tester.pumpAndSettle();
      expect(find.text('Modern QA copy'), findsOneWidget);
      final pageTreeBeforeApply = cubit.state.componentsByPage;

      await tester.ensureVisible(globalPreset);
      await tester.pumpAndSettle();
      await tester.tap(globalPreset);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Classic').last);
      await tester.pumpAndSettle();
      expect(cubit.theme.preset, DesignPreset.classic);

      final applyPreset = find.byTooltip(S.visualEditorThemePresetApply);
      await tester.ensureVisible(applyPreset);
      await tester.pumpAndSettle();
      await tester.tap(applyPreset);
      await tester.pumpAndSettle();
      expect(cubit.theme.preset, DesignPreset.modern);
      expect(cubit.state.componentsByPage, pageTreeBeforeApply);

      final deletePreset = find.byTooltip(S.visualEditorThemePresetDelete);
      await tester.ensureVisible(deletePreset);
      await tester.pumpAndSettle();
      await tester.tap(deletePreset);
      await tester.pumpAndSettle();
      expect(find.text('Modern QA copy'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
