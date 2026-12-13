import 'dart:convert';

class SupabaseConfig {
  const SupabaseConfig._();

  static const projectUrl = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static String? validate() {
    if (projectUrl.isEmpty || publishableKey.isEmpty) {
      return 'Konfigurasi Supabase belum tersedia. Siapkan '
          'supabase_config.json lalu jalankan aplikasi dengan '
          '--dart-define-from-file=supabase_config.json.';
    }
    final uri = Uri.tryParse(projectUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'SUPABASE_URL harus berupa URL HTTPS project Supabase yang valid.';
    }
    // This checks configuration shape only. Authorization still relies on
    // Supabase RLS and trusted backend policies.
    final key = publishableKey;
    final normalizedKey = key.toLowerCase();
    if (normalizedKey.startsWith('sb_publishable_')) {
      if (!RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(key) ||
          normalizedKey.contains('service_role') ||
          normalizedKey.contains('secret')) {
        return 'SUPABASE_PUBLISHABLE_KEY tidak valid. Gunakan publishable key '
            'dari Supabase Dashboard.';
      }
      return null;
    }

    final jwtParts = key.split('.');
    if (jwtParts.length == 3 && jwtParts.every((part) => part.isNotEmpty)) {
      try {
        final payloadBytes = base64Url.decode(
          base64Url.normalize(jwtParts[1]),
        );
        final payload = jsonDecode(utf8.decode(payloadBytes));
        if (payload is Map<String, dynamic>) {
          final role = payload['role'];
          if (role == 'anon') return null;
          if (role == 'service_role') {
            return 'SUPABASE_PUBLISHABLE_KEY tidak boleh menggunakan '
                'service_role key. Gunakan anon/publishable key.';
          }
        }
      } catch (_) {
        // Fall through to the generic validation message without exposing key.
      }
    }

    return 'SUPABASE_PUBLISHABLE_KEY harus berupa sb_publishable_... atau '
        'legacy anon JWT dengan claim role=anon. service_role dan secret key '
        'tidak didukung.';
  }
}
