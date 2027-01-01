import 'package:new_coffee/core/app_version.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:new_coffee/core/locale/app_locale.dart';

const Set<String> _themeScreenKeys = {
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
};

/// The preset is an allowlisted built-in renderer. Missing values preserve the
/// existing customer UI as Classic; remote configuration never names code.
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

enum DesignRadiusScale {
  defaultScale('default', 1),
  sharp('sharp', 0.5),
  soft('soft', 1.25),
  round('round', 1.75),
  pill('pill', 3);

  const DesignRadiusScale(this.key, this.factor);
  final String key;
  final double factor;

  static DesignRadiusScale? parse(Object? value) => switch (value) {
    'default' => defaultScale,
    'sharp' => sharp,
    'soft' => soft,
    'round' => round,
    'pill' => pill,
    _ => null,
  };
}

enum ProductCardVariant {
  classic('classic'),
  editorial('editorial'),
  compact('compact');

  const ProductCardVariant(this.key);
  final String key;

  static ProductCardVariant? parse(Object? value) => switch (value) {
    'classic' => classic,
    'editorial' => editorial,
    'compact' => compact,
    _ => null,
  };
}

enum HomeHeaderVariant {
  classic('classic'),
  editorial('editorial');

  const HomeHeaderVariant(this.key);
  final String key;

  static HomeHeaderVariant? parse(Object? value) => switch (value) {
    'classic' => classic,
    'editorial' => editorial,
    _ => null,
  };
}

enum BottomNavigationVariant {
  classic('classic'),
  floating('floating');

  const BottomNavigationVariant(this.key);
  final String key;

  static BottomNavigationVariant? parse(Object? value) => switch (value) {
    'classic' => classic,
    'floating' => floating,
    _ => null,
  };
}

/// Typed values for the first shared customer components covered by presets.
/// Every variant maps to an app-owned implementation.
class DesignComponentVariants {
  const DesignComponentVariants({
    this.productCard = ProductCardVariant.classic,
    this.homeHeader = HomeHeaderVariant.classic,
    this.bottomNavigation = BottomNavigationVariant.classic,
  });

  static const none = DesignComponentVariants();
  static const modern = DesignComponentVariants(
    productCard: ProductCardVariant.editorial,
    homeHeader: HomeHeaderVariant.editorial,
    bottomNavigation: BottomNavigationVariant.floating,
  );

  final ProductCardVariant productCard;
  final HomeHeaderVariant homeHeader;
  final BottomNavigationVariant bottomNavigation;

  bool get isNeutral =>
      productCard == ProductCardVariant.classic &&
      homeHeader == HomeHeaderVariant.classic &&
      bottomNavigation == BottomNavigationVariant.classic;

  Map<String, String> toJson({bool includeClassic = false}) => {
    if (includeClassic || productCard != ProductCardVariant.classic)
      'product_card': productCard.key,
    if (includeClassic || homeHeader != HomeHeaderVariant.classic)
      'home_header': homeHeader.key,
    if (includeClassic || bottomNavigation != BottomNavigationVariant.classic)
      'bottom_navigation': bottomNavigation.key,
  };

  static DesignComponentVariants? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    const keys = {'product_card', 'home_header', 'bottom_navigation'};
    if (raw.keys.any((key) => key is! String || !keys.contains(key))) {
      return null;
    }
    final productCard = raw.containsKey('product_card')
        ? ProductCardVariant.parse(raw['product_card'])
        : ProductCardVariant.classic;
    final homeHeader = raw.containsKey('home_header')
        ? HomeHeaderVariant.parse(raw['home_header'])
        : HomeHeaderVariant.classic;
    final bottomNavigation = raw.containsKey('bottom_navigation')
        ? BottomNavigationVariant.parse(raw['bottom_navigation'])
        : BottomNavigationVariant.classic;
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

/// أدوار الألوان التي يملكها مستند التصميم المنشور.
///
/// المفاتيح عقد مع لوحة الأدمن ومنشور القاعدة: ما يُطبع في `theme.colors` هو
/// `key` هنا بالحرف. الاختلاف أن القارئ هنا لا يعرف أسماء مقروءة — اللوحة وحدها
/// تسمّي، فالزبون لا يرى قائمة أدوار.
enum ThemeColorRole {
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

  const ThemeColorRole(this.key);

  final String key;

