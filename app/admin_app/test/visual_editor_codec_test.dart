import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/features/visual_editor/domain/design_contract.dart';
import 'package:admin_app/features/visual_editor/domain/design_document_codec.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    ComponentRegistry.initialize();
    ComponentRegistry.all.forEach(DesignDocumentCodec.registerEntry);
  });

  group('DesignDocumentCodec — مفاتيح العقد', () {
    test('all editor pages fit in one publishable document and retain event labels', () {
      final pages = {
        for (final page in EditorPages.pages)
          page.pageId: DesignDocumentCodec.withNativeLabels(
            page.pageId,
            DesignDocumentCodec.defaultComponentsFor(page.pageId),
          ),
      };
      final document = DesignDocumentCodec.document(pages);
      expect(DesignDocumentCodec.validate(document), isNull);
      final restored = DesignDocumentCodec.parseDocument(document);
      final submit = restored['event_request_form']!.singleWhere(
        (node) => node.componentId == 'event_request_form_label_sendRequest',
      );
      expect(submit.properties['text_en'], 'Send event request');
    });
    test('تظهر نصوص الصفحات المدمجة بالعربية والإنجليزية في حقول التحرير', () {
      final home = DesignDocumentCodec.defaultComponentsFor('home');
      final header = home.firstWhere(
        (component) => component.componentType == 'header',
      );
      expect(header.properties['question_ar'], 'ماذا تريد اليوم؟');
      expect(header.properties['question_en'], 'What would you like today?');

      final welcome = DesignDocumentCodec.defaultComponentsFor('welcome');
      final title = welcome.firstWhere(
        (component) => component.componentType == 'welcomeTitle',
      );
      expect(title.properties['highlight_ar'], 'قهوتك');
      expect(title.properties['highlight_en'], 'Your Coffee');
      expect(title.properties['rest_ar'], 'لحظتك، على طريقتك');
      expect(title.properties['rest_en'], 'Your Moment, Your Way');

      final auth = DesignDocumentCodec.defaultComponentsFor('forget_password');
      final subtitle = auth.firstWhere(
        (component) => component.componentType == 'authSubtitle',
      );
      expect(subtitle.properties['text_ar'], contains('أدخل بريدك الإلكتروني'));
      expect(subtitle.properties['text_en'], contains("we'll send you a link"));

      final cta = welcome.firstWhere(
        (component) => component.componentType == 'welcomeCta',
      );
      expect(cta.properties['label_ar'], 'لنبدأ');
      expect(cta.properties['label_en'], "Let's Get Started");
    });
    test('كل قسم يرسمه الهاتف له مفتاح عقد', () {
      for (final contractType in DesignContract.sectionTypes) {
        final internal = DesignDocumentCodec.internalType(contractType);
        expect(
          ComponentRegistry.get(internal),
          isNotNull,
          reason: 'المفتاح $contractType في العقد بلا مكوّن في السجل',
        );
        expect(
          DesignDocumentCodec.contractType(internal),
          contractType,
          reason: 'التحويل الدائري فشل لـ $contractType',
        );
      }
    });

    test('المستندات القديمة تعرض نصوص المصدر باللغتين عند فتحها', () {
      final parsed = DesignDocumentCodec.parsePage('home', [
        {
          'id': 'legacy-header',
          'type': DesignContract.header,
          'properties': const {},
        },
      ]);
      final header = parsed.single;
      expect(header.properties['question_ar'], 'ماذا تريد اليوم؟');
      expect(header.properties['question_en'], 'What would you like today?');
    });

    test('مسودة قديمة بلا زر ترحيب تحصل على عقدة قابلة للتحرير', () {
      final legacy = DesignDocumentCodec.parsePage('welcome', [
        {
          'id': 'welcome-title',
          'type': DesignContract.welcomeTitle,
          'properties': {},
        },
      ]);
      final migrated = DesignDocumentCodec.migrateWelcomeCta(legacy);
      final cta = migrated.singleWhere(
        (component) => component.componentType == 'welcomeCta',
      );
      expect(cta.properties['label_ar'], 'لنبدأ');
      expect(cta.properties['label_en'], "Let's Get Started");
      expect(cta.index, 1);
    });

    test('مكوّن إعدادات الافتتاحية يكتب المفتاح ويعود بقيمه', () {
      final component = DesignDocumentCodec.defaultComponentsFor('splash')
          .single;
      final document = DesignDocumentCodec.document({
        'splash': [component],
      });
      final root = document['pages']!.single['root'] as Map;
      final node = (root['children'] as List).single as Map;

      expect(node['type'], DesignContract.splashSettings);
      expect(DesignDocumentCodec.validate(document), isNull);
      final restored = DesignDocumentCodec.parseDocument(
        document,
      )['splash']!.single;
      expect(restored.componentType, 'splashSettings');
      expect(restored.properties['durationMs'], 1000);
      expect(restored.properties['backgroundColor'], '#FFFFFF');
    });

    test('المصادر الداخلية تعود بمفاتيح العقد', () {
      expect(
        DesignDocumentCodec.contractDataSource('featured'),
        DesignContract.featured,
      );
      expect(
        DesignDocumentCodec.contractDataSource('recommendations'),
        DesignContract.recommendations,
      );
      // قيمة داخلية مجهولة للهاتف تمرّ كما هي: المدقق لا يسمّيها.
      expect(
        DesignDocumentCodec.contractDataSource('categoryProducts'),
        'categoryProducts',
      );
      expect(
        DesignDocumentCodec.internalDataSource(DesignContract.featured),
        'featured',
      );
    });
  });

  group('DesignDocumentCodec — بناء وقراءة المستند', () {
    test('خصائص بانرات المسودة تعود من المستند كقيم أولية فقط', () {
      final banner = DesignDocumentCodec.defaultHomeComponents().firstWhere(
        (component) => component.componentType == 'bannerCarousel',
      );
      final edited = banner.copyWith(
        properties: {
          ...banner.properties,
          'bannerDraftCount': 1,
          'bannerDraft_0_image': 'https://example.invalid/draft.png',
          'bannerDraft_0_targetType': 'product',
          'bannerDraft_0_targetId': 'product-1',
        },
      );
      final document = DesignDocumentCodec.document({
        'home': [edited],
      });
      expect(DesignDocumentCodec.validate(document), isNull);

      final restored = DesignDocumentCodec.parseDocument(
        document,
      )['home']!.single;
      expect(restored.properties['bannerDraftCount'], 1);
      expect(
        restored.properties['bannerDraft_0_image'],
        'https://example.invalid/draft.png',
      );
      expect(restored.properties['bannerDraft_0_targetType'], 'product');
      expect(restored.properties['bannerDraft_0_targetId'], 'product-1');
    });

    EditableComponent strip() => EditableComponent(
      componentId: 'home_productStrip_1',
      componentType: 'productStrip',
      pageId: 'home',
      index: 0,
      classification: ComponentClassification.configurableBusiness,
      properties: {
        'title': 'الأكثر طلبًا',
        'dataSource': 'featured',
        'maxItems': 10,
        'showPrice': true,
        'visible': true,
      },
      defaultValues: const {'dataSource': 'featured', 'maxItems': 10},
      validationRules: const {},
      allowedOperations: const ['delete', 'reorder', 'hide'],
      version: 1,
    );

    test(
      'العقدة تحمل مفتاح العقد ومصدر بياناته، وتستبعد غير الأعداد الأولية',
      () {
        final component = strip();
        final node = DesignDocumentCodec.node(component);
        expect(node['type'], DesignContract.productStrip);
        expect(node['visible'], true);
        final properties = node['properties'] as Map<String, dynamic>;
        expect(properties['dataSource'], DesignContract.featured);
        expect(properties['maxItems'], 10);
        expect(
          properties.containsKey('visible'),
          isFalse,
          reason: 'الظهور حقل العقدة لا خاصية',
        );
      },
    );

    test('المستند كامل يمر التحقق الحي بلا عيب', () {
      final document = DesignDocumentCodec.document({
        'home': [strip()],
      });
      expect(
        document['schema_version'],
        DesignContract.legacyThemeSchemaVersion,
      );
      expect(DesignDocumentCodec.validate(document), isNull);
    });

    test('المستند يقرأ راجعًا إلى نفس المكوّنات', () {
      final original = strip();
      final document = DesignDocumentCodec.document({
        'home': [original],
      });
      final parsed = DesignDocumentCodec.parseDocument(document);
      final components = parsed['home']!;
      expect(components, hasLength(1));
      final component = components.single;
      expect(component.componentId, original.componentId);
      expect(component.componentType, 'productStrip');
      expect(component.properties['dataSource'], 'featured');
      expect(component.properties['maxItems'], 10);
      expect(component.properties['title_ar'], 'الأكثر طلبًا');
      expect(component.properties['title_en'], 'الأكثر طلبًا');
      expect(component.properties['visible'], true);
    });

    test('طبقة محايدة تعني غياب مفتاح theme لا قيمة فارغة', () {
      final document = DesignDocumentCodec.document({
        'home': [strip()],
      });
      expect(
        document.containsKey('theme'),
        isFalse,
        reason: 'المدقق الحي يفرّق بين JSON null وكائن؛ الفارغ غياب',
      );
    });

    test('طبقة شكل تُكتب بمفاتيح العقد وتُقرأ راجعًا', () {
      final theme = DesignTheme(
        colors: const {
          DesignColorRole.primary: '#2E7D32',
          DesignColorRole.border: '#80FFFFFF',
        },
        textScale: 'large',
        radiusScale: 'round',
      );
      final document = DesignDocumentCodec.document({
        'home': [strip()],
      }, theme: theme);
      expect(DesignDocumentCodec.validate(document), isNull);
      final parsedTheme = DesignDocumentCodec.themeOf(document);
      expect(parsedTheme.colors[DesignColorRole.primary], '#2E7D32');
      expect(parsedTheme.textScale, 'large');
      expect(parsedTheme.radiusScale, 'round');
    });

    test('Modern يبني عقدة v3 typed ويعود كما اختير', () {
      const theme = DesignTheme(
        preset: DesignPreset.modern,
        motionPreset: DesignMotionPreset.expressive,
        spacingScale: DesignSpacingScale.spacious,
        componentVariants: DesignComponentVariants(
          productCard: DesignProductCardVariant.editorial,
          homeHeader: DesignHomeHeaderVariant.editorial,
          bottomNavigation: DesignBottomNavigationVariant.floating,
        ),
      );
      final document = DesignDocumentCodec.document({
        'home': [strip()],
      }, theme: theme);

      expect(document['schema_version'], 3);
      expect(DesignDocumentCodec.validate(document), isNull);
      final decoded = DesignDocumentCodec.themeOf(document);
      expect(decoded.preset, DesignPreset.modern);
      expect(decoded.motionPreset, DesignMotionPreset.expressive);
      expect(decoded.spacingScale, DesignSpacingScale.spacious);
      expect(
        decoded.componentVariants.productCard,
        DesignProductCardVariant.editorial,
      );
      expect(
        decoded.componentVariants.homeHeader,
        DesignHomeHeaderVariant.editorial,
      );
      expect(
        decoded.componentVariants.bottomNavigation,
        DesignBottomNavigationVariant.floating,
      );
    });

    test('حد الإصدار الأدنى يحفظ عقد v3 ويتحقق منه', () {
      const theme = DesignTheme(minimumAppVersion: '1.2.0');
      final document = DesignDocumentCodec.document({
        'home': [strip()],
      }, theme: theme);

      expect(document['schema_version'], 3);
      expect((document['theme'] as Map)['min_app_version'], '1.2.0');
      expect(DesignDocumentCodec.validate(document), isNull);
      expect(DesignContract.appVersionMeetsMinimum('1.10.0', '1.2.0'), isTrue);
      expect(DesignContract.appVersionMeetsMinimum('1.1.99', '1.2.0'), isFalse);

      final oldSchema = Map<String, dynamic>.from(document)
        ..['schema_version'] = 2;
      expect(DesignDocumentCodec.validate(oldSchema), 'theme_version');

      final invalidVersion = Map<String, dynamic>.from(document)
        ..['theme'] = {'min_app_version': '01.2.0'};
      expect(
        DesignDocumentCodec.validate(invalidVersion),
        'theme_min_app_version',
      );
    });

    test('Modern preset supplies variants but preserves explicit Classic overrides', () {
      final modern = DesignTheme.fromJson({'preset': 'modern'});
      expect(
        const DesignTheme(preset: DesignPreset.modern).componentVariants,
        DesignComponentVariants.modern,
      );
      expect(
        modern.componentVariants.productCard,
        DesignProductCardVariant.editorial,
      );
      expect(
        modern.componentVariants.homeHeader,
        DesignHomeHeaderVariant.editorial,
      );
      expect(
        modern.componentVariants.bottomNavigation,
        DesignBottomNavigationVariant.floating,
      );

      const explicitClassic = DesignTheme(
        preset: DesignPreset.modern,
        componentVariants: DesignComponentVariants.none,
      );
      final document = DesignDocumentCodec.document({
        'home': [strip()],
      }, theme: explicitClassic);
      expect(DesignDocumentCodec.validate(document), isNull);
      expect(
        ((document['theme'] as Map)['component_variants'] as Map).values.every(
          (value) => value == 'classic',
        ),
        isTrue,
      );
      expect(
        DesignDocumentCodec.themeOf(document).componentVariants,
        DesignComponentVariants.none,
      );
    });
  });

  group('DesignDocumentCodec — التحقق الحي (مرآة app_design_is_valid)', () {
    final valid = DesignDocumentCodec.document({
      'home': [
        EditableComponent(
          componentId: 'id1',
          componentType: 'text',
          pageId: 'home',
          index: 0,
          classification: ComponentClassification.editable,
          properties: const {'visible': true},
          defaultValues: const {},
          validationRules: const {},
          allowedOperations: const ['reorder', 'hide'],
          version: 1,
        ),
      ],
    });

    test('رمز المخطط', () {
      final broken = Map<String, dynamic>.from(valid)..['schema_version'] = 4;
      expect(DesignDocumentCodec.validate(broken), 'schema_version');
    });

    test('v2 rejects Modern-only theme settings', () {
      final broken = Map<String, dynamic>.from(valid)
        ..['schema_version'] = 2
        ..['theme'] = {'preset': 'modern'};
      expect(DesignDocumentCodec.validate(broken), 'theme_version');
    });

    test('v3 rejects unregistered variants and unknown theme keys', () {
      final invalidVariant = Map<String, dynamic>.from(valid)
        ..['schema_version'] = 3
        ..['theme'] = {
          'component_variants': {'product_card': 'remote_code'},
        };
      expect(
        DesignDocumentCodec.validate(invalidVariant),
        'theme_component_variant',
      );

      final unknown = Map<String, dynamic>.from(valid)
        ..['schema_version'] = 3
        ..['theme'] = {'script': 'arbitrary'};
      expect(DesignDocumentCodec.validate(unknown), 'theme_key');
    });

    test('v3 round-trips allowlisted per-screen preset overrides', () {
      final theme = DesignTheme(
        screenPresets: const {
          'home': DesignPreset.modern,
          'checkout': DesignPreset.classic,
        },
      );
      final document = Map<String, dynamic>.from(valid)
        ..['schema_version'] = 3
        ..['theme'] = theme.toJson();
      expect(DesignDocumentCodec.validate(document), isNull);
      expect(
        DesignDocumentCodec.themeOf(document).screenPresets,
        theme.screenPresets,
      );

      final unknownScreen = Map<String, dynamic>.from(document)
        ..['theme'] = {
          'screen_overrides': {'admin_console': 'modern'},
        };
      expect(DesignDocumentCodec.validate(unknownScreen), 'theme_screen_key');

      final unknownPreset = Map<String, dynamic>.from(document)
        ..['theme'] = {
          'screen_overrides': {'checkout': 'remote_widget'},
        };
      expect(
        DesignDocumentCodec.validate(unknownPreset),
        'theme_screen_preset',
      );

      final legacy = Map<String, dynamic>.from(document)
        ..['schema_version'] = 2;
      expect(DesignDocumentCodec.validate(legacy), 'theme_version');
    });

    test('صفحة لا يعرفها المدقق', () {
      final broken = Map<String, dynamic>.from(valid)
        ..['pages'] = [
          {'page': 'unknown_page', 'root': valid['pages'].first['root']},
        ];
      expect(DesignDocumentCodec.validate(broken), 'page_key');
    });

    test('معرّف مكرّر في الشجرة', () {
      final root = valid['pages'].first['root'] as Map<String, dynamic>;
      final child = (root['children'] as List).first;
      final duplicate = Map.from(child);
      final broken = Map<String, dynamic>.from(valid);
      broken['pages'] = [
        {
          'page': 'home',
          'root': {
            ...root,
            'children': [child, duplicate],
          },
        },
      ];
      expect(DesignDocumentCodec.validate(broken), 'node_duplicate');
    });

    test('خاصية غير أولية ترفض', () {
      final root = valid['pages'].first['root'] as Map<String, dynamic>;
      final child = Map<String, dynamic>.from(
        (root['children'] as List).first as Map,
      );
      child['properties'] = {
        'nested': {'bad': true},
      };
      final broken = Map<String, dynamic>.from(valid);
      broken['pages'] = [
        {
          'page': 'home',
          'root': {
            ...root,
            'children': [child],
          },
        },
      ];
      expect(DesignDocumentCodec.validate(broken), 'property_value');
    });

    test('مستند بلا صفحات يرفض', () {
      final broken = Map<String, dynamic>.from(valid)..['pages'] = [];
      expect(DesignDocumentCodec.validate(broken), 'pages');
    });
  });
}
