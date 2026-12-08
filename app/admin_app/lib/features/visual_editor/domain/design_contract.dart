/// عقد مستند التصميم بين محرّر الأدمن وقارئ تطبيق العميل.
///
/// الحزمتان لا تستورد إحداهما الأخرى: المفاتيح نفسها مكتوبة هنا وفي
/// `lib/features/design/data/model/published_design.dart` لدى تطبيق العميل،
/// وحرس التطابق (`test/design_theme_contract_parity_test.dart` هناك) يقرأ
/// النصّ من الملفين ويمنع انزياح أي مفتاح في طرف دون الآخر.
///
/// هذه القوائم ليست اختيارية: `core.app_design_is_valid` (migrations 226/227)
/// ترفض النشر بأي مفتاح خارجها، فالمصدر الأول للعقد قاعدة البيانات، ويلتزم
/// بها المحرّر وقارئ الهاتف.
library;

/// أدوار الألوان في طبقة `theme` — نفس مفاتيح `ThemeColorRole` لدى العميل.
enum DesignColorRole {
  primary('primary'),
  secondary('secondary'),
  background('background'),
  surface('surface'),
  textPrimary('text_primary'),
  textSecondary('text_secondary'),
  border('border'),
  success('success'),
  error('error'),
  disabled('disabled');

  const DesignColorRole(this.key);

  final String key;
}

enum DesignPreset {
  classic('classic'),
  modern('modern');

  const DesignPreset(this.key);
  final String key;

  static DesignPreset? parse(Object? value) => switch (value) {
    'classic' => classic,
    'modern' => modern,
    _ => null,
  };
}

enum DesignMotionPreset {
  reduced('reduced'),
  standard('standard'),
  expressive('expressive');

  const DesignMotionPreset(this.key);
  final String key;

  static DesignMotionPreset? parse(Object? value) => switch (value) {
    'reduced' => reduced,
    'standard' => standard,
    'expressive' => expressive,
    _ => null,
  };
}

enum DesignSpacingScale {
  compact('compact', 0.92),
  balanced('balanced', 1),
  spacious('spacious', 1.12);

  const DesignSpacingScale(this.key, this.factor);
  final String key;
  final double factor;

  static DesignSpacingScale? parse(Object? value) => switch (value) {
    'compact' => compact,
    'balanced' => balanced,
    'spacious' => spacious,
    _ => null,
  };
}

enum DesignProductCardVariant {
  classic('classic'),
  editorial('editorial'),
  compact('compact');

  const DesignProductCardVariant(this.key);
  final String key;

  static DesignProductCardVariant? parse(Object? value) => switch (value) {
    'classic' => classic,
    'editorial' => editorial,
    'compact' => compact,
    _ => null,
  };
}

enum DesignHomeHeaderVariant {
  classic('classic'),
  editorial('editorial');

  const DesignHomeHeaderVariant(this.key);
  final String key;

  static DesignHomeHeaderVariant? parse(Object? value) => switch (value) {
    'classic' => classic,
    'editorial' => editorial,
    _ => null,
  };
}

enum DesignBottomNavigationVariant {
  classic('classic'),
  floating('floating');

  const DesignBottomNavigationVariant(this.key);
  final String key;

  static DesignBottomNavigationVariant? parse(Object? value) => switch (value) {
    'classic' => classic,
    'floating' => floating,
    _ => null,
  };
}

/// Only app-owned built-in variants are serialized; config cannot describe
/// executable widgets or select arbitrary routes.
class DesignComponentVariants {
  const DesignComponentVariants({
    this.productCard = DesignProductCardVariant.classic,
    this.homeHeader = DesignHomeHeaderVariant.classic,
    this.bottomNavigation = DesignBottomNavigationVariant.classic,
  });

  static const none = DesignComponentVariants();
  static const modern = DesignComponentVariants(
    productCard: DesignProductCardVariant.editorial,
    homeHeader: DesignHomeHeaderVariant.editorial,
    bottomNavigation: DesignBottomNavigationVariant.floating,
  );

