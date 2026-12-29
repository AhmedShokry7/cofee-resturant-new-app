import 'package:flutter/foundation.dart';

import 'package:new_coffee/core/locale/app_strings.dart';

import 'supabase_public_config.dart';

/// Build-time configuration.
///
/// The app's public Supabase URL/key have safe public defaults. The local
/// `.env` can override them through `tools/prepare_flutter_config.ps1` for
/// IDE, CLI, and release builds:
///
/// ```bash
/// flutter run \
///   --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
///   --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key> \
///   --dart-define=PASSWORD_RECOVERY_REDIRECT=<redirect-url>
/// ```
///
/// `SUPABASE_PUBLISHABLE_KEY` is the public "anon" role and is safe to ship.
/// The `service_role` key must never reach the client (DATABASE_SPEC.md 1.5).
///
/// Both values are public client configuration (the publishable/anon role).
/// No privileged server credential is used as a default or accepted here.
class AppConfig {
  AppConfig._();

  /// Supabase project URL. A build-time define can override the app default.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: SupabasePublicConfig.url,
  );

  /// True only for the canonical Zurich project's public API origin.
  /// Build-time overrides are kept for deploy tooling, but a stale Seoul or
  /// unrelated project URL must never become a runtime destination.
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

  /// Publishable (public) key. A build-time define can override the default.
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: SupabasePublicConfig.publishableKey,
  );

  /// رابط قاعدة البيانات للقراءة فقط (Read Replica).
  /// يُمرر عبر --dart-define=SUPABASE_READ_URL=...
  /// إذا ترك فارغًا، تُستخدم القاعدة الأساسية للقراءة والكتابة معًا.
  static const String supabaseReadUrl = String.fromEnvironment(
    'SUPABASE_READ_URL',
    defaultValue: '',
  );

  /// Whether a dedicated Read Replica URL has been provided.
  static bool get hasReadReplica =>
      supabaseReadUrl.isNotEmpty && isZurichProjectUrl(supabaseReadUrl);

  /// Where Supabase should send the user after they follow a password-reset
  /// link. Must be registered under Auth -> URL Configuration in the dashboard,
  /// otherwise the redirect is rejected and no recovery session is created.
  /// Injected with `--dart-define=PASSWORD_RECOVERY_REDIRECT=...`.
  static const String passwordRecoveryRedirect = String.fromEnvironment(
    'PASSWORD_RECOVERY_REDIRECT',
  );

  /// Deep link target for Apple OAuth on Android and web. Register this exact
  /// value in Supabase Auth's redirect allowlist before provider activation.
  static const String _appleOAuthRedirectUrlOverride = String.fromEnvironment(
    'APPLE_OAUTH_REDIRECT_URL',
  );

  static String get appleOAuthRedirectUrl {
    if (_appleOAuthRedirectUrlOverride.isNotEmpty) {
      return _appleOAuthRedirectUrlOverride;
    }
    // Web must return to a hosted HTTPS origin; mobile platforms use the
    // configured custom scheme registered in their native manifests.
    if (kIsWeb) return Uri.base.origin;
    return 'com.newcoffee.customer://auth-callback';
  }

  /// Enables customer phone OTP only in builds whose SMS provider is already
  /// configured and operational. The default remains disabled locally.
  static const bool phoneOtpEnabled = bool.fromEnvironment(
    'CUSTOMER_PHONE_OTP_ENABLED',
    defaultValue: false,
  );

  /// Supabase Auth manual identity linking is a separate project-level beta
  /// setting. Keep customer controls unavailable until it has been enabled and
  /// the account-linking acceptance suite has been run in that environment.
  static const bool customerIdentityLinkingEnabled = bool.fromEnvironment(
    'CUSTOMER_IDENTITY_LINKING_ENABLED',
    defaultValue: false,
  );

  /// Zurich Web OAuth client ID for the browser PKCE flow and iOS token
  /// audience. Supplied via `--dart-define=GOOGLE_SERVER_CLIENT_ID=<id>`.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '307455761880-o56lvpspamphhjjij7juia7sid0utu3h.apps.googleusercontent.com',
  );

  /// Android's native Google SDK needs a Web server client from the same
  /// Google Cloud project as the app's registered package/signing certificate.
  /// The existing Android debug and local release clients are in the legacy
  /// Google project, whose Web client is the token audience on Android.
  static const String googleAndroidServerClientId = String.fromEnvironment(
    'GOOGLE_ANDROID_SERVER_CLIENT_ID',
    defaultValue: '496541472556-j23g42irr9r93rmeuo078513nj6skiu7.apps.googleusercontent.com',
  );

  /// Native iOS OAuth client registered for the Runner bundle identifier.
  /// The iOS sign-in plugin needs this at initialization; the web client above
  /// remains the audience for the token exchanged with Supabase. Supply this
  /// only from the registered iOS client for the Customer bundle identifier.
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue: '307455761880-c82852ihe5ig35uq4mpss47uju08g7r3.apps.googleusercontent.com',
  );

  /// Shown if public configuration was intentionally cleared. Never includes
  /// a key value, and speaks the language the customer is reading the app in:
  /// this reaches an `AuthException` the sign-in screen can show.
  static String get missingConfigurationMessage => S.configMissing;

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

  static bool get isRecoveryRedirectConfigured =>
      passwordRecoveryRedirect.isNotEmpty;

  /// Logged only in debug mode. Never prints a key value.
  static void debugLogConfiguration() {
    if (!kDebugMode) return;
    debugPrint('[AppConfig] supabase configured: $isSupabaseConfigured');
  }
}
