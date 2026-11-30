/// Public Supabase client configuration for this app.
///
/// Values are injected from the local .env at build time by
/// tools/prepare_flutter_config.ps1. The publishable key is public by design;
/// database passwords and privileged keys must never be bundled into Flutter.
class SupabasePublicConfig {
  SupabasePublicConfig._();

  static const String url = 'https://webzzasosevzymftgszn.supabase.co';
  static const String publishableKey =
      'sb_publishable_EsJ6IX8428kZpKqgHX6wfw_1Q1ob1NO';
}