  final DesignProductCardVariant productCard;
  final DesignHomeHeaderVariant homeHeader;
  final DesignBottomNavigationVariant bottomNavigation;

  bool get isNeutral =>
      productCard == DesignProductCardVariant.classic &&
      homeHeader == DesignHomeHeaderVariant.classic &&
      bottomNavigation == DesignBottomNavigationVariant.classic;

  Map<String, String> toJson({bool includeClassic = false}) => {
    if (includeClassic || productCard != DesignProductCardVariant.classic)
      'product_card': productCard.key,
    if (includeClassic || homeHeader != DesignHomeHeaderVariant.classic)
      'home_header': homeHeader.key,
    if (includeClassic ||
        bottomNavigation != DesignBottomNavigationVariant.classic)
      'bottom_navigation': bottomNavigation.key,
  };

  static DesignComponentVariants? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    const keys = {'product_card', 'home_header', 'bottom_navigation'};
    if (raw.keys.any((key) => key is! String || !keys.contains(key))) {
      return null;
    }
    final productCard = raw.containsKey('product_card')
        ? DesignProductCardVariant.parse(raw['product_card'])
        : DesignProductCardVariant.classic;
    final homeHeader = raw.containsKey('home_header')
        ? DesignHomeHeaderVariant.parse(raw['home_header'])
        : DesignHomeHeaderVariant.classic;
    final bottomNavigation = raw.containsKey('bottom_navigation')
        ? DesignBottomNavigationVariant.parse(raw['bottom_navigation'])
        : DesignBottomNavigationVariant.classic;
    if (productCard == null || homeHeader == null || bottomNavigation == null) {
      return null;
    }
    return DesignComponentVariants(
      productCard: productCard,
      homeHeader: homeHeader,
      bottomNavigation: bottomNavigation,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DesignComponentVariants &&
      other.productCard == productCard &&
      other.homeHeader == homeHeader &&
      other.bottomNavigation == bottomNavigation;

  @override
  int get hashCode => Object.hash(productCard, homeHeader, bottomNavigation);
}

/// عقود المستند: صفحات ومكونات ومصادر بيانات، بمفاتيح المنشور.
abstract final class DesignContract {
  DesignContract._();

  /// مفاتيح الصفحات التي تقبلها `app_design_is_valid` (226).
  static const List<String> pageKeys = [
    'splash',
    'welcome',
    'onboarding',
    'auth',
    'sign_up',
    'forget_password',
    'reset_password',
    'phone_auth',
    'email_auth',
    'home',
    'categories',
    'see_all_products',
    'search',
    'product_details',
    'cart',
    'favourites',
    'settings',
    'checkout',
    'shipping_addresses',
    'add_address',
    'payment_method',
    'add_card',
    'payment_success',
    'e_receipt',
    'coupon',
    'orders',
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
  ];

  /// حد الصفحات في المستند الواحد، كما يتحقق منه `app_design_is_valid`.
  static const int maxPages = 48;

  /// أنواع العقد التي يرسمها الهاتف (DesignWidgetTypes لدى العميل).
  static const String pageHome = 'page.home';
  static const String header = 'section.header';
  static const String searchBar = 'section.search_bar';
  static const String bannerCarousel = 'section.banner_carousel';
  static const String categoryList = 'section.category_list';
  static const String promoBanner = 'section.promo_banner';
  static const String productStrip = 'section.product_strip';
  static const String bundleList = 'section.bundle_list';

