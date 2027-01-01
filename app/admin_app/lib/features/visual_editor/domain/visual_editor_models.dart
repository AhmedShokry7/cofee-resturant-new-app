/// Visual Editor message types for communication with Customer App preview.
///
/// SET_LANGUAGE and SET_THEME_MODE are preview-only: they change what the
/// iframe renders and never enter a draft, a published document, or the
/// customer's saved preferences. The enums mirror `PreviewMessageType` in the
/// customer app; a source-level parity test guards the wire values.
library;

import 'package:material_ui/material_ui.dart';

enum VisualEditorMessageType {
  previewReady('PREVIEW_READY'),
  previewInitialize('PREVIEW_INITIALIZE'),
  loadPage('LOAD_PAGE'),
  selectElement('SELECT_ELEMENT'),
  elementSelected('ELEMENT_SELECTED'),
  updateProperty('UPDATE_PROPERTY'),
  propertyUpdated('PROPERTY_UPDATED'),
  componentTreeUpdated('COMPONENT_TREE_UPDATED'),
  addComponent('ADD_COMPONENT'),
  removeComponent('REMOVE_COMPONENT'),
  reorderComponent('REORDER_COMPONENT'),
  applyDesignConfig('APPLY_DESIGN_CONFIG'),
  previewError('PREVIEW_ERROR'),
  previewRefresh('PREVIEW_REFRESH'),
  setLanguage('SET_LANGUAGE'),
  setThemeMode('SET_THEME_MODE'),
  setInteractiveMode('SET_INTERACTIVE_MODE'),
  saveRequest('SAVE_REQUEST');

  const VisualEditorMessageType(this.value);
  final String value;
}

/// Language shown by the customer preview. Not the admin UI locale.
enum PreviewLanguage {
  arabic('ar'),
  english('en');

  const PreviewLanguage(this.value);
  final String value;

  String get code => value.toUpperCase();

  bool get isArabic => this == PreviewLanguage.arabic;

  PreviewLanguage get other => this == PreviewLanguage.arabic
      ? PreviewLanguage.english
      : PreviewLanguage.arabic;
}

/// Light/dark mode shown by the customer preview. Not the admin app theme.
enum PreviewThemeMode {
  light('light'),
  dark('dark');

  const PreviewThemeMode(this.value);
  final String value;

  PreviewThemeMode get other => this == PreviewThemeMode.light
      ? PreviewThemeMode.dark
      : PreviewThemeMode.light;
}

/// Base message structure for Visual Editor communication
class VisualEditorMessage {
  final String protocolVersion = '1.0';
  final String messageId;
  final String sessionId;
  final VisualEditorMessageType type;
  final Map<String, dynamic> payload;

  VisualEditorMessage({
    required this.messageId,
    required this.sessionId,
    required this.type,
    required this.payload,
  });

  Map<String, dynamic> toJson() => {
    'protocolVersion': protocolVersion,
    'messageId': messageId,
    'sessionId': sessionId,
    'type': type.value,
    'payload': payload,
  };

  String toJsonString() {
    // Simple JSON encoding without external dependency
    return _encodeJson(toJson());
  }

