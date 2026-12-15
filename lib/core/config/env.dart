import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Clase centralizada e inmutable para acceder a las variables de entorno.
/// Provee valores por defecto seguros para evitar caídas si alguna variable falta
/// o si la librería aún no ha sido inicializada en entornos de prueba.
class AppEnv {
  static Future<void> initialize() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Si .env no se encuentra (ej: pruebas unitarias o release básico),
      // se usan los valores de respaldo de forma transparente.
    }
  }

  static String _safeGet(String key, String fallback) {
    if (!dotenv.isInitialized) return fallback;
    return dotenv.get(key, fallback: fallback);
  }

  static String get appName => _safeGet('APP_NAME', 'Aura');
  static String get appEnv => _safeGet('APP_ENV', 'production');
  static String get logLevel => _safeGet('LOG_LEVEL', 'info');
  static int get maxAlbumArtSize =>
      int.tryParse(_safeGet('MAX_ALBUM_ART_SIZE', '500')) ?? 500;
  static String get scanSortType => _safeGet('SCAN_SORT_TYPE', 'TITLE');
  static bool get autoResumeLastSong =>
      _safeGet('AUTO_RESUME_LAST_SONG', 'false').toLowerCase() == 'true';

  // Supabase (party). La clave publicable está hecha para ir en la app.
  static String get supabaseUrl => _safeGet('SUPABASE_URL', '');
  static String get supabasePublishableKey =>
      _safeGet('SUPABASE_PUBLISHABLE_KEY', '');

  /// Sin estas variables la app funciona igual, pero sin party.
  static bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
