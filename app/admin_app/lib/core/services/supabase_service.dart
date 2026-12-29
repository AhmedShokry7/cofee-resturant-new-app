import 'package:flutter/foundation.dart';
import 'package:admin_app/core/config/app_config.dart';
import 'package:admin_app/core/services/supabase_auth_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  const SupabaseService._();

  static SupabaseClient? _client;
  static Future<SupabaseClient?>? _initialising;
  static Object? _initialisationError;

  static bool get isReady => _client != null;

  @visibleForTesting
  static bool debugSignedIn = false;

  @visibleForTesting
  static void debugSetSignedIn(bool value) => debugSignedIn = value;

  static bool get isSignedIn =>
      debugSignedIn || (_client != null && _client!.auth.currentUser != null);

  static bool get isConfigured => AppConfig.isSupabaseConfigured;

  static SupabaseClient get client {
    final instance = _client;
    if (instance == null) {
      throw StateError(
        'SupabaseService.client was read before initialisation.\n'
        '${AppConfig.missingConfigurationMessage}',
      );
    }
    return instance;
  }

  static Future<SupabaseClient?> init() {
    if (AppConfig.supabaseUrl.isNotEmpty && !AppConfig.isZurichProject) {
      final error = StateError(
        'This build is restricted to the authorized Zurich Supabase project.',
      );
      _initialisationError = error;
      return Future.error(error);
    }
    if (!AppConfig.isSupabaseConfigured) {
      AppConfig.debugLogConfiguration();
      return Future.value(null);
    }
    return _initialising ??= _doInit();
  }

  static Future<SupabaseClient?> _doInit() async {
    try {
      AppConfig.debugLogConfiguration();
      final authOptions = kIsWeb
          ? const FlutterAuthClientOptions(
              autoRefreshToken: true,
              persistSession: true,
            )
          : FlutterAuthClientOptions(
              autoRefreshToken: true,
              persistSession: true,
              localStorage: SupabaseAuthStorage.forProject(
                AppConfig.supabaseUrl,
              ),
              pkceAsyncStorage: SupabaseAuthStorage.forProject(
                AppConfig.supabaseUrl,
              ),
            );
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabasePublishableKey,
        authOptions: authOptions,
      );
      _client = Supabase.instance.client;
      _initialisationError = null;
      return _client;
    } catch (error) {
      _initialising = null;
      _initialisationError = error;
      rethrow;
    }
  }

  static Object? get initialisationError => _initialisationError;

  @visibleForTesting
  static void debugReset() {
    _client = null;
    _initialising = null;
    _initialisationError = null;
    debugSignedIn = false;
  }
}