  static VisualEditorMessage? fromJsonString(String jsonString) {
    try {
      final map = _decodeJson(jsonString);
      return VisualEditorMessage(
        messageId: map['messageId'] as String,
        sessionId: map['sessionId'] as String,
        type: VisualEditorMessageType.values.firstWhere(
          (e) => e.value == map['type'],
          orElse: () =>
              throw ArgumentError('Unknown message type: ${map['type']}'),
        ),
        payload: map['payload'] as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  static String _encodeJson(Map<String, dynamic> map) {
    final buffer = StringBuffer('{');
    var first = true;
    map.forEach((key, value) {
      if (!first) buffer.write(',');
      first = false;
      buffer.write('"$key":${_encodeValue(value)}');
    });
    buffer.write('}');
    return buffer.toString();
  }

  static String _encodeValue(dynamic value) {
    if (value == null) return 'null';
    if (value is String) return '"${value.replaceAll('"', '\\"')}"';
    if (value is num) return value.toString();
    if (value is bool) return value.toString();
    if (value is Map) {
      final buffer = StringBuffer('{');
      var first = true;
      value.forEach((k, v) {
        if (!first) buffer.write(',');
        first = false;
        buffer.write('"$k":${_encodeValue(v)}');
      });
      buffer.write('}');
      return buffer.toString();
    }
    if (value is List) {
      final buffer = StringBuffer('[');
      for (var i = 0; i < value.length; i++) {
        if (i > 0) buffer.write(',');
        buffer.write(_encodeValue(value[i]));
      }
      buffer.write(']');
      return buffer.toString();
    }
    return 'null';
  }

  static Map<String, dynamic> _decodeJson(String json) {
    // Simple JSON parsing for our message format
    // In production, use dart:convert
    return {};
  }
}

/// Component classification for editing permissions
enum ComponentClassification {
  editable,
  structural,
  protected,
  static_,
  configurableBusiness,
}

/// Represents a component that can be edited in the Visual Editor
class EditableComponent {
  /// Page-level overrides travel with the page snapshot, never as widget props.
  final Map<String, String> screenColors;
  final String componentId;
  final String componentType;
  final String pageId;
  final String? parentId;
  final int index;
  final ComponentClassification classification;
  final Map<String, dynamic> properties;
  final Map<String, dynamic> defaultValues;
  final Map<String, dynamic> validationRules;
  final List<String> allowedOperations;
  final int version;

  const EditableComponent({
    this.screenColors = const {},
    required this.componentId,
    required this.componentType,
    required this.pageId,
    this.parentId,
    required this.index,
    required this.classification,
    required this.properties,
    required this.defaultValues,
    required this.validationRules,
    required this.allowedOperations,
    required this.version,
  });

  /// These sections are sized by their native Customer widgets.
  bool get ownsGeometry => const {
    'header',
    'searchBar',
    'bannerCarousel',
    'promoBanner',
  }.contains(componentType);

  bool supportsProperty(String key) {
    if (pageId == 'categories' &&
        componentType == 'categoryList' &&
        const {'title_ar', 'title_en', 'layout'}.contains(key)) {
      return false;
    }
    if (!ownsGeometry) return true;
    if (key == 'height') {
      return componentType == 'bannerCarousel' ||
          componentType == 'promoBanner';
    }
    return !const {
      'width',
      'minWidth',
      'maxWidth',
      'minHeight',
      'maxHeight',
      'aspectRatio',
    }.contains(key);
  }

  EditableComponent copyWith({
    Map<String, String>? screenColors,
    String? componentId,
    String? componentType,
    String? pageId,
    String? parentId,
    int? index,
    ComponentClassification? classification,
    Map<String, dynamic>? properties,
    Map<String, dynamic>? defaultValues,
    Map<String, dynamic>? validationRules,
    List<String>? allowedOperations,
    int? version,
  }) => EditableComponent(
    screenColors: screenColors ?? this.screenColors,
    componentId: componentId ?? this.componentId,
    componentType: componentType ?? this.componentType,
    pageId: pageId ?? this.pageId,
    parentId: parentId ?? this.parentId,
    index: index ?? this.index,
    classification: classification ?? this.classification,
    properties: properties ?? this.properties,
    defaultValues: defaultValues ?? this.defaultValues,
    validationRules: validationRules ?? this.validationRules,
    allowedOperations: allowedOperations ?? this.allowedOperations,
    version: version ?? this.version,
  );

  bool get canEdit =>
      classification == ComponentClassification.editable ||
      classification == ComponentClassification.configurableBusiness;

  bool get canDelete => allowedOperations.contains('delete');

  bool get canDuplicate => allowedOperations.contains('duplicate');

  bool get canReorder => allowedOperations.contains('reorder');

  bool get canMove => allowedOperations.contains('move');
}

/// Page definition in the Visual Editor
class EditorPage {
  final String pageId;
  final String label;
  final String routeName;
  final bool isEditable;
  final List<String> allowedComponentTypes;

  /// فئة الصفحة في قائمة الصفحات المنسدلة (مصنّفة لا قائمة مسطّحة).
  String get category => EditorPages.categoryOf(pageId);

  const EditorPage({
    required this.pageId,
    required this.label,
    required this.routeName,
    required this.isEditable,
    required this.allowedComponentTypes,
  });
}

/// فئات قائمة الصفحات — بترتيب العرض في القائمة المنسدلة.
const List<(String, IconData, List<String>)> editorPageCategories = [
  (
    'المتجر',
    Icons.storefront_outlined,
    [
      'home',
      'categories',
      'see_all_products',
      'search',
      'product_details',
      'cart',
      'favourites',
    ],
  ),
  (
    'الافتتاح والتسجيل',
    Icons.auto_awesome_outlined,
    [
      'splash',
      'welcome',
      'onboarding',
      'auth',
      'sign_up',
      'forget_password',
      'reset_password',
      'phone_auth',
      'email_auth',
    ],
  ),
  (
    'الدفع والطلبات',
    Icons.receipt_long_outlined,
    [
      'checkout',
      'coupon',
      'payment_method',
      'add_card',
      'shipping_addresses',
      'add_address',
      'payment_success',
      'e_receipt',
      'orders',
    ],
  ),
  (
    'الحساب والإعدادات',
    Icons.tune_outlined,
    [
      'settings',
      'edit_profile',
      'saved_cards',
      'addresses',
      'address_form',
      'loyalty',
      'subscription_plans',
      'subscription_details',
      'cashier_subscription',
      'notifications',
      'notification_settings',
      'help',
      'privacy',
      'my_bundles',
      'customer_bundle_editor',
      'my_reservations',
      'reservation_form',
      'event_request_form',
      'my_product_subscriptions',
      'product_subscription_form',
      'assistant_memory',
    ],
  ),
];

/// Predefined pages that can be edited
class EditorPages {
  static const List<EditorPage> pages = [
    EditorPage(
      pageId: 'home',
      label: 'الرئيسية',
      routeName: '/',
      isEditable: true,
      allowedComponentTypes: [
        'header',
        'searchBar',
        'bannerCarousel',
        'promoBanner',
        'categoryList',
        'productStrip',
        'productGrid',
        'bundleList',
        'heading',
        'text',
        'image',
        'divider',
        'spacer',
        'column',
        'row',
        'button',
      ],
    ),
    EditorPage(
      pageId: 'categories',
      label: 'التصنيفات',
      routeName: '/categories',
      isEditable: true,
      allowedComponentTypes: [
        'categoryList',
        'heading',
        'text',
        'image',
        'divider',
        'spacer',
        'column',
        'row',
        'button',
      ],
    ),
    EditorPage(
      pageId: 'see_all_products',
      label: 'كل المنتجات',
      routeName: 'seeAllProductsRoute',
      isEditable: true,
      allowedComponentTypes: [
        'productGrid',
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'row',
      ],
    ),
    EditorPage(
      pageId: 'search',
      label: 'البحث',
      routeName: '/search',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'product_details',
      label: 'تفاصيل المنتج',
      routeName: '/product/:id',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'cart',
      label: 'السلة',
      routeName: '/cart',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'favourites',
      label: 'المفضلة',
      routeName: '/favourites',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'settings',
      label: 'الإعدادات',
      routeName: '/settings',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'splash',
      label: 'الافتتاحية',
      routeName: '/splash',
      isEditable: true,
      allowedComponentTypes: [
        'splashSettings',
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'row',
      ],
    ),
    EditorPage(
      pageId: 'welcome',
      label: 'الترحيب',
      routeName: '/welcome',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'welcomeHero',
        'welcomeTitle',
        'welcomeBody',
        'welcomeSpacing',
        'welcomeCta',
      ],
    ),
    EditorPage(
      pageId: 'onboarding',
      label: 'التعريف',
      routeName: '/onboarding',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'onboardingSlide',
        'onboardingTransition',
      ],
    ),
    EditorPage(
      pageId: 'auth',
      label: 'تسجيل الدخول',
      routeName: '/auth',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'authTitle',
        'authSubtitle',
        'authSocial',
        'authSwitchPrompt',
      ],
    ),
    EditorPage(
      pageId: 'sign_up',
      label: 'حساب جديد',
      routeName: '/sign_up',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'authTitle',
        'authSubtitle',
        'authSocial',
        'authSwitchPrompt',
      ],
    ),
    EditorPage(
      pageId: 'forget_password',
      label: 'نسيت كلمة المرور',
      routeName: '/forget_password',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'authTitle',
        'authSubtitle',
        'authSwitchPrompt',
      ],
    ),
    EditorPage(
      pageId: 'reset_password',
      label: 'إعادة التعيين',
      routeName: '/reset_password',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'authTitle',
        'authSubtitle',
      ],
    ),
    EditorPage(
      pageId: 'phone_auth',
      label: 'دخول بالهاتف',
      routeName: '/phone_auth',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'authTitle',
        'authSubtitle',
      ],
    ),
    EditorPage(
      pageId: 'email_auth',
      label: 'دخول بالبريد',
      routeName: '/email_auth',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
        'authTitle',
        'authSubtitle',
      ],
    ),
    EditorPage(
      pageId: 'checkout',
      label: 'إتمام الطلب',
      routeName: '/checkout',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'shipping_addresses',
      label: 'عناوين الشحن',
      routeName: '/shipping_addresses',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'add_address',
      label: 'إضافة عنوان',
      routeName: '/add_address',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'payment_method',
      label: 'طريقة الدفع',
      routeName: '/payment_method',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'add_card',
      label: 'إضافة بطاقة',
      routeName: '/add_card',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'payment_success',
      label: 'نجاح الدفع',
      routeName: '/payment_success',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'e_receipt',
      label: 'الإيصال',
      routeName: '/e_receipt',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'coupon',
      label: 'الكوبونات',
      routeName: '/coupon',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'orders',
      label: 'الطلبات',
      routeName: '/orders',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'edit_profile',
      label: 'تعديل الملف',
      routeName: '/edit_profile',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'saved_cards',
      label: 'البطاقات المحفوظة',
      routeName: '/saved_cards',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'addresses',
      label: 'العناوين',
      routeName: '/addresses',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'address_form',
      label: 'نموذج عنوان',
      routeName: '/address_form',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'loyalty',
      label: 'الولاء',
      routeName: '/loyalty',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'subscription_plans',
      label: 'الاشتراكات',
      routeName: '/subscription_plans',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'subscription_details',
      label: 'تفاصيل الاشتراك',
      routeName: '/subscription_details',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'cashier_subscription',
      label: 'استهلاك كاشير',
      routeName: '/cashier_subscription',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'notifications',
      label: 'الإشعارات',
      routeName: '/notifications',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'notification_settings',
      label: 'إعدادات الإشعارات',
      routeName: '/notification_settings',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'help',
      label: 'المساعدة',
      routeName: '/help',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'privacy',
      label: 'الخصوصية',
      routeName: '/privacy',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'my_bundles',
      label: 'باقاتي الشخصية',
      routeName: '/my-bundles',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'customer_bundle_editor',
      label: 'إنشاء باقة',
      routeName: '/customer-bundle-editor',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'my_reservations',
      label: 'حجوزاتي',
      routeName: '/my-reservations',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'reservation_form',
      label: 'حجز جديد',
      routeName: '/reservation-form',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'event_request_form',
      label: 'طلب مناسبة خاصة',
      routeName: '/event-request-form',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'my_product_subscriptions',
      label: 'اشتراكات المنتجات',
      routeName: '/my-product-subscriptions',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'product_subscription_form',
      label: 'اشتراك منتج جديد',
      routeName: '/product-subscription-form',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
    EditorPage(
      pageId: 'assistant_memory',
      label: 'ذاكرة المساعد',
      routeName: '/assistant_memory',
      isEditable: true,
      allowedComponentTypes: [
        'heading',
        'text',
        'image',
        'button',
        'divider',
        'spacer',
        'column',
      ],
    ),
  ];

  static EditorPage? findById(String pageId) {
    for (final page in pages) {
      if (page.pageId == pageId) return page;
    }
    return null;
  }

  /// فئة الصفحة كما تظهر كترويسة مجموعة في القائمة المنسدلة.
  static String categoryOf(String pageId) {
    for (final (label, _, ids) in editorPageCategories) {
      if (ids.contains(pageId)) return label;
    }
    return 'صفحات أخرى';
  }

  static List<EditorPage> get editablePages =>
      pages.where((p) => p.isEditable).toList();
}

