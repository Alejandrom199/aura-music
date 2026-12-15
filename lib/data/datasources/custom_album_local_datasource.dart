import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/custom_album.dart';

abstract class CustomAlbumLocalDataSource {
  Future<List<CustomAlbum>> getCustomAlbums();
  Future<void> saveCustomAlbums(List<CustomAlbum> albums);
  Future<Set<String>> getHiddenDeviceAlbums();
  Future<void> saveHiddenDeviceAlbums(Set<String> hiddenAlbums);
}

class CustomAlbumLocalDataSourceImpl implements CustomAlbumLocalDataSource {
  static const String _customAlbumsKey = 'custom_albums_list_v1';
  static const String _hiddenAlbumsKey = 'hidden_device_albums_v1';
  final SharedPreferences? _prefsInstance;

  CustomAlbumLocalDataSourceImpl([this._prefsInstance]);

  Future<SharedPreferences> _getPrefs() async {
    return _prefsInstance ?? await SharedPreferences.getInstance();
  }

  @override
  Future<List<CustomAlbum>> getCustomAlbums() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_customAlbumsKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((item) => CustomAlbum.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  @override
  Future<void> saveCustomAlbums(List<CustomAlbum> albums) async {
    final prefs = await _getPrefs();
    final list = albums.map((a) => a.toJson()).toList();
    await prefs.setString(_customAlbumsKey, jsonEncode(list));
  }

  @override
  Future<Set<String>> getHiddenDeviceAlbums() async {
    final prefs = await _getPrefs();
    final list = prefs.getStringList(_hiddenAlbumsKey);
    if (list == null) return {};
    return list.toSet();
  }

  @override
  Future<void> saveHiddenDeviceAlbums(Set<String> hiddenAlbums) async {
    final prefs = await _getPrefs();
    await prefs.setStringList(_hiddenAlbumsKey, hiddenAlbums.toList());
  }
}
