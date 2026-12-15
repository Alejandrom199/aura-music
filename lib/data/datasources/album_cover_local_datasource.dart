import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

abstract class AlbumCoverLocalDataSource {
  Future<String?> getCoverPath(String albumName);
  Future<void> setCoverPath(String albumName, String? path);
  Future<Map<String, String>> getAllCovers();
}

class AlbumCoverLocalDataSourceImpl implements AlbumCoverLocalDataSource {
  final SharedPreferences? _prefsInstance;

  AlbumCoverLocalDataSourceImpl([this._prefsInstance]);

  Future<SharedPreferences> _getPrefs() async {
    return _prefsInstance ?? await SharedPreferences.getInstance();
  }

  static const String _allCoversKey = 'custom_album_covers_map_v1';

  String _cleanKey(String albumName) {
    return albumName.trim().toLowerCase();
  }

  @override
  Future<Map<String, String>> getAllCovers() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_allCoversKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded.map((k, v) => MapEntry(k, v.toString()));
      }
    } catch (_) {}
    return {};
  }

  @override
  Future<String?> getCoverPath(String albumName) async {
    final clean = _cleanKey(albumName);
    if (clean.isEmpty) return null;
    final all = await getAllCovers();
    return all[clean];
  }

  @override
  Future<void> setCoverPath(String albumName, String? path) async {
    final clean = _cleanKey(albumName);
    if (clean.isEmpty) return;

    final prefs = await _getPrefs();
    final all = await getAllCovers();
    if (path == null || path.isEmpty) {
      all.remove(clean);
    } else {
      all[clean] = path;
    }
    await prefs.setString(_allCoversKey, jsonEncode(all));
  }
}