/// وجهة معاينة في تطبيق العميل: صفحة يفتحها الموظف في المحاكي.
///
/// منفصلة عن [EditorPages] عمدًا: صفحات المستند مفاتيح يشدّقها النشر
/// (`app_design_is_valid`)، أما وجهات المعاينة فكل شاشة في التطبيق —
/// يُفتح بعضها للتحرير (الرئيسية والتصنيفات) والبقية معاينة قراءة فقط.
class PreviewPage {
  const PreviewPage({
    required this.pageId,
    required this.label,
    required this.isEditable,
  });

  /// المعرّف الذي يُرسل للمعاينة في رسالة LOAD_PAGE.
  final String pageId;
  final String label;

  /// هل تُفتح هذه الصفحة للتحرير في المحرر، أم معاينة قراءة فقط.
  final bool isEditable;
}

/// جرد شاشات تطبيق العميل بالترتيب الذي يراه الزبون: من الافتتاحية
/// إلى آخر شاشة — كل شاشة بلا وسيطات تُبنى بمسارها الثابت.
///
/// الشاشات التي تحتاج كائنات (تفاصيل منتج، باقة، طلب…) تُفتح من داخل
/// شاشاتها ولا تُبنى من مسار مجهول الحمولة، فليست هنا.
class PreviewPages {
  PreviewPages._();

  static final List<PreviewPage> all = List.unmodifiable([
    for (final page in EditorPages.pages)
      PreviewPage(
        pageId: page.pageId,
        label: page.label,
        isEditable: page.isEditable,
      ),
  ]);
}
