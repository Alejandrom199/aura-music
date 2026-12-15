import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/playlist_repository.dart';
import '../providers.dart';
import 'playlist_state.dart';

class PlaylistNotifier extends Notifier<PlaylistState> {
  late final PlaylistRepository _repository;

  @override
  PlaylistState build() {
    _repository = ref.watch(playlistRepositoryProvider);
    _loadPlaylists();
    return const PlaylistState(isLoading: true);
  }

  Future<void> _loadPlaylists() async {
    try {
      final playlists = await _repository.getPlaylists();
      state = state.copyWith(playlists: playlists, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al cargar listas de reproducción: $e',
      );
    }
  }

  Future<Playlist?> createPlaylist(String name, {String? coverPath}) async {
    try {
      final created = await _repository.createPlaylist(
        name,
        coverPath: coverPath,
      );
      state = state.copyWith(playlists: [created, ...state.playlists]);
      return created;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al crear la lista: $e');
      return null;
    }
  }

  Future<void> renamePlaylist(String playlistId, String newName) async {
    try {
      final updated = await _repository.renamePlaylist(playlistId, newName);
      state = state.copyWith(
        playlists: state.playlists
            .map((p) => p.id == playlistId ? updated : p)
            .toList(),
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al renombrar la lista: $e');
    }
  }

  Future<void> updatePlaylistCover(String playlistId, String? coverPath) async {
    try {
      final updated = await _repository.updatePlaylistCover(
        playlistId,
        coverPath,
      );
      state = state.copyWith(
        playlists: state.playlists
            .map((p) => p.id == playlistId ? updated : p)
            .toList(),
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al actualizar portada: $e');
    }
  }

  Future<void> deletePlaylist(String id) async {
    try {
      await _repository.deletePlaylist(id);
      state = state.copyWith(
        playlists: state.playlists.where((p) => p.id != id).toList(),
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al eliminar la lista: $e');
    }
  }

  Future<void> addSongToPlaylist(String playlistId, Song song) async {
    try {
      final updated = await _repository.addSongToPlaylist(playlistId, song);
      state = state.copyWith(
        playlists: state.playlists
            .map((p) => p.id == playlistId ? updated : p)
            .toList(),
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al añadir canción: $e');
    }
  }

  Future<void> addSongsToPlaylist(String playlistId, List<Song> songs) async {
    try {
      Playlist? lastUpdated;
      for (final song in songs) {
        lastUpdated = await _repository.addSongToPlaylist(playlistId, song);
      }
      if (lastUpdated != null) {
        state = state.copyWith(
          playlists: state.playlists
              .map((p) => p.id == playlistId ? lastUpdated! : p)
              .toList(),
        );
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al añadir canciones: $e');
    }
  }

  Future<void> removeSongFromPlaylist(String playlistId, int songId) async {
    try {
      final updated = await _repository.removeSongFromPlaylist(
        playlistId,
        songId,
      );
      state = state.copyWith(
        playlists: state.playlists
            .map((p) => p.id == playlistId ? updated : p)
            .toList(),
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al remover canción: $e');
    }
  }

  Future<void> reorderPlaylist(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    try {
      final updated = await _repository.reorderPlaylist(
        playlistId,
        oldIndex,
        newIndex,
      );
      state = state.copyWith(
        playlists: state.playlists
            .map((p) => p.id == playlistId ? updated : p)
            .toList(),
      );
    } catch (e) {
      state = state.copyWith(errorMessage: 'Error al reordenar lista: $e');
    }
  }

  Future<void> toggleFavorite(Song song) async {
    final isFav = state.isFavorite(song.id);
    if (isFav) {
      await removeSongFromPlaylist(PlaylistState.favoritesPlaylistId, song.id);
    } else {
      await addSongToPlaylist(PlaylistState.favoritesPlaylistId, song);
    }
  }
}