  /// أنواع الأقسام التي يرسمها الهاتف. القيم نصّية عمدًا: النصّ المكتوب
  /// هو العقدة التي يقرؤها حرس التطابق من هذا الملف لا من الاستيراد.
  static const List<String> sectionTypes = [
    'section.header',
    'section.search_bar',
    'section.banner_carousel',
    'section.category_list',
    'section.promo_banner',
    'section.product_strip',
    'section.bundle_list',
    'section.text',
    'section.row',
    'section.heading',
    'section.button',
    'section.image',
    'section.divider',
    'section.spacer',
    'section.product_grid',
    'section.column',

    /// عقد الشاشات المدمجة: لا يرسمها محرك الأقسام الحرّة، بل تقرؤها
    /// مكوّنات الشاشة نفسها (published_design لدى العميل) — خاصية فارغة
    /// تعني «كما هو»، و`visible: false` تعني إخفاء المكوّن الأصلي.
    'splash.settings',
    'welcome.hero',
    'welcome.title',
    'welcome.body',
    'welcome.spacing',
    'welcome.cta',
    'onboarding.slide',
    'onboarding.transition',
    'auth.title',
    'auth.subtitle',
    'auth.social',
    'auth.switch_prompt',
  ];

  /// مصادر البيانات المميزة للأقسام المتشابهة (DesignDataSources لدى العميل).
  static const String featured = 'catalog.featured';
  static const String recommendations = 'catalog.recommendations';

  /// أنواع المحتوى الحر والهياكل، بمفاتيح العقد كما يرسمها الهاتف.
  static const String row = 'section.row';
  static const String text = 'section.text';
  static const String heading = 'section.heading';
  static const String button = 'section.button';
  static const String image = 'section.image';
  static const String divider = 'section.divider';
  static const String spacer = 'section.spacer';
  static const String productGrid = 'section.product_grid';
  static const String column = 'section.column';

  /// عقد الشاشات المدمجة، بمفاتيح العقد كما تقرؤها شاشات العميل
  /// (DesignWidgetTypes لدى العميل). خاصية فارغة تعني «كما هو»، و
  /// `visible: false` تعني إخفاء المكوّن الأصلي.
  static const String splashSettings = 'splash.settings';
  static const String welcomeHero = 'welcome.hero';
  static const String welcomeTitle = 'welcome.title';
  static const String welcomeBody = 'welcome.body';
  static const String welcomeSpacing = 'welcome.spacing';
  static const String welcomeCta = 'welcome.cta';
  static const String onboardingSlide = 'onboarding.slide';
  static const String onboardingTransition = 'onboarding.transition';
  static const String authTitle = 'auth.title';
  static const String authSubtitle = 'auth.subtitle';
  static const String authSocial = 'auth.social';
  static const String authSwitchPrompt = 'auth.switch_prompt';

  /// أسماء مقاييس النص التي تعيدها `app_design_is_valid`.
  static const List<String> textScales = [
    'default',
    'compact',
    'comfortable',
    'large',
  ];

  /// أسماء مقاييس التقويس التي تعيدها `app_design_is_valid`.
  static const List<String> radiusScales = [
    'default',
    'sharp',
    'soft',
    'round',
    'pill',
  ];

  /// مضاعفات الخط: الأرقام نفسها في `_textFactors` لدى العميل.
  static const Map<String, double> textFactors = <String, double>{
    'default': 1,
    'compact': 0.9,
    'comfortable': 1.05,
    'large': 1.15,
  };

  /// رقم المخطط الذي يقرؤه الهاتف ويعيده المدقق الحي.
  static const int readableSchemaVersion = 3;

  /// A legacy-shaped edit can stay on schema v2; Modern/configured rendering
  /// fields opt into v3 without forcing old customer documents forward.
  static const int legacyThemeSchemaVersion = 2;

  static final RegExp _appVersionPattern = RegExp(
    r'^(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})$',
  );

  static List<int>? _appVersionParts(String? version) {
    if (version == null || !_appVersionPattern.hasMatch(version)) return null;
    return version.split('.').map(int.parse).toList(growable: false);
  }

  static bool isValidAppVersion(String? version) =>
      _appVersionParts(version) != null;