  static ThemeColorRole? ofKey(String? key) {
    for (final role in ThemeColorRole.values) {
      if (role.key == key) return role;
    }
    return null;
  }
}

/// طبقة الشكل كما نشرها الموظف، فوققة لا تصميم كامل.
///
/// الدور الغائب يعني «دع ما عند الزبون كما هو»: لا أسود ولا رمادي من عند القارئ.
/// كذلك تُقرأ طبقة فارغة على أنها لا طبقة، فيبقى الرسم يومَ النشر مطابقًا لرسم
/// اليوم حرفيًا.
class PublishedTheme {
  const PublishedTheme({
    this.colors = const <ThemeColorRole, Color>{},
    this.textFactor = 1,
    this.appNameAr,
    this.appNameEn,
    this.logoUrl,
    this.minimumAppVersion,
    this.preset = DesignPreset.classic,
    this.motionPreset = DesignMotionPreset.standard,
    this.spacingScale = DesignSpacingScale.balanced,
    this.radiusScale = DesignRadiusScale.defaultScale,
    DesignComponentVariants? componentVariants,
    this.screenPresets = const <String, DesignPreset>{},
  }) : componentVariants =
           componentVariants ??
           (preset == DesignPreset.modern
               ? DesignComponentVariants.modern
               : DesignComponentVariants.none);

  static const PublishedTheme none = PublishedTheme();

  final Map<ThemeColorRole, Color> colors;

  /// مضاعف الخط: `default` وقيمته 1، فالنشر الذي لم يلمس المقياس لا يُكبّر حرفًا.
  final double textFactor;

  /// هوية التطبيق كما نشرها الموظف من المحرر: الاسم ورابط اللوجو.
  /// الغائب يعني اسم ولحظة التطبيق الأصلية — لا اختلاق ولا فراغ.
  final String? appNameAr;
  final String? appNameEn;
  final String? logoUrl;

  /// Minimum customer build that can safely render this published design.
  final String? minimumAppVersion;

  final DesignPreset preset;
  final DesignMotionPreset motionPreset;
  final DesignSpacingScale spacingScale;
  final DesignRadiusScale radiusScale;
  final DesignComponentVariants componentVariants;
  final Map<String, DesignPreset> screenPresets;

  /// اسم الهوية للغة المعروضة، مع السقوط على اللغة الأخرى ثم null.
  String? brandName({required bool isArabic}) {
    final preferred = (isArabic ? appNameAr : appNameEn)?.trim();
    if (preferred != null && preferred.isNotEmpty) return preferred;
    final other = (isArabic ? appNameEn : appNameAr)?.trim();
    return (other != null && other.isNotEmpty) ? other : null;
  }

  bool get hasBrand =>
      _nonEmpty(appNameAr) || _nonEmpty(appNameEn) || _nonEmpty(logoUrl);

  bool get isNeutral =>
      colors.isEmpty &&
      textFactor == 1 &&
      !hasBrand &&
      minimumAppVersion == null &&
      preset == DesignPreset.classic &&
      motionPreset == DesignMotionPreset.standard &&
      spacingScale == DesignSpacingScale.balanced &&
      radiusScale == DesignRadiusScale.defaultScale &&
      componentVariants.isNeutral &&
      screenPresets.isEmpty;

  static bool _nonEmpty(String? value) =>
      value != null && value.trim().isNotEmpty;

  /// طبقة كما ستُقرأ مجددًا: عقد واحد في كلا الاتجاهين. تستعمل للإرسال
  /// الراجع إلى محرّر الأدمن (COMPONENT_TREE_UPDATED) لا للحفظ.
  Map<String, dynamic> toJson() => {
    if (colors.isNotEmpty)
      'colors': {
        for (final entry in colors.entries) entry.key.key: _hex(entry.value),
      },
    if (textFactor != 1) 'text_scale': _scaleName(textFactor),
    if (hasBrand)
      'brand': {
        if (_nonEmpty(appNameAr)) 'name_ar': appNameAr!.trim(),
        if (_nonEmpty(appNameEn)) 'name_en': appNameEn!.trim(),
        if (_nonEmpty(logoUrl)) 'logo_url': logoUrl!.trim(),
      },
    if (minimumAppVersion != null) 'min_app_version': minimumAppVersion,
    if (preset != DesignPreset.classic) 'preset': preset.key,
    if (motionPreset != DesignMotionPreset.standard)
      'motion_preset': motionPreset.key,
    if (spacingScale != DesignSpacingScale.balanced)
      'spacing_scale': spacingScale.key,
    if (radiusScale != DesignRadiusScale.defaultScale)
      'radius_scale': radiusScale.key,
    if (!componentVariants.isNeutral || preset == DesignPreset.modern)
      'component_variants': componentVariants.toJson(
        includeClassic: preset == DesignPreset.modern,
      ),
    if (screenPresets.isNotEmpty)
      'screen_overrides': {
        for (final entry in screenPresets.entries) entry.key: entry.value.key,
      },
  };

