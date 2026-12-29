import 'package:flutter/foundation.dart';

import 'supabase_public_config.dart';

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: SupabasePublicConfig.url,
  );

  /// Reject stale or unrelated build-time project overrides before they can
  /// become a runtime HTTP destination.
  static bool isZurichProjectUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        value == value.trim() &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.toLowerCase() == 'rvmrcmxktkfjaknohopv.supabase.co' &&
        (!uri.hasPort || uri.port == 443) &&
        uri.userInfo.isEmpty &&
        (uri.path.isEmpty || uri.path == '/') &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
  }

  static bool get isZurichProject => isZurichProjectUrl(supabaseUrl);

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: SupabasePublicConfig.publishableKey,
  );

  static String get missingConfigurationMessage =>
      'Supabase public configuration is missing. Check the admin app configuration.';

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  static void debugLogConfiguration() {
    if (!kDebugMode) return;
    debugPrint('[AppConfig] supabase configured: $isSupabaseConfigured');
  }
}
