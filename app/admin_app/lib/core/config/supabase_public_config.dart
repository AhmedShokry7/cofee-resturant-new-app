/// Public Supabase client configuration for the admin application.
///
/// Inject public values at build time from the root `.env`. Never bundle a
/// service-role key, access token, or database password in the admin client.
class SupabasePublicConfig {
  SupabasePublicConfig._();

  static const String url = 'https://webzzasosevzymftgszn.supabase.co';
  static const String publishableKey =
      'sb_publishable_EsJ6IX8428kZpKqgHX6wfw_1Q1ob1NO';
}