  static bool appVersionMeetsMinimum(String? current, String? minimum) {
    final currentParts = _appVersionParts(current);
    final minimumParts = _appVersionParts(minimum);
    if (currentParts == null || minimumParts == null) return false;
    for (var index = 0; index < currentParts.length; index++) {
      if (currentParts[index] != minimumParts[index]) {
        return currentParts[index] > minimumParts[index];
      }
    }
    return true;
  }
}

/// طبقة الشكل كما تحملها وثيقة الأدمن داخل `theme`.
///
/// دور غائب يعني «دع ما عند الزبون كما هو» — قارئ العميل يجيب عن الغائب
/// بأصل اللون، فلا طبقة فارغة تعني لا تدخل في الشكل.
class DesignTheme {
  const DesignTheme({
    this.colors = const <DesignColorRole, String>{},
    this.textScale,
    this.radiusScale,
    this.appNameAr,
    this.appNameEn,
    this.logoUrl,
    this.minimumAppVersion,
    this.preset = DesignPreset.classic,
    this.motionPreset = DesignMotionPreset.standard,
    this.spacingScale = DesignSpacingScale.balanced,
    DesignComponentVariants? componentVariants,
    this.screenPresets = const <String, DesignPreset>{},
  }) : componentVariants =
           componentVariants ??
           (preset == DesignPreset.modern
               ? DesignComponentVariants.modern
               : DesignComponentVariants.none);

  /// طبقة محايدة: لا لون ولا مقياس ولا هوية. تُسلسل إلى مستند بلا `theme`
  /// على الإطلاق.
  static const DesignTheme none = DesignTheme();

  /// الأدوار المكتوبة، قيمها `#RRGGBB` أو `#AARRGGBB` كما تُدقق في SQL.
  final Map<DesignColorRole, String> colors;

  /// اسم المقياس من [DesignContract.textScales]، أو null لأصله.
  final String? textScale;

  /// اسم المقياس من [DesignContract.radiusScales]، أو null لأصله.
  final String? radiusScale;

  /// هوية التطبيق: الاسم بالعربي والإنجليزي، ورابط اللوجو. الفارغ يعني
  /// هوية التطبيق المضمّنة كما هي اليوم.
  final String? appNameAr;
  final String? appNameEn;
  final String? logoUrl;
  final String? minimumAppVersion;

  final DesignPreset preset;
  final DesignMotionPreset motionPreset;
  final DesignSpacingScale spacingScale;
  final DesignComponentVariants componentVariants;

  /// Optional built-in preset overrides keyed by the existing customer page
  /// contract. Unknown screens are rejected by document validation.
  final Map<String, DesignPreset> screenPresets;

  static bool _nonEmpty(String? value) =>
      value != null && value.trim().isNotEmpty;

  bool get _hasBrand =>
      _nonEmpty(appNameAr) || _nonEmpty(appNameEn) || _nonEmpty(logoUrl);

  bool get isEmpty =>
      colors.isEmpty &&
      textScale == null &&
      radiusScale == null &&
      minimumAppVersion == null &&
      !_hasBrand &&
      preset == DesignPreset.classic &&
      motionPreset == DesignMotionPreset.standard &&
      spacingScale == DesignSpacingScale.balanced &&
      componentVariants.isNeutral &&
      screenPresets.isEmpty;

  /// True when a document requires the v3 allowlisted renderer contract.
  bool get requiresV3 =>
      preset != DesignPreset.classic ||
      motionPreset != DesignMotionPreset.standard ||
      spacingScale != DesignSpacingScale.balanced ||
      minimumAppVersion != null ||
      !componentVariants.isNeutral ||
      screenPresets.isNotEmpty;

  /// كما ستقرأها القاعدة والهاتف. طبقة محايدة تُسلسل إلى null لا إلى `{}` —
  /// الفارغ غيابٌ لا طبقة، والمدقق الحي يقبل الغياب لا الطبقة الهشة.
  Map<String, dynamic>? toJson() {
    if (isEmpty) return null;
    return {
      if (colors.isNotEmpty)
        'colors': {
          for (final entry in colors.entries) entry.key.key: entry.value,
        },
      if (textScale != null) 'text_scale': textScale,
      if (radiusScale != null) 'radius_scale': radiusScale,
      if (minimumAppVersion != null) 'min_app_version': minimumAppVersion,
      if (_hasBrand)
        'brand': {
          if (_nonEmpty(appNameAr)) 'name_ar': appNameAr!.trim(),
          if (_nonEmpty(appNameEn)) 'name_en': appNameEn!.trim(),
          if (_nonEmpty(logoUrl)) 'logo_url': logoUrl!.trim(),
        },
      if (preset != DesignPreset.classic) 'preset': preset.key,
      if (motionPreset != DesignMotionPreset.standard)
        'motion_preset': motionPreset.key,
      if (spacingScale != DesignSpacingScale.balanced)
        'spacing_scale': spacingScale.key,
      if (!componentVariants.isNeutral || preset == DesignPreset.modern)
        'component_variants': componentVariants.toJson(
          includeClassic: preset == DesignPreset.modern,
        ),
      if (screenPresets.isNotEmpty)
        'screen_overrides': {
          for (final entry in screenPresets.entries) entry.key: entry.value.key,
        },
    };
  }

