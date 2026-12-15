import '../entities/playlist.dart';
import '../entities/song.dart';

abstract class PlaylistRepository {
  Future<List<Playlist>> getPlaylists();
  Future<Playlist> createPlaylist(String name, {String? coverPath});
  Future<Playlist> renamePlaylist(String playlistId, String newName);
  Future<Playlist> updatePlaylistCover(String playlistId, String? coverPath);
  Future<void> deletePlaylist(String playlistId);
  Future<Playlist> addSongToPlaylist(String playlistId, Song song);
  Future<Playlist> removeSongFromPlaylist(String playlistId, int songId);
  Future<Playlist> reorderPlaylist(
    String playlistId,
    int oldIndex,
    int newIndex,
  );
}