  static String _hex(Color color) {
    final value = color.toARGB32();
    final hasAlpha = (value >> 24) != 0xFF;
    final encoded = hasAlpha ? value : value & 0xFFFFFF;
    return '#${encoded.toRadixString(16).padLeft(hasAlpha ? 8 : 6, '0').toUpperCase()}';
  }

  /// الاسم كما هو في [_textFactors]؛ غير موجود يعني طبقة من مصدر آخر —
  /// تُرسل بدون مقياس لا باسم مختلق.
  static String? _scaleName(double factor) {
    for (final entry in _textFactors.entries) {
      if (entry.value == factor) return entry.key;
    }
    return null;
  }

  Color? color(ThemeColorRole role) => colors[role];

  /// Returns the selected built-in preset for one known page. Missing or
  /// unknown keys inherit the global preset, preserving Classic by default.
  DesignPreset presetForScreen(String screenKey) =>
      screenPresets[screenKey] ?? preset;

  DesignComponentVariants componentVariantsForScreen(String screenKey) {
    final override = screenPresets[screenKey];
    if (override == null) return componentVariants;
    return override == DesignPreset.modern
        ? DesignComponentVariants.modern
        : DesignComponentVariants.none;
  }

  /// تساوي بالمحتوى: إعادة قراءة أعطت الطبقة نفسها لا تُعيد بناء الشاشة كلها.
  @override
  bool operator ==(Object other) =>
      other is PublishedTheme &&
      other.textFactor == textFactor &&
      other.appNameAr == appNameAr &&
      other.appNameEn == appNameEn &&
      other.logoUrl == logoUrl &&
      other.minimumAppVersion == minimumAppVersion &&
      other.preset == preset &&
      other.motionPreset == motionPreset &&
      other.spacingScale == spacingScale &&
      other.radiusScale == radiusScale &&
      other.componentVariants == componentVariants &&
      _sameScreenPresets(other.screenPresets) &&
      _sameColors(other.colors);