  /// قراءة متسامحة: مفتاح مجهول أو قيمة ليست لونًا تُسقط دورها ولا تُهجر
  /// الطبقة. مطابق لسلوك `PublishedTheme.fromJson` لدى العميل.
  static DesignTheme fromJson(Object? raw) {
    if (raw is! Map) return none;
    final colors = <DesignColorRole, String>{};
    final rawColors = raw['colors'];
    if (rawColors is Map) {
      for (final entry in rawColors.entries) {
        final role = _roleOfKey(entry.key);
        if (role != null && entry.value is String) {
          colors[role] = entry.value as String;
        }
      }
    }
    final scale = raw['text_scale'];
    final radius = raw['radius_scale'];
    final brand = raw['brand'] is Map ? raw['brand'] as Map : null;
    String? text(Object? value) =>
        value is String && value.trim().isNotEmpty ? value.trim() : null;
    final preset = DesignPreset.parse(raw['preset']) ?? DesignPreset.classic;
    final screenPresets = <String, DesignPreset>{};
    final rawScreenOverrides = raw['screen_overrides'];
    if (rawScreenOverrides is Map) {
      for (final entry in rawScreenOverrides.entries) {
        final screen = entry.key;
        final screenPreset = DesignPreset.parse(entry.value);
        if (screen is String &&
            DesignContract.pageKeys.contains(screen) &&
            screenPreset != null) {
          screenPresets[screen] = screenPreset;
        }
      }
    }
    return DesignTheme(
      colors: colors,
      textScale: scale is String ? scale : null,
      radiusScale: radius is String ? radius : null,
      appNameAr: text(brand?['name_ar']),
      appNameEn: text(brand?['name_en']),
      logoUrl: text(brand?['logo_url']),
      minimumAppVersion:
          raw['min_app_version'] is String &&
              DesignContract.isValidAppVersion(raw['min_app_version'] as String)
          ? raw['min_app_version'] as String
          : null,
      preset: preset,
      motionPreset:
          DesignMotionPreset.parse(raw['motion_preset']) ??
          DesignMotionPreset.standard,
      spacingScale:
          DesignSpacingScale.parse(raw['spacing_scale']) ??
          DesignSpacingScale.balanced,
      componentVariants: raw.containsKey('component_variants')
          ? DesignComponentVariants.tryFromJson(raw['component_variants']) ??
                DesignComponentVariants.none
          : preset == DesignPreset.modern
          ? DesignComponentVariants.modern
          : DesignComponentVariants.none,
      screenPresets: screenPresets,
    );
  }

  DesignPreset presetForScreen(String screenKey) =>
      screenPresets[screenKey] ?? preset;

  bool get requiresModernApproval =>
      preset == DesignPreset.modern ||
      screenPresets.containsValue(DesignPreset.modern);

  DesignComponentVariants componentVariantsForScreen(String screenKey) {
    final override = screenPresets[screenKey];
    if (override == null) return componentVariants;
    return override == DesignPreset.modern
        ? DesignComponentVariants.modern
        : DesignComponentVariants.none;
  }

  static DesignColorRole? _roleOfKey(Object? key) {
    for (final role in DesignColorRole.values) {
      if (role.key == key) return role;
    }
    return null;
  }
}
