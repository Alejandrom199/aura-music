import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

abstract class SongMetadataLocalDataSource {
  Future<void> saveSongMetadata(
    int songId, {
    required String title,
    required String artist,
    required String album,
  });

  Future<Map<String, String>?> getSongMetadata(int songId);

  Future<Map<int, Map<String, String>>> getAllSongMetadata();

  Future<void> clearSongMetadata(int songId);
}

class SongMetadataLocalDataSourceImpl implements SongMetadataLocalDataSource {
  static const String _keyPrefix = 'song_meta_override_';

  @override
  Future<void> saveSongMetadata(
    int songId, {
    required String title,
    required String artist,
    required String album,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final data = jsonEncode({'title': title, 'artist': artist, 'album': album});
    await prefs.setString('$_keyPrefix$songId', data);
  }

  @override
  Future<Map<String, String>?> getSongMetadata(int songId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_keyPrefix$songId');
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        'title': decoded['title'] as String? ?? '',
        'artist': decoded['artist'] as String? ?? '',
        'album': decoded['album'] as String? ?? '',
      };
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Map<int, Map<String, String>>> getAllSongMetadata() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_keyPrefix));
    final result = <int, Map<String, String>>{};
    for (final key in keys) {
      final idStr = key.substring(_keyPrefix.length);
      final id = int.tryParse(idStr);
      if (id == null) continue;
      final raw = prefs.getString(key);
      if (raw != null) {
        try {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          result[id] = {
            'title': decoded['title'] as String? ?? '',
            'artist': decoded['artist'] as String? ?? '',
            'album': decoded['album'] as String? ?? '',
          };
        } catch (_) {}
      }
    }
    return result;
  }

  @override
  Future<void> clearSongMetadata(int songId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_keyPrefix$songId');
  }
}
