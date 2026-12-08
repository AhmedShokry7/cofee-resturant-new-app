import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';

/// The three appearances the admin app can render.
enum AppThemeMode {
  system,
  light,
  dark;

  AppThemeMode get next => switch (this) {
    AppThemeMode.system => AppThemeMode.light,
    AppThemeMode.light => AppThemeMode.dark,
    AppThemeMode.dark => AppThemeMode.system,
  };

  static AppThemeMode fromName(String? name) => switch (name) {
    'light' => AppThemeMode.light,
    'dark' => AppThemeMode.dark,
    _ => AppThemeMode.system,
  };
}

/// Font families the admin app can use. [family] is the name registered in
/// pubspec.yaml, which the theme passes to every text style.
enum AdminFontFamily {
  plex('IBM Plex Sans Arabic'),
  cairo('Cairo'),
  tajawal('Tajawal'),
  alexandria('Alexandria'),
  poppins('Poppins');

  const AdminFontFamily(this.family);

  final String family;

  static AdminFontFamily fromName(String? name) =>
      AdminFontFamily.values.firstWhere(
        (value) => value.name == name,
        orElse: () => AdminFontFamily.plex,
      );
}

/// Process-wide theme switch for the admin app.
class AppTheme extends ChangeNotifier {
  AppTheme._();

  static final AppTheme instance = AppTheme._();
  static const _preferenceKey = 'admin_theme_mode';
  static const _fontPreferenceKey = 'admin_font_family';
  static const _densityPreferenceKey = 'admin_density';

  AppThemeMode _mode = AppThemeMode.system;

  AppThemeMode get mode => _mode;

  ThemeMode get materialThemeMode => switch (_mode) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.light => ThemeMode.light,
    AppThemeMode.dark => ThemeMode.dark,
  };

  bool get isDark => _mode == AppThemeMode.dark;

  AdminFontFamily _font = AdminFontFamily.plex;

  AdminFontFamily get font => _font;

  AppDensity _density = AppDensity.standard;

  AppDensity get density => _density;

  /// Loads the saved appearance, defaulting to the platform setting.
  Future<void> initialize() async {
    final preferences = await SharedPreferences.getInstance();
    _mode = AppThemeMode.fromName(preferences.getString(_preferenceKey));
    _font = AdminFontFamily.fromName(preferences.getString(_fontPreferenceKey));
    _density = AppDensity.values.firstWhere(
      (value) => value.name == preferences.getString(_densityPreferenceKey),
      orElse: () => AppDensity.standard,
    );
  }

  Future<void> setMode(AppThemeMode value) async {
    if (_mode == value) return;
    _mode = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_preferenceKey, value.name);
  }

  Future<void> cycle() => setMode(_mode.next);

  Future<void> setFont(AdminFontFamily value) async {
    if (_font == value) return;
    _font = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_fontPreferenceKey, value.name);
  }

  Future<void> setDensity(AppDensity value) async {
    if (_density == value) return;
    _density = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_densityPreferenceKey, value.name);
  }

  @visibleForTesting
  void debugSet(AppThemeMode value) {
    _mode = value;
    notifyListeners();
  }
}
