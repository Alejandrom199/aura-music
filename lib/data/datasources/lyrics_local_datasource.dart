import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

abstract class LyricsLocalDataSource {
  Future<Map<String, dynamic>?> getCachedLyrics(
    int songId,
    String artist,
    String title,
  );
  Future<void> cacheLyrics(
    int songId,
    String artist,
    String title,
    Map<String, dynamic> lyricsData,
  );
}

class LyricsLocalDataSourceImpl implements LyricsLocalDataSource {
  final SharedPreferences? _prefsInstance;

  LyricsLocalDataSourceImpl([this._prefsInstance]);

  Future<SharedPreferences> _getPrefs() async {
    return _prefsInstance ?? await SharedPreferences.getInstance();
  }

  String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Map<String, dynamic>? _tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final synced = decoded['syncedLyrics'] as String?;
        final plain = decoded['plainLyrics'] as String?;
        if ((synced != null && synced.trim().isNotEmpty) ||
            (plain != null && plain.trim().isNotEmpty)) {
          return decoded;
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<Map<String, dynamic>?> getCachedLyrics(
    int songId,
    String artist,
    String title,
  ) async {
    final prefs = await _getPrefs();
    final cleanArtist = _normalize(artist);
    final cleanTitle = _normalize(title);

    // 1. Búsqueda por Song ID directo (el archivo específico en el dispositivo)
    if (songId > 0) {
      final byId = prefs.getString('lyrics_id_$songId');
      final decoded = _tryDecode(byId);
      if (decoded != null) return decoded;
    }

    // 2. Búsqueda por metadatos normalizados (independiente de songId)
    if (cleanTitle.isNotEmpty) {
      final metaKey = 'lyrics_meta_${cleanArtist}_$cleanTitle';
      final byMeta = prefs.getString(metaKey);
      final decoded = _tryDecode(byMeta);
      if (decoded != null) return decoded;
    }

    // 3. Búsqueda por clave legacy exacta
    final legacyKey =
        'lyrics_${songId}_${artist.trim().toLowerCase()}_${title.trim().toLowerCase()}';
    final byLegacy = prefs.getString(legacyKey);
    final decodedLegacy = _tryDecode(byLegacy);
    if (decodedLegacy != null) return decodedLegacy;

    // 4. Búsqueda por prefijo lyrics_${songId}_ (por si antes se guardó con artista diferente como <unknown>)
    if (songId > 0) {
      final prefix = 'lyrics_${songId}_';
      for (final key in prefs.getKeys()) {
        if (key.startsWith(prefix)) {
          final decoded = _tryDecode(prefs.getString(key));
          if (decoded != null) return decoded;
        }
      }
    }

    // 5. Búsqueda por título si artista no coincide estrictamente o venía vacío
    if (cleanTitle.isNotEmpty) {
      final titleKey = 'lyrics_title_$cleanTitle';
      final byTitle = prefs.getString(titleKey);
      final decodedTitle = _tryDecode(byTitle);
      if (decodedTitle != null) return decodedTitle;

      for (final key in prefs.getKeys()) {
        if (key.startsWith('lyrics_meta_') && key.endsWith('_$cleanTitle')) {
          final decoded = _tryDecode(prefs.getString(key));
          if (decoded != null) return decoded;
        }
      }
    }

    return null;
  }

  @override
  Future<void> cacheLyrics(
    int songId,
    String artist,
    String title,
    Map<String, dynamic> lyricsData,
  ) async {
    final prefs = await _getPrefs();
    final raw = jsonEncode(lyricsData);
    final cleanArtist = _normalize(artist);
    final cleanTitle = _normalize(title);

    // Guardar bajo todas las claves de resolución rápida y offline
    if (songId > 0) {
      await prefs.setString('lyrics_id_$songId', raw);
    }
    if (cleanTitle.isNotEmpty) {
      await prefs.setString('lyrics_meta_${cleanArtist}_$cleanTitle', raw);
      await prefs.setString('lyrics_title_$cleanTitle', raw);
    }
    final legacyKey =
        'lyrics_${songId}_${artist.trim().toLowerCase()}_${title.trim().toLowerCase()}';
    await prefs.setString(legacyKey, raw);
  }
}