  @override
  int get hashCode => Object.hash(
    textFactor,
    Object.hashAllUnordered(
      colors.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    appNameAr,
    appNameEn,
    logoUrl,
    minimumAppVersion,
    preset,
    motionPreset,
    spacingScale,
    radiusScale,
    componentVariants,
    Object.hashAllUnordered(
      screenPresets.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
  );

  bool _sameScreenPresets(Map<String, DesignPreset> other) {
    if (other.length != screenPresets.length) return false;
    for (final entry in screenPresets.entries) {
      if (other[entry.key] != entry.value) return false;
    }
    return true;
  }

  bool _sameColors(Map<ThemeColorRole, Color> other) {
    if (other.length != colors.length) return false;
    for (final entry in colors.entries) {
      if (other[entry.key] != entry.value) return false;
    }
    return true;
  }

  /// قراءة متسامحة عمدًا.
  ///
  /// القاعدة ترفض المستند غير الصالح قبل النشر، لكن الصف قد يُكتب من مصدر آخر أو
  /// يُقرأ بعد ترقية لم يعرفها هذا التطبيق. هنا الثمن شاشة زبون: سطر لا يُفهم
  /// يترك الألوان كما كانت، ولا يترك صفحة بيضاء. المفتاح المجهول والقيمة غير
  /// اللون يُتجاهلان دورًا دورًا، ولا يُهجر المستند كله لأجلهما.
  static PublishedTheme fromJson(Object? raw) {
    if (raw is! Map) return none;
    final map = raw;
    final colors = <ThemeColorRole, Color>{};
    final rawColors = map['colors'];
    if (rawColors is Map) {
      for (final entry in rawColors.entries) {
        final role = ThemeColorRole.ofKey(entry.key);
        final color = _color(entry.value);
        if (role != null && color != null) colors[role] = color;
      }
    }
    final scale = map['text_scale'];
    final factor = scale is String ? _textFactors[scale] : null;
    final brand = map['brand'] is Map ? map['brand'] as Map : null;
    String? text(Object? value) =>
        value is String && value.trim().isNotEmpty ? value.trim() : null;
    final appNameAr = text(brand?['name_ar']);
    final appNameEn = text(brand?['name_en']);
    final logoUrl = text(brand?['logo_url']);
    final minimumAppVersion = map['min_app_version'];
    final preset = DesignPreset.parse(map['preset']) ?? DesignPreset.classic;
    final screenPresets = <String, DesignPreset>{};
    final rawScreenOverrides = map['screen_overrides'];
    if (rawScreenOverrides is Map) {
      for (final entry in rawScreenOverrides.entries) {
        final screenPreset = DesignPreset.parse(entry.value);
        if (entry.key is String &&
            _themeScreenKeys.contains(entry.key) &&
            screenPreset != null) {
          screenPresets[entry.key as String] = screenPreset;
        }
      }
    }
    final theme = PublishedTheme(
      colors: colors,
      textFactor: factor ?? 1,
      appNameAr: appNameAr,
      appNameEn: appNameEn,
      logoUrl: logoUrl,
      minimumAppVersion: minimumAppVersion is String ? minimumAppVersion : null,
      preset: preset,
      motionPreset:
          DesignMotionPreset.parse(map['motion_preset']) ??
          DesignMotionPreset.standard,
      spacingScale:
          DesignSpacingScale.parse(map['spacing_scale']) ??
          DesignSpacingScale.balanced,
      radiusScale:
          DesignRadiusScale.parse(map['radius_scale']) ??
          DesignRadiusScale.defaultScale,
      componentVariants: map.containsKey('component_variants')
          ? DesignComponentVariants.tryFromJson(map['component_variants']) ??
                DesignComponentVariants.none
          : preset == DesignPreset.modern
          ? DesignComponentVariants.modern
          : DesignComponentVariants.none,
      screenPresets: screenPresets,
    );
    return theme.isNeutral ? none : theme;
  }

  /// Strictly accepts only renderer-owned keys and bounded values so invalid
  /// remote configuration falls back as a whole instead of half applying.
  static bool isValid(Object? raw) {
    if (raw is! Map) return false;
    const keys = {
      'colors',
      'text_scale',
      'radius_scale',
      'brand',
      'preset',
      'motion_preset',
      'spacing_scale',
      'component_variants',
      'min_app_version',
      'screen_overrides',
    };
    if (raw.keys.any((key) => key is! String || !keys.contains(key))) {
      return false;
    }
    if (raw.containsKey('preset') &&
        DesignPreset.parse(raw['preset']) == null) {
      return false;
    }
    if (raw.containsKey('motion_preset') &&
        DesignMotionPreset.parse(raw['motion_preset']) == null) {
      return false;
    }
    if (raw.containsKey('spacing_scale') &&
        DesignSpacingScale.parse(raw['spacing_scale']) == null) {
      return false;
    }
    if (raw.containsKey('component_variants') &&
        DesignComponentVariants.tryFromJson(raw['component_variants']) ==
            null) {
      return false;
    }
    if (raw.containsKey('screen_overrides')) {
      final overrides = raw['screen_overrides'];
      if (overrides is! Map ||
          overrides.keys.any(
            (key) => key is! String || !_themeScreenKeys.contains(key),
          ) ||
          overrides.values.any((value) => DesignPreset.parse(value) == null)) {
        return false;
      }
    }
    if (raw.containsKey('min_app_version') &&
        (raw['min_app_version'] is! String ||
            !AppVersion.isValid(raw['min_app_version'] as String))) {
      return false;
    }
    final colors = raw['colors'];
    if (raw.containsKey('colors')) {
      if (colors is! Map) return false;
      for (final entry in colors.entries) {
        if (entry.key is! String ||
            ThemeColorRole.ofKey(entry.key as String) == null ||
            _color(entry.value) == null ||
            (entry.value as String).replaceFirst('#', '').length != 6 &&
                (entry.value as String).replaceFirst('#', '').length != 8) {
          return false;
        }
      }
    }
    if (raw.containsKey('text_scale') &&
        (raw['text_scale'] is! String ||
            !_textFactors.containsKey(raw['text_scale']))) {
      return false;
    }
    if (raw.containsKey('radius_scale') &&
        !const {
          'default',
          'sharp',
          'soft',
          'round',
          'pill',
        }.contains(raw['radius_scale'])) {
      return false;
    }
    if (raw.containsKey('brand')) {
      final brand = raw['brand'];
      if (brand is! Map ||
          brand.keys.any(
            (key) => !const {'name_ar', 'name_en', 'logo_url'}.contains(key),
          )) {
        return false;
      }
      for (final entry in brand.entries) {
        if (entry.value is! String || (entry.value as String).length > 2048) {
          return false;
        }
        if (entry.key == 'name_ar' || entry.key == 'name_en') {
          if ((entry.value as String).length > 80) return false;
        }
        if (entry.key == 'logo_url') {
          final uri = Uri.tryParse(entry.value as String);
          if (uri == null ||
              !const {'http', 'https'}.contains(uri.scheme) ||
              !uri.hasAuthority ||
              uri.userInfo.isNotEmpty) {
            return false;
          }
        }
      }
    }
    return true;
  }

  /// مضاعفات الخط: الأرقام نفسها في سجل الأدمن، فاسم المقياس عقد بين الطرفين لا
  /// ذكرى في أحدهما، وحرس التطابق في الاختبارات يربطهما.
  static const Map<String, double> _textFactors = <String, double>{
    'default': 1,
    'compact': 0.9,
    'comfortable': 1.05,
    'large': 1.15,
  };

  /// `#RRGGBB` أو `#AARRGGBB`، أو null لغيرهما. الشفافية تُحترم لأنها في العقد،
  /// بخلاف معاينة الرابط التي تُجبر اللون معتمًا لأن غياب الشفافية هناك اختيار
  /// للمعاينة لا قرار منشور.
  static Color? _color(Object? raw) {
    if (raw is! String) return null;
    final hex = raw.startsWith('#') ? raw.substring(1) : raw;
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    return hex.length == 8 ? Color(value) : Color(0xFF000000 | value);
  }
}

/// أنواع العقد التي يعرفها الهاتف، بمفاتيحها في المستند.
///
/// النصوص عقد مع سجل مكوّنات اللوحة (`WidgetTypes`) وحرس التطابق في
/// `design_theme_contract_parity_test.dart` يربطهما: نوع تنشره اللوحة ولا يسمّيه
/// الهاتف قسمٌ لا يُرسم، لا شاشة ناقصة يلاحظها أحد.
abstract final class DesignWidgetTypes {
  DesignWidgetTypes._();

  static const String pageHome = 'page.home';
  static const String header = 'section.header';
  static const String searchBar = 'section.search_bar';
  static const String bannerCarousel = 'section.banner_carousel';
  static const String promoBanner = 'section.promo_banner';
  static const String categoryList = 'section.category_list';
  static const String productStrip = 'section.product_strip';
  static const String bundleList = 'section.bundle_list';

  /// أنواع المحتوى الحر والهياكل — عقد واحد مع لوحة الأدمن، وحرس التطابق
  /// في `design_theme_contract_parity_test.dart` يمنع انزياح مفتاح في
  /// طرف دون الآخر.
  static const String text = 'section.text';
  static const String heading = 'section.heading';
  static const String button = 'section.button';
  static const String image = 'section.image';
  static const String divider = 'section.divider';
  static const String spacer = 'section.spacer';
  static const String productGrid = 'section.product_grid';
  static const String column = 'section.column';
  static const String row = 'section.row';
  static const String splashSettings = 'splash.settings';

  /// عقد شاشات مدمجة: لا يرسمها محرك الأقسام الحرّة، بل يقرؤها مكوّنات
  /// الشاشة نفسها لتعديل ما يعرضه أصله — صورة الترحيب وعنوانه ومسافاته،
  /// شرائح التعريف ووقت انتقالها، وعناوين الدخول وأزراره. خاصية مفقودة
  /// أو فارغة تعني «كما هو»، و`visible: false` تعني إخفاء المكوّن الأصلي.
  /// عقد واحد مع `sectionTypes` في عقد اللوحة، يحرسه حرس التطابق.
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
}

/// مصدر البيانات الذي يميّز عقدة عن أختها بالنوع نفسه.
///
/// شريطا «الأكثر طلبًا» و«ترشيحات لك» نوع واحد في المستند، والفصل كله هنا — كما
/// في اللوحة، وكما في حرس التطابق الذي يمنع توحيدهما سهوًا.
abstract final class DesignDataSources {
  DesignDataSources._();

  static const String featured = 'catalog.featured';
  static const String recommendations = 'catalog.recommendations';
}

/// قسم على شاشة الزبون، كما خرج من المستند المنشور.
///
/// لا يُبنى منه widget هنا: الهاتف يعرف مكوّناته، وهذه الطبعة تحمل ما يقوله
/// المستند لا ما يرسمه.
class PublishedSection {
  const PublishedSection({
    required this.id,
    required this.type,
    this.visible = true,
    this.dataSource,
    this.properties = const <String, dynamic>{},
    this.children = const <PublishedSection>[],
  });

  final String id;
  final String type;

  /// `visible: false` يعني أن الموظف أخفى القسم؛ الغياب إخفاء لا حذف، لأن
  /// المحرّر يُظهره مرة أخرى بنفس المعرّف.
  final bool visible;

  /// قيمة خاصية `dataSource` إن كانت، لتفريق العقد المتساوية النوع.
  final String? dataSource;

  /// خصائص القسم كما خرجت من المستند: أعداد أولية فقط (نصّ/رقم/منطق) —
  /// المدقق الحي يرفض غيرها قبل النشر، والقارئ المتسامح يسقط ما فات.
  final Map<String, dynamic> properties;

  /// أبناء القسم (أبناء عمود مثلًا) بترتيبهم المنشور؛ فارغ لما لا يحمل
  /// أبناء. القراءة متكررة، فعمود داخل عمود يعمل بلا شكل خاص.
  final List<PublishedSection> children;

  /// خاصية نصّية، أو null لغيابها أو غيرها.
  String? property(String key) {
    final value = properties[key];
    return value is String ? value : null;
  }

  /// نصّ ثنائي اللغة لخاصية پایه: يفضّل لغة الواجهة (`base_ar` للعربي،
  /// `base_en` للإنجليزي)، ثم اللغة الأخرى، ثم الاسم الأصلي للتوافق مع
  /// مسودات كتبت بالمفتاح الأحادي. فارغٌ يعني غياب — لا اختلاق ولا فراغ.
  String? localizedText(String base) {
    final isArabic = AppLocale.instance.isArabic;
    final preferred = property(isArabic ? '${base}_ar' : '${base}_en');
    if (preferred != null && preferred.trim().isNotEmpty) {
      return preferred;
    }
    final other = property(isArabic ? '${base}_en' : '${base}_ar');
    if (other != null && other.trim().isNotEmpty) return other;
    return property(base);
  }

  /// خاصية رقمية، أو null. الأدمن يخزّن أحجام الخط نصوصًا ('14')، فالقارئ
  /// يقبلها كرقم إن قُبل تحليلها.
  double? numberProperty(String key) {
    final value = properties[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// خاصية منطقية مع افتراضي.
  bool flagProperty(String key, {bool fallback = false}) {
    final value = properties[key];
    return value is bool ? value : fallback;
  }

  /// تساوي بالمحتوى: قارئان للمستند نفسه يعطيان القسم نفسه، فلا تُعاد بناء
  /// الشاشة لقراءة لم تغيّر حرفًا.
  @override
  bool operator ==(Object other) =>
      other is PublishedSection &&
      other.id == id &&
      other.type == type &&
      other.visible == visible &&
      other.dataSource == dataSource &&
      mapEquals(other.properties, properties) &&
      listEquals(other.children, children);

  @override
  int get hashCode => Object.hash(
    id,
    type,
    visible,
    dataSource,
    Object.hashAll(properties.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAll(children),
  );

  /// عقدة بلا معرّف أو بلا نوع ليست قسمًا: تُتجاهل وحدها ولا يُهجر المستند،
  /// كما تُتجاهل الألوان التالفة.
  static PublishedSection? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final type = raw['type'];
    if (id is! String || id.isEmpty) return null;
    if (type is! String || type.isEmpty) return null;
    final properties = <String, dynamic>{};
    final rawProperties = raw['properties'];
    if (rawProperties is Map) {
      // أعداد أولية فقط، كما تشترط `app_design_node_check`: قيمة كائن
      // أو مصفوفة لا تصل إلى الهاتف أصلًا، فتجاهلها دورًا دورًا.
      rawProperties.forEach((key, value) {
        if (key is String &&
            (value is String || value is num || value is bool)) {
          properties[key] = value;
        }
      });
    }
    final source = properties['dataSource'];
    final children = <PublishedSection>[
      if (raw['children'] is List)
        for (final child in raw['children'] as List)
          if (PublishedSection.fromJson(child) case PublishedSection section)
            section,
    ];
    return PublishedSection(
      id: id,
      type: type,
      visible: raw['visible'] is bool ? raw['visible']! as bool : true,
      dataSource: source is String ? source : null,
      properties: properties,
      children: children,
    );
  }
}

/// المستند المنشور كما يقرؤه الزبون: الرقم الذي يُقرأ به، وطبقة شكله، وأقسامه.
///
/// رقم المخطط يعطّل القراءة لصدر لا يعرفه هذا التطبيق: طبقة من نسخة أحدث قد
/// تحمل أدوارًا غير هذه، والأصل أن يرسم الزبون ما يعرف لا ما يخمّن.
class PublishedDesign {
  final Map<String, ScreenColors> screenColors;
  static Map<String, ScreenColors> _readColors(Object? pages) {
    final result = <String, ScreenColors>{};
    if (pages is! List) return result;
    for (final page in pages) {
      if (page is! Map || page['root'] is! Map) continue;
      final id = page['page'];
      final props = page['root']['properties'];
      if (id is! String || !_themeScreenKeys.contains(id) || props is! Map) {
        continue;
      }
      String? read(String key) {
        final value = props[key];
        return value is String && RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(value)
            ? value
            : null;
      }

      final palette = (
        primary: read('screenPrimary'),
        background: read('screenBackground'),
        surface: read('screenSurface'),
        text: read('screenText'),
      );
      if (_encodeColors(palette).isNotEmpty) result[id] = palette;
    }
    return Map.unmodifiable(result);
  }

  static Map<String, String> _encodeColors(ScreenColors colors) => {
    'screenPrimary': ?colors.primary,
    'screenBackground': ?colors.background,
    'screenSurface': ?colors.surface,
    'screenText': ?colors.text,
  };

  const PublishedDesign({
    this.schemaVersion = 0,
    this.screenColors = const {},
    this.theme = PublishedTheme.none,
    this.homeSections = const <PublishedSection>[],
    this.categoriesSections = const <PublishedSection>[],
    this.extraSections = const <String, List<PublishedSection>>{},
  });

  /// لا مستند: لا رقم مخطط ولا طبقة ولا أقسام، ترسم الشاشة كما كانت اليوم.
  static const PublishedDesign none = PublishedDesign();

  final int schemaVersion;
  final PublishedTheme theme;

  /// أقسام الصفحة الرئيسية بترتيبها المنشور، وخاليًا حين لا صفحة رئيسية في
  /// المستند — عندئذ يرسم الهاتف ترتيبه المكتوب في مصدره.
  final List<PublishedSection> homeSections;

  /// أقسام صفحة التصنيفات المنشورة، وخاليًا حين لا صفحة لها — عندئذ ترسم
  /// شاشة التصنيفات نفسها كما هي بلا محتوى مضاف.
  final List<PublishedSection> categoriesSections;

  /// أقسام بقية صفحات المستند (`pageId` → أقسامه بترتيبها)، وخالية حين لا
  /// مستند يحملها. شاشة لا يملك مستندها قسمًا ترسم كما هو بلا محتوى مضاف:
  /// كل قسم حرّ هنا إضافي فوق المحتوى الحقيقي، ولا يخفي منه شيئًا.
  final Map<String, List<PublishedSection>> extraSections;

  /// أقسام صفحة كما نشرها الموظف، فارغة حين لا صفحة لها في المستند.
  List<PublishedSection> sectionsFor(String pageId) {
    if (pageId == 'home') return homeSections;
    if (pageId == 'categories') return categoriesSections;
    return extraSections[pageId] ?? const <PublishedSection>[];
  }

  bool hasSectionsFor(String pageId) => sectionsFor(pageId).isNotEmpty;

  /// المستند كما يقرؤه هذا التطبيق مرة أخرى، بصيغة المنشور نفسها.
  ///
  /// يعيد الصفحات التي يرسمها هذا التطبيق (الرئيسية والتصنيفات): ما في
  /// المستند الأصلي من صفحات أخرى مسؤولية اللوحة لا القارئ. تستعمل
  /// للإرسال الراجع إلى محرّر الأدمن (COMPONENT_TREE_UPDATED)؛ القراءة من
  /// JSON تبقى [fromJson].
  Map<String, dynamic> toDocument() => {
    'schema_version': schemaVersion,
    'theme': theme.toJson(),
    'pages': <Map<String, dynamic>>[
      {
        'page': 'home',
        'root': {
          if (screenColors['home'] case final colors?)
            'properties': _encodeColors(colors),
          'type': DesignWidgetTypes.pageHome,
          'children': <Map<String, dynamic>>[
            for (final section in homeSections) _sectionJson(section),
          ],
        },
      },
      if (categoriesSections.isNotEmpty ||
          screenColors.containsKey('categories'))
        {
          'page': 'categories',
          'root': {
            if (screenColors['categories'] case final colors?)
              'properties': _encodeColors(colors),
            'type': DesignWidgetTypes.pageHome,
            'children': <Map<String, dynamic>>[
              for (final section in categoriesSections) _sectionJson(section),
            ],
          },
        },
      for (final pageId in {
        ...extraSections.keys,
        ...screenColors.keys,
      }..removeAll(['home', 'categories'])) ...[
        if (screenColors.containsKey(pageId) ||
            (extraSections[pageId]?.isNotEmpty ?? false))
          {
            'page': pageId,
            'root': {
              if (screenColors[pageId] case final colors?)
                'properties': _encodeColors(colors),
              'type': DesignWidgetTypes.pageHome,
              'children': <Map<String, dynamic>>[
                for (final section
                    in extraSections[pageId] ?? const <PublishedSection>[])
                  _sectionJson(section),
              ],
            },
          },
      ],
    ],
  };

  /// قسم كما يُقرأ مجددًا: خصائصه الأولية كلها وأبناؤه، لا مصدر بياناته
  /// وحده — التسلسل الراجع إلى المحرّر يفقد جزءًا لو نسّي جزءًا.
  static Map<String, dynamic> _sectionJson(PublishedSection section) => {
    'id': section.id,
    'type': section.type,
    'visible': section.visible,
    'properties': Map<String, dynamic>.from(section.properties),
    if (section.children.isNotEmpty)
      'children': [for (final child in section.children) _sectionJson(child)],
  };

  /// المستندات المنشورة التي يقرأها هذا التطبيق. 1 بلا طبقة شكل، و2 بها.
  static const int readableSchemaVersion = 3;

  /// تساوي بالمحتوى: طبعة أعادت اللوحة نشرها كما كانت لا تحرّك شاشة الزبون.
  @override
  bool operator ==(Object other) =>
      other is PublishedDesign &&
      other.schemaVersion == schemaVersion &&
      mapEquals(other.screenColors, screenColors) &&
      other.theme == theme &&
      listEquals(other.homeSections, homeSections) &&
      listEquals(other.categoriesSections, categoriesSections) &&
      _sameSections(other.extraSections, extraSections);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    Object.hashAllUnordered(
      screenColors.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    theme,
    Object.hashAll(homeSections),
    Object.hashAll(categoriesSections),
    _sectionsHash(extraSections),
  );

  /// تساوي خريطتين للأقسام بالمحتوى لا بالترتيب.
  static bool _sameSections(
    Map<String, List<PublishedSection>> a,
    Map<String, List<PublishedSection>> b,
  ) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || !listEquals(b[entry.key], entry.value)) {
        return false;
      }
    }
    return true;
  }

  static int _sectionsHash(Map<String, List<PublishedSection>> map) =>
      Object.hashAll(
        map.entries.map((e) => Object.hash(e.key, Object.hashAll(e.value))),
      );

  /// null عند صف غير موجود، أو كائن غير مستند، أو مخطط أحدث من التطبيق.
  static PublishedDesign? fromJson(
    Object? raw, {
    String appVersion = AppVersion.current,
  }) {
    if (raw is! Map) return null;
    final version = raw['schema_version'];
    if (version is! num || version < 1) return null;
    if (version > readableSchemaVersion) return null;
    final rawTheme = raw['theme'];
    if (rawTheme is Map && version < 3) {
      const v3Keys = {
        'preset',
        'spacing_scale',
        'motion_preset',
        'component_variants',
        'min_app_version',
        'screen_overrides',
      };
      if (rawTheme.keys.any((key) => v3Keys.contains(key))) return null;
    }
    if (rawTheme != null && !PublishedTheme.isValid(rawTheme)) return null;
    if (rawTheme is Map &&
        rawTheme['min_app_version'] is String &&
        !AppVersion.isAtLeast(
          appVersion,
          rawTheme['min_app_version'] as String,
        )) {
      return null;
    }
    return PublishedDesign(
      schemaVersion: version.round(),
      screenColors: _readColors(raw['pages']),
      theme: PublishedTheme.fromJson(raw['theme']),
      homeSections: _pageSections(raw['pages'], 'home'),
      categoriesSections: _pageSections(raw['pages'], 'categories'),
      extraSections: _allPageSections(raw['pages']),
    );
  }

  /// كل صفحات المستند عدا الرئيسية والتصنيفات، بترتيبها.
  static Map<String, List<PublishedSection>> _allPageSections(Object? pages) {
    final result = <String, List<PublishedSection>>{};
    if (pages is! List) return result;
    for (final page in pages) {
      if (page is! Map) continue;
      final name = page['page'];
      if (name is! String || name == 'home' || name == 'categories') continue;
      final root = page['root'];
      if (root is! Map || root['type'] != DesignWidgetTypes.pageHome) {
        continue;
      }
      final children = root['children'];
      if (children is! List || children.isEmpty) continue;
      final sections = <PublishedSection>[
        for (final child in children)
          if (PublishedSection.fromJson(child) case PublishedSection section)
            section,
      ];
      if (sections.isNotEmpty) result[name] = sections;
    }
    return result;
  }

  /// جذر صفحة `page.<name>` وأبناؤه بترتيبهم؛ صفحة أخرى أو مستند بلا صفحات
  /// لا يغيّران شيئًا. جذور الصفحات كلها من النوع `page.home` في المستند،
  /// والفصل بين الصفحات بحقل `page` الحامل لاسمها.
  static List<PublishedSection> _pageSections(Object? pages, String name) {
    if (pages is! List) return const <PublishedSection>[];
    for (final page in pages) {
      if (page is! Map || page['page'] != name) continue;
      final root = page['root'];
      if (root is! Map || root['type'] != DesignWidgetTypes.pageHome) {
        continue;
      }
      final children = root['children'];
      if (children is! List) return const <PublishedSection>[];
      return <PublishedSection>[
        for (final child in children)
          if (PublishedSection.fromJson(child) case PublishedSection section)
            section,
      ];
    }
    return const <PublishedSection>[];
  }
}

typedef ScreenColors = ({
  String? primary,
  String? background,
  String? surface,
  String? text,
});
