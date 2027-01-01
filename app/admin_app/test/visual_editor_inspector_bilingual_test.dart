import 'package:material_ui/material_ui.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/properties_inspector_panel.dart';

/// Coverage of the same inspector used by the desktop and mobile editor.
void main() {
  ComponentRegistry.initialize();

  final component = EditableComponent(
    componentId: 'onboarding_onboardingSlide_0',
    componentType: 'onboardingSlide',
    pageId: 'onboarding',
    index: 0,
    classification: ComponentClassification.editable,
    properties: {
      'imageUrl': '',
      'title_ar': '',
      'title_en': '',
      'body_ar': '',
      'body_en': '',
      'visible': true,
    },
    defaultValues: const {
      'imageUrl': '',
      'title_ar': '',
      'title_en': '',
      'body_ar': '',
      'body_en': '',
    },
    validationRules: const {},
    allowedOperations: const ['add', 'delete', 'duplicate', 'reorder', 'hide'],
    version: 1,
  );

  Future<void> pumpPanel(
    WidgetTester tester, {
    required ValueChanged<String> onKeyChanged,
    required void Function(String key) onReset,
    EditableComponent? panelComponent,
    Future<String?> Function()? onPickImage,
    Future<String?> Function()? onBrowseImages,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: PropertiesInspectorPanel(
              component: panelComponent ?? component,
              onPropertyChanged: ({
                required componentId,
                required propertyKey,
                required value,
              }) => onKeyChanged('$propertyKey=${value ?? ''}'),
              onResetProperty: ({required componentId, required propertyKey}) =>
                  onReset(propertyKey),
              onPickImage: onPickImage,
              onBrowseImages: onBrowseImages,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> openSection(WidgetTester tester, String name) async {
    final header = find.byKey(ValueKey('inspector-toggle-$name'));
    await tester.ensureVisible(header);
    await tester.pumpAndSettle();
    await tester.tap(header);
    await tester.pumpAndSettle();
  }

  testWidgets('banner preview is wide and target ID is only shown on demand', (
    tester,
  ) async {
    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: (_) {},
      panelComponent: component.copyWith(
        componentId: 'home_bannerCarousel_0',
        componentType: 'bannerCarousel',
        pageId: 'home',
        properties: {
          'bannerDraftCount': 1,
          'bannerDraft_0_targetType': 'product',
          'bannerDraft_0_targetId': 'product-123',
        },
      ),
    );
    final preview = find.byKey(const ValueKey('banner-preview-0'));
    if (preview.evaluate().isEmpty) await openSection(tester, 'banners');
    final size = tester.getSize(preview);
    expect(size.width, greaterThan(200));
    expect(size.aspectRatio, closeTo(16 / 9, 0.01));
    expect(find.text('product-123'), findsNothing);
    final manual = find.byTooltip(S.manualBannerTarget);
    await tester.ensureVisible(manual);
    await tester.pumpAndSettle();
    await tester.tap(manual);
    await tester.pumpAndSettle();
    expect(find.text('product-123'), findsOneWidget);
    await tester.tap(find.text(S.cancel));
    await tester.pumpAndSettle();
    expect(find.text('product-123'), findsNothing);
  });

  testWidgets('general color properties open the full color picker', (
    tester,
  ) async {
    final text = component.copyWith(
      componentId: 'text',
      componentType: 'text',
      properties: {'text_ar': 'نص', 'text_en': 'Text', 'color': '#123456'},
    );
    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: (_) {},
      panelComponent: text,
    );
    await openSection(tester, 'colors');

    await tester.ensureVisible(
      find.byKey(const ValueKey('color-picker-text-color')),
    );
    await tester.tap(find.byKey(const ValueKey('color-picker-text-color')));
    await tester.pumpAndSettle();
    expect(find.text(S.visualEditorPickColor), findsOneWidget);
    expect(find.byType(ColorPicker), findsOneWidget);
  });

  testWidgets(
    'splash color property opens a palette and emits selected color',
    (tester) async {
      final splash = EditableComponent(
        componentId: 'splash',
        componentType: 'splashSettings',
        pageId: 'splash',
        index: 0,
        classification: ComponentClassification.editable,
        properties: const {
          'imageUrl': '',
          'backgroundColor': '#FFFFFF',
          'visible': true,
        },
        defaultValues: const {'imageUrl': '', 'backgroundColor': '#FFFFFF'},
        validationRules: const {},
        allowedOperations: const ['edit', 'hide'],
        version: 1,
      );
      final changed = <String>[];
      await pumpPanel(
        tester,
        onKeyChanged: changed.add,
        onReset: (_) {},
        panelComponent: splash,
      );
      await openSection(tester, 'colors');
      await tester.ensureVisible(
        find.byKey(const ValueKey('splash-color-picker')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('splash-color-picker')).first);
      await tester.pumpAndSettle();
      expect(find.text(S.visualEditorPickColor), findsOneWidget);
      expect(find.byType(ColorPicker), findsOneWidget);
      // غلق الحوار ثم الإدخال المباشر للقيمة في حقل القيمة السداسي.
      await tester.tap(find.text(S.cancel));
      await tester.pumpAndSettle();
      final hexField = find.byWidgetPredicate(
        (widget) => widget is TextField && widget.controller?.text == '#FFFFFF',
      );
      await tester.enterText(hexField.first, '#2E7D32');
      await tester.pumpAndSettle();

      expect(changed, contains('backgroundColor=#2E7D32'));
    },
  );

  testWidgets(
    'splash image size fields show the effective auto values and save edits',
    (tester) async {
      final splash = EditableComponent(
        componentId: 'splash',
        componentType: 'splashSettings',
        pageId: 'splash',
        index: 0,
        classification: ComponentClassification.editable,
        properties: const {
          'imageUrl': '',
          'backgroundColor': '#FFFFFF',
          'visible': true,
        },
        defaultValues: const {'imageUrl': '', 'backgroundColor': '#FFFFFF'},
        validationRules: const {},
        allowedOperations: const ['edit', 'hide'],
        version: 1,
      );
      final changed = <String>[];
      await pumpPanel(
        tester,
        onKeyChanged: changed.add,
        onReset: (_) {},
        panelComponent: splash,
      );

      await openSection(tester, 'image');
      final numericValues = tester
          .widgetList<TextField>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is TextField &&
                  widget.keyboardType ==
                      const TextInputType.numberWithOptions(decimal: true),
            ),
          )
          .map((field) => field.controller?.text)
          .toList();
      // في سطح الاختبار 800×600: العرض التلقائي 320 ثم الارتفاع بنسبة
      // شعار الافتتاحية 827/1024 ≈ 258.
      expect(numericValues, contains('320'));
      expect(numericValues, contains('258'));

      final widthField = find.byWidgetPredicate(
        (widget) => widget is TextField && widget.controller?.text == '320',
      );
      await tester.enterText(widthField, '400');
      await tester.pump();
      expect(changed, contains('imageWidth=400.0'));
    },
  );

  testWidgets(
    'opening a text section shows the two source languages together',
    (tester) async {
      final bilingual = component.copyWith(
        properties: {
          ...component.properties,
          'title_ar': 'عنوان عربي موجود',
          'title_en': 'Existing English title',
        },
      );
      await pumpPanel(
        tester,
        onKeyChanged: (_) {},
        onReset: (_) {},
        panelComponent: bilingual,
      );
      expect(find.text(S.visualEditorBilingualArabicLabel), findsNothing);
      await openSection(tester, 'content');
      await openSection(tester, 'secondaryText');
      expect(find.text(S.visualEditorBilingualArabicLabel), findsNWidgets(2));
      expect(find.text(S.visualEditorBilingualEnglishLabel), findsNWidgets(2));
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .any((field) => field.controller?.text == 'عنوان عربي موجود'),
        isTrue,
      );
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .any((field) => field.controller?.text == 'Existing English title'),
        isTrue,
      );
    },
  );

  testWidgets('the two language values stay visible in an English interface', (
    tester,
  ) async {
    final previousLanguage = AppLocale.instance.language;
    addTearDown(() => AppLocale.instance.debugSet(previousLanguage));
    AppLocale.instance.debugSet(AppLanguage.english);
    final bilingual = component.copyWith(
      properties: {
        ...component.properties,
        'title_ar': 'عنوان عربي',
        'title_en': 'English title',
      },
    );

    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: (_) {},
      panelComponent: bilingual,
    );
    await openSection(tester, 'content');

    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(
      fields.any((field) => field.controller?.text == 'عنوان عربي'),
      isTrue,
    );
    expect(
      fields.any((field) => field.controller?.text == 'English title'),
      isTrue,
    );
  });

  testWidgets('numeric input follows external property reset/update', (
    tester,
  ) async {
    ComponentRegistry.register(
      ComponentRegistryEntry(
        componentType: 'testNumeric',
        displayName: 'Numeric test',
        description: '',
        category: 'test',
        classification: ComponentClassification.editable,
        properties: {
          'value': ComponentPropertyDefinition(
            key: 'value',
            label: 'Value',
            description: '',
            type: PropertyType.number,
            defaultValue: 2,
          ),
        },
        allowedParentTypes: const [],
        allowedChildTypes: const [],
        allowedOperations: const ['edit'],
        defaultValues: const {'value': 2},
        validationRules: const {},
        iconName: 'numbers',
        version: 1,
      ),
    );
    final numeric = component.copyWith(
      componentId: 'numeric',
      componentType: 'testNumeric',
      pageId: 'home',
      properties: {'value': 2},
      defaultValues: const {'value': 2},
    );
    final numberField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.keyboardType ==
              const TextInputType.numberWithOptions(decimal: true),
    );

    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: (_) {},
      panelComponent: numeric,
    );
    expect(tester.widget<TextField>(numberField).controller!.text, '2');

    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: (_) {},
      panelComponent: numeric.copyWith(properties: {'value': 4}),
    );
    expect(tester.widget<TextField>(numberField).controller!.text, '4');

    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: (_) {},
      panelComponent: numeric.copyWith(properties: {'value': null}),
    );
    expect(tester.widget<TextField>(numberField).controller!.text, '2');
  });

  testWidgets('editing the Arabic field preserves the English translation', (
    tester,
  ) async {
    final changed = <String>[];
    await pumpPanel(tester, onKeyChanged: changed.add, onReset: (_) {});
    await openSection(tester, 'content');

    // حقل الصورة أولًا، ثم حقل العربية وحقل الإنجليزية.
    final arabicField = find.byType(TextField).at(1);
    await tester.enterText(arabicField, 'قهوة الصباح');
    await tester.pump();

    expect(changed, contains('title_ar=قهوة الصباح'));
    expect(changed, isNot(contains('title_en=قهوة الصباح')));
  });

  testWidgets('linking two languages updates both keys', (tester) async {
    final changed = <String>[];
    await pumpPanel(tester, onKeyChanged: changed.add, onReset: (_) {});
    await openSection(tester, 'content');

    // دمج الزوج متاح لكنه اختيار صريح؛ الفصل هو الوضع الأول.
    await tester.ensureVisible(find.text(S.visualEditorBilingualBoth));
    await tester.tap(find.text(S.visualEditorBilingualBoth));
    await tester.pump();

    expect(find.text(S.visualEditorBilingualArabicLabel), findsNothing);
    expect(find.text(S.visualEditorBilingualEnglishLabel), findsNothing);
    expect(find.text(S.visualEditorBilingualSeparate), findsOneWidget);
    expect(find.text(S.studioGroup('العنوان')), findsOneWidget);

    // بعد الدمج: حقل الصورة ثم حقل العنوان الموحّد.
    final textFields = find.byType(TextField);
    expect(textFields, findsAtLeastNWidgets(2));
    await tester.enterText(textFields.at(1), 'Morning Coffee');
    await tester.pump();

    expect(
      changed,
      containsAll(['title_ar=Morning Coffee', 'title_en=Morning Coffee']),
    );
  });

  testWidgets('an image is previewed and can be removed', (tester) async {
    final changed = <String>[];
    final imageComponent = component.copyWith(
      properties: <String, dynamic>{
        ...component.properties,
        'imageUrl': 'https://example.invalid/current.png',
      },
    );
    await pumpPanel(
      tester,
      onKeyChanged: changed.add,
      onReset: (_) {},
      panelComponent: imageComponent,
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.text(S.visualEditorRestoreOriginalImage), findsOneWidget);
    await tester.tap(find.text(S.visualEditorRestoreOriginalImage));
    await tester.pump();

    expect(changed, contains('imageUrl='));
    expect(find.text(S.visualEditorRestoreOriginalImage), findsNothing);
  });

  testWidgets('an image can be replaced by a picked upload', (tester) async {
    final changed = <String>[];
    final imageComponent = component.copyWith(
      properties: <String, dynamic>{
        ...component.properties,
        'imageUrl': 'https://example.invalid/current.png',
      },
    );
    await pumpPanel(
      tester,
      onKeyChanged: changed.add,
      onReset: (_) {},
      panelComponent: imageComponent,
      onPickImage: () async => 'https://example.invalid/replacement.png',
    );

    await tester.tap(find.text(S.visualEditorPickImage));
    await tester.pump();
    await tester.pump();

    expect(
      changed,
      contains('imageUrl=https://example.invalid/replacement.png'),
    );
  });

  testWidgets('an image can be chosen from the customer image library', (
    tester,
  ) async {
    final changed = <String>[];
    await pumpPanel(
      tester,
      onKeyChanged: changed.add,
      onReset: (_) {},
      onBrowseImages: () async => 'https://example.invalid/library.png',
    );

    await tester.tap(find.text(S.visualEditorImageLibrary).first);
    await tester.pump();

    expect(changed, contains('imageUrl=https://example.invalid/library.png'));
  });

  testWidgets('splash image can be selected from its library', (tester) async {
    final changed = <String>[];
    final splash = EditableComponent(
      componentId: 'splash_settings',
      componentType: 'splashSettings',
      pageId: 'splash',
      index: 0,
      classification: ComponentClassification.editable,
      properties: const {'imageUrl': '', 'visible': true},
      defaultValues: const {'imageUrl': ''},
      validationRules: const {},
      allowedOperations: const ['edit', 'hide'],
      version: 1,
    );
    await pumpPanel(
      tester,
      onKeyChanged: changed.add,
      onReset: (_) {},
      panelComponent: splash,
      onBrowseImages: () async => 'https://example.invalid/splash.png',
    );

    expect(find.text(S.visualEditorImageLibrary), findsOneWidget);
    expect(find.text(S.visualEditorSplashDefaultImage), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      isA<AssetImage>(),
      reason: 'معاينة الافتتاحية تعرض الشعار الافتراضي قبل رفع صورة مخصصة',
    );

    await tester.tap(find.text(S.visualEditorImageLibrary));
    await tester.pumpAndSettle();
    expect(changed, contains('imageUrl=https://example.invalid/splash.png'));
    expect(find.text(S.visualEditorSplashCustomImage), findsOneWidget);
    expect(
      tester.widget<Image>(find.byType(Image).first).image,
      isA<NetworkImage>(),
      reason: 'يجب أن تتغير صورة المعاينة المصغرة فور اختيار الصورة من المكتبة',
    );

    await tester.ensureVisible(find.text(S.visualEditorRestoreOriginalImage));
    await tester.tap(find.text(S.visualEditorRestoreOriginalImage));
    await tester.pumpAndSettle();
    expect(changed, contains('imageUrl='));

    await tester.ensureVisible(find.text(S.visualEditorHideImage));
    await tester.tap(find.text(S.visualEditorHideImage));
    await tester.pump();
    expect(changed, contains('imageVisible=false'));

    final hiddenSplash = EditableComponent(
      componentId: 'splash_settings',
      componentType: 'splashSettings',
      pageId: 'splash',
      index: 0,
      classification: ComponentClassification.editable,
      properties: const {
        'imageUrl': '',
        'visible': true,
        'imageVisible': false,
      },
      defaultValues: const {'imageUrl': ''},
      validationRules: const {},
      allowedOperations: const ['edit', 'hide'],
      version: 1,
    );
    await pumpPanel(
      tester,
      onKeyChanged: changed.add,
      onReset: (_) {},
      panelComponent: hiddenSplash,
    );
    expect(find.text(S.visualEditorSplashImageHidden), findsOneWidget);
  });

  testWidgets('splash image can be replaced with an uploaded file', (
    tester,
  ) async {
    final changed = <String>[];
    final splash = EditableComponent(
      componentId: 'splash_settings',
      componentType: 'splashSettings',
      pageId: 'splash',
      index: 0,
      classification: ComponentClassification.editable,
      properties: const {'imageUrl': '', 'visible': true},
      defaultValues: const {'imageUrl': ''},
      validationRules: const {},
      allowedOperations: const ['edit', 'hide'],
      version: 1,
    );
    await pumpPanel(
      tester,
      onKeyChanged: changed.add,
      onReset: (_) {},
      panelComponent: splash,
      onPickImage: () async => 'https://example.invalid/uploaded-splash.png',
    );

    await tester.tap(find.text(S.visualEditorPickImage));
    await tester.pump();
    await tester.pump();

    expect(
      changed,
      contains('imageUrl=https://example.invalid/uploaded-splash.png'),
    );
    expect(find.text(S.visualEditorSplashCustomImage), findsOneWidget);
  });

  testWidgets('reset clears both languages at once', (tester) async {
    final resets = <String>[];
    await pumpPanel(
      tester,
      onKeyChanged: (_) {},
      onReset: resets.add,
      panelComponent: component.copyWith(
        properties: {
          ...component.properties,
          'title_ar': 'عنوان جديد',
          'title_en': 'A new title',
        },
      ),
    );
    await openSection(tester, 'content');
    final reset = find.byTooltip(S.visualEditorResetProperty);
    expect(reset, findsOneWidget);
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pump();

    expect(resets, containsAll(['title_ar', 'title_en']));
  });

  testWidgets(
    'registered element settings fit a narrow Arabic panel with large text',
    (tester) async {
      final previous = AppLocale.instance.language;
      AppLocale.instance.debugSet(AppLanguage.arabic);
      addTearDown(() => AppLocale.instance.debugSet(previous));
      await tester.binding.setSurfaceSize(const Size(300, 610));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final entry in ComponentRegistry.all) {
        final current = component.copyWith(
          componentId: 'demo-${entry.componentType}',
          componentType: entry.componentType,
          properties: entry.defaultValues,
          defaultValues: entry.defaultValues,
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('ar')],
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  size: Size(300, 610),
                  textScaler: TextScaler.linear(1.4),
                ),
                child: PropertiesInspectorPanel(
                  component: current,
                  onPropertyChanged: ({
                    required componentId,
                    required propertyKey,
                    required value,
                  }) {},
                  onResetProperty: ({
                    required componentId,
                    required propertyKey,
                  }) {},
                  onBrowseImages: () async => null,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: entry.componentType);
        final sections = tester
            .widgetList<InkWell>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is InkWell &&
                    widget.key is ValueKey<String> &&
                    (widget.key! as ValueKey<String>).value.startsWith(
                      'inspector-toggle-',
                    ),
              ),
            )
            .map((w) => (w.key! as ValueKey<String>).value)
            .toList();
        for (final section in sections.skip(1)) {
          await openSection(
            tester,
            section.substring('inspector-toggle-'.length),
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.componentType} $section',
          );
        }
      }
    },
  );
}
