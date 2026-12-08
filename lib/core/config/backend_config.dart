class BackendConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.startsWith('https://') && publishableKey.isNotEmpty;

  static Uri get geminiProxyEndpoint => Uri.parse(
    '${supabaseUrl.replaceFirst(RegExp(r'/$'), '')}/functions/v1/gemini-proxy',
  );
}
