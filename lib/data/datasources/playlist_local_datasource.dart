import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist_model.dart';
import '../../domain/entities/song.dart';

abstract class PlaylistLocalDatasource {
  Future<List<PlaylistModel>> getPlaylists();
  Future<PlaylistModel> createPlaylist(String name, {String? coverPath});
  Future<PlaylistModel> renamePlaylist(String playlistId, String newName);
  Future<PlaylistModel> updatePlaylistCover(
    String playlistId,
    String? coverPath,
  );
  Future<void> deletePlaylist(String playlistId);
  Future<PlaylistModel> addSongToPlaylist(String playlistId, Song song);
  Future<PlaylistModel> removeSongFromPlaylist(String playlistId, int songId);
  Future<PlaylistModel> reorderPlaylist(
    String playlistId,
    int oldIndex,
    int newIndex,
  );
}

class PlaylistLocalDatasourceImpl implements PlaylistLocalDatasource {
  static const String _playlistsKey = 'user_playlists_v1';
  final SharedPreferencesAsync _prefs;

  PlaylistLocalDatasourceImpl([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  @override
  Future<List<PlaylistModel>> getPlaylists() async {
    final rawString = await _prefs.getString(_playlistsKey);
    List<PlaylistModel> list = [];
    if (rawString != null && rawString.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawString) as List<dynamic>;
        list = decoded
            .map(
              (item) => PlaylistModel.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList();
      } catch (_) {
        list = [];
      }
    }

    // Asegurar que siempre exista la playlist del sistema 'favorites' ("Música que te gustó")
    if (!list.any((p) => p.id == 'favorites')) {
      list.insert(
        0,
        PlaylistModel(
          id: 'favorites',
          name: 'Música que te gustó',
          createdAt: DateTime(2026),
          songs: const [],
        ),
      );
      await _savePlaylists(list);
    }

    return list;
  }

  Future<void> _savePlaylists(List<PlaylistModel> playlists) async {
    final encoded = jsonEncode(playlists.map((p) => p.toJson()).toList());
    await _prefs.setString(_playlistsKey, encoded);
  }

  @override
  Future<PlaylistModel> createPlaylist(String name, {String? coverPath}) async {
    final playlists = await getPlaylists();
    final newPlaylist = PlaylistModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.trim().isNotEmpty ? name.trim() : 'Nueva lista',
      createdAt: DateTime.now(),
      songs: const [],
      coverPath: coverPath,
    );

    // Insertar después de favorites
    final insertIdx = playlists.isNotEmpty && playlists.first.id == 'favorites'
        ? 1
        : 0;
    playlists.insert(insertIdx, newPlaylist);
    await _savePlaylists(playlists);
    return newPlaylist;
  }

  @override
  Future<PlaylistModel> renamePlaylist(
    String playlistId,
    String newName,
  ) async {
    final playlists = await getPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) {
      throw Exception('Playlist no encontrada');
    }

    final current = playlists[index];
    final updated = current.copyWith(
      name: newName.trim().isNotEmpty ? newName.trim() : current.name,
    );
    playlists[index] = PlaylistModel.fromEntity(updated);
    await _savePlaylists(playlists);
    return playlists[index];
  }

  @override
  Future<PlaylistModel> updatePlaylistCover(
    String playlistId,
    String? coverPath,
  ) async {
    final playlists = await getPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) {
      throw Exception('Playlist no encontrada');
    }

    final current = playlists[index];
    final updated = current.copyWith(
      coverPath: coverPath,
      clearCover: coverPath == null,
    );
    playlists[index] = PlaylistModel.fromEntity(updated);
    await _savePlaylists(playlists);
    return playlists[index];
  }

  @override
  Future<void> deletePlaylist(String playlistId) async {
    if (playlistId == 'favorites')
      return; // No se puede eliminar la playlist del sistema
    final playlists = await getPlaylists();
    playlists.removeWhere((p) => p.id == playlistId);
    await _savePlaylists(playlists);
  }

  @override
  Future<PlaylistModel> addSongToPlaylist(String playlistId, Song song) async {
    final playlists = await getPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) {
      throw Exception('Playlist no encontrada');
    }

    final current = playlists[index];
    // Evitar duplicados exactos si ya está en la playlist
    if (current.songs.any((s) => s.id == song.id)) {
      return current;
    }

    final updatedSongs = List<Song>.from(current.songs)..add(song);
    final updated = current.copyWith(songs: updatedSongs);
    playlists[index] = updated;
    await _savePlaylists(playlists);
    return updated;
  }

  @override
  Future<PlaylistModel> removeSongFromPlaylist(
    String playlistId,
    int songId,
  ) async {
    final playlists = await getPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) {
      throw Exception('Playlist no encontrada');
    }

    final current = playlists[index];
    final updatedSongs = current.songs.where((s) => s.id != songId).toList();
    final updated = current.copyWith(songs: updatedSongs);
    playlists[index] = updated;
    await _savePlaylists(playlists);
    return updated;
  }

  @override
  Future<PlaylistModel> reorderPlaylist(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final playlists = await getPlaylists();
    final index = playlists.indexWhere((p) => p.id == playlistId);
    if (index == -1) {
      throw Exception('Playlist no encontrada');
    }

    final current = playlists[index];
    final updatedSongs = List<Song>.from(current.songs);
    final movedSong = updatedSongs.removeAt(oldIndex);
    final targetIndex = newIndex.clamp(0, updatedSongs.length);
    updatedSongs.insert(targetIndex, movedSong);

    final updated = current.copyWith(songs: updatedSongs);
    playlists[index] = updated;
    await _savePlaylists(playlists);
    return updated;
  }
}
