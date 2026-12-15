import 'package:equatable/equatable.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/youtube_channel.dart';
import '../../domain/entities/youtube_playlist.dart';

enum YoutubeSearchMode { songs, playlists, channels }

class YoutubeSearchState extends Equatable {
  final YoutubeSearchMode mode;

  /// Última búsqueda enviada (no lo que se está escribiendo).
  final String query;
  final List<Song> results;
  final List<YoutubePlaylist> playlists;
  final List<YoutubeChannel> channels;
  final bool isLoading;

  /// Pidiendo la página siguiente al llegar al final de la lista.
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;

  /// Se muestran mientras no hay búsqueda.
  final List<Song> recommendations;
  final bool isLoadingRecommendations;

  /// Video del que salieron las recomendaciones (null = populares).
  final String? recommendationsSeed;

  const YoutubeSearchState({
    this.mode = YoutubeSearchMode.songs,
    this.query = '',
    this.results = const [],
    this.playlists = const [],
    this.channels = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.errorMessage,
    this.recommendations = const [],
    this.isLoadingRecommendations = false,
    this.recommendationsSeed,
  });

  bool get hasSearched => query.isNotEmpty;

  YoutubeSearchState copyWith({
    YoutubeSearchMode? mode,
    String? query,
    List<Song>? results,
    List<YoutubePlaylist>? playlists,
    List<YoutubeChannel>? channels,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
    List<Song>? recommendations,
    bool? isLoadingRecommendations,
    String? recommendationsSeed,
  }) {
    return YoutubeSearchState(
      mode: mode ?? this.mode,
      query: query ?? this.query,
      results: results ?? this.results,
      playlists: playlists ?? this.playlists,
      channels: channels ?? this.channels,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      recommendations: recommendations ?? this.recommendations,
      isLoadingRecommendations:
          isLoadingRecommendations ?? this.isLoadingRecommendations,
      recommendationsSeed: recommendationsSeed ?? this.recommendationsSeed,
    );
  }

  @override
  List<Object?> get props => [
    mode,
    query,
    results,
    playlists,
    channels,
    isLoading,
    isLoadingMore,
    hasMore,
    errorMessage,
    recommendations,
    isLoadingRecommendations,
    recommendationsSeed,
  ];
}
