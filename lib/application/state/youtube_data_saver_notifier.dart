import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Modo ahorro de datos para YouTube: en vez del video se muestra la
/// portada, y el reproductor queda diminuto fuera de la pantalla para que
/// YouTube elija la calidad más baja. El reproductor oficial no tiene modo
/// "solo audio": el video se sigue descargando, pero en la calidad mínima.
class YoutubeDataSaverNotifier extends Notifier<bool> {
  static const String _prefsKey = 'settings_youtube_data_saver';

  @override
  bool build() {
    _loadSavedPreference();
    return false;
  }

  Future<void> _loadSavedPreference() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_prefsKey) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, enabled);
  }
}
