import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/repositories/youtube_repository.dart';
import '../providers.dart';
import 'youtube_search_state.dart';

class YoutubeSearchNotifier extends Notifier<YoutubeSearchState> {
  /// Sin canción de YouTube reciente, se recomiendan las populares.
  static const String popularQuery = 'música en tendencia';

  late YoutubeRepository _repository;

  /// Si el usuario busca otra cosa antes de que llegue la respuesta anterior,
  /// la respuesta vieja se descarta para no pisar los resultados nuevos.
  int _latestRequestId = 0;

  @override
  YoutubeSearchState build() {
    _repository = ref.watch(youtubeRepositoryProvider);
    return const YoutubeSearchState();
  }

  Future<void> search(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return;

    final requestId = ++_latestRequestId;
    state = state.copyWith(
      query: query,
      isLoading: true,
      isLoadingMore: false,
      hasMore: false,
      clearError: true,
    );

    try {
      if (state.mode == YoutubeSearchMode.playlists) {
        final playlists = await _repository.searchPlaylists(query);
        if (requestId != _latestRequestId) return;
        state = state.copyWith(playlists: playlists, isLoading: false);
      } else if (state.mode == YoutubeSearchMode.channels) {
        final channels = await _repository.searchChannels(query);
        if (requestId != _latestRequestId) return;
        state = state.copyWith(channels: channels, isLoading: false);
      } else {
        final results = await _repository.search(query);
        if (requestId != _latestRequestId) return;
        state = state.copyWith(
          results: results,
          isLoading: false,
          hasMore: results.isNotEmpty,
        );
      }
    } catch (_) {
      if (requestId != _latestRequestId) return;
      state = state.copyWith(
        results: const [],
        playlists: const [],
        channels: const [],
        isLoading: false,
        errorMessage:
            'No se pudo buscar en YouTube. Revisa tu conexión e inténtalo de nuevo.',
      );
    }
  }

  /// Al llegar al final de la lista: trae la página siguiente de canciones.
  Future<void> loadMore() async {
    if (state.mode != YoutubeSearchMode.songs ||
        !state.hasMore ||
        state.isLoading ||
        state.isLoadingMore) {
      return;
    }
    final requestId = _latestRequestId;
    state = state.copyWith(isLoadingMore: true);
    try {
      final more = await _repository.searchMore();
      if (requestId != _latestRequestId) return;
      // YouTube a veces repite videos entre páginas.
      final seen = state.results.map((s) => s.youtubeId).toSet();
      final fresh = more.where((s) => seen.add(s.youtubeId)).toList();
      state = state.copyWith(
        results: [...state.results, ...fresh],
        isLoadingMore: false,
        hasMore: more.isNotEmpty,
      );
    } catch (error) {
      debugPrint('[YouTube] No se pudieron traer más resultados: $error');
      if (requestId != _latestRequestId) return;
      state = state.copyWith(isLoadingMore: false, hasMore: false);
    }
  }

  /// Cambia entre canciones y playlists; repite la búsqueda en el modo nuevo.
  Future<void> setMode(YoutubeSearchMode mode) async {
    if (mode == state.mode) return;
    state = state.copyWith(mode: mode, clearError: true);
    if (state.hasSearched) await search(state.query);
  }

  /// Recomendaciones para la pantalla sin búsqueda: relacionadas con
  /// [seedVideoId] (la última canción de YouTube que sonó) o populares.
  Future<void> loadRecommendations({String? seedVideoId}) async {
    final alreadyLoaded =
        state.recommendations.isNotEmpty &&
        state.recommendationsSeed == seedVideoId;
    if (alreadyLoaded || state.isLoadingRecommendations) return;

    state = state.copyWith(isLoadingRecommendations: true);
    try {
      final songs = seedVideoId != null
          ? await _repository.related(seedVideoId)
          : await _repository.search(popularQuery);
      state = state.copyWith(
        recommendations: songs,
        recommendationsSeed: seedVideoId,
        isLoadingRecommendations: false,
      );
    } catch (error) {
      debugPrint('[YouTube] No se pudieron cargar recomendaciones: $error');
      state = state.copyWith(isLoadingRecommendations: false);
    }
  }

  void clear() {
    _latestRequestId++;
    state = YoutubeSearchState(
      mode: state.mode,
      recommendations: state.recommendations,
      recommendationsSeed: state.recommendationsSeed,
    );
  }
}
