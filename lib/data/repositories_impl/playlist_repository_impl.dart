import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../datasources/playlist_local_datasource.dart';

class PlaylistRepositoryImpl implements PlaylistRepository {
  final PlaylistLocalDatasource _datasource;

  PlaylistRepositoryImpl(this._datasource);

  @override
  Future<List<Playlist>> getPlaylists() {
    return _datasource.getPlaylists();
  }

  @override
  Future<Playlist> createPlaylist(String name, {String? coverPath}) {
    return _datasource.createPlaylist(name, coverPath: coverPath);
  }

  @override
  Future<Playlist> renamePlaylist(String playlistId, String newName) {
    return _datasource.renamePlaylist(playlistId, newName);
  }

  @override
  Future<Playlist> updatePlaylistCover(String playlistId, String? coverPath) {
    return _datasource.updatePlaylistCover(playlistId, coverPath);
  }

  @override
  Future<void> deletePlaylist(String playlistId) {
    return _datasource.deletePlaylist(playlistId);
  }

  @override
  Future<Playlist> addSongToPlaylist(String playlistId, Song song) {
    return _datasource.addSongToPlaylist(playlistId, song);
  }

  @override
  Future<Playlist> removeSongFromPlaylist(String playlistId, int songId) {
    return _datasource.removeSongFromPlaylist(playlistId, songId);
  }

  @override
  Future<Playlist> reorderPlaylist(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) {
    return _datasource.reorderPlaylist(playlistId, oldIndex, newIndex);
  }
}
