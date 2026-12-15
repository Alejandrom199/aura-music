import 'package:equatable/equatable.dart';
import '../../domain/entities/playlist.dart';

class PlaylistState extends Equatable {
  static const String favoritesPlaylistId = 'favorites';

  final List<Playlist> playlists;
  final bool isLoading;
  final String? errorMessage;

  const PlaylistState({
    this.playlists = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  Playlist get favoritesPlaylist {
    for (final p in playlists) {
      if (p.id == favoritesPlaylistId) return p;
    }
    return Playlist(
      id: favoritesPlaylistId,
      name: 'Música que te gustó',
      createdAt: DateTime(2026),
      songs: const [],
    );
  }

  List<Playlist> get customPlaylists =>
      playlists.where((p) => p.id != favoritesPlaylistId).toList();

  bool isFavorite(int songId) =>
      favoritesPlaylist.songs.any((s) => s.id == songId);

  PlaylistState copyWith({
    List<Playlist>? playlists,
    bool? isLoading,
    String? errorMessage,
  }) {
    return PlaylistState(
      playlists: playlists ?? this.playlists,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [playlists, isLoading, errorMessage];
}
