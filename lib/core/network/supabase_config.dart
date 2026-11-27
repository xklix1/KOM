final class SupabaseConfig {
  const SupabaseConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static bool get isConfigured {
    final String url = supabaseUrl.trim();
    final String key = supabaseAnonKey.trim();
    final Uri? parsed = Uri.tryParse(url);
    return url.isNotEmpty &&
        key.isNotEmpty &&
        parsed != null &&
        parsed.hasScheme &&
        parsed.host.isNotEmpty;
  }

  static String? get missingConfigSummary {
    final List<String> missing = <String>[];
    final String url = supabaseUrl.trim();
    final Uri? parsed = Uri.tryParse(url);
    if (url.isEmpty ||
        parsed == null ||
        !parsed.hasScheme ||
        parsed.host.isEmpty) {
      missing.add('SUPABASE_URL');
    }
    if (supabaseAnonKey.trim().isEmpty) {
      missing.add('SUPABASE_ANON_KEY');
    }
    if (missing.isEmpty) {
      return null;
    }
    return missing.join(', ');
  }
}
