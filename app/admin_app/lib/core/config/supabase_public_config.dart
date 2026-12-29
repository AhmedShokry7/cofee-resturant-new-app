/// Public Supabase client configuration for the admin application.
///
/// Inject public values at build time from the root `.env`. Never bundle a
/// service-role key, access token, or database password in the admin client.
class SupabasePublicConfig {
  SupabasePublicConfig._();

  static const String url = 'https://rvmrcmxktkfjaknohopv.supabase.co';
  static const String publishableKey =
      'sb_publishable_faYZnBzTd3_ZOr_zBmrFVA_rtlJTJgB';
}
