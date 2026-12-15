import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/lyrics_repository.dart';
import 'lyrics_state.dart';

import '../providers.dart';

class LyricsNotifier extends Notifier<LyricsState> {
  late final LyricsRepository _repository;

  @override
  LyricsState build() {
    _repository = ref.watch(lyricsRepositoryProvider);
    return const LyricsState();
  }

  void toggleVisibility() {
    state = state.copyWith(isVisible: !state.isVisible);
  }

  void setVisible(bool visible) {
    state = state.copyWith(isVisible: visible);
  }

  void toggleFullScreen() {
    state = state.copyWith(isFullScreen: !state.isFullScreen);
  }

  void setFullScreen(bool value) {
    state = state.copyWith(isFullScreen: value);
  }

  Future<void> loadLyricsForSong(Song song, {bool forceRefresh = false}) async {
    if (!forceRefresh &&
        state.forSongId == song.id &&
        state.currentLyrics != null) {
      return; // Ya cargada
    }

    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      forSongId: song.id,
      clearLyrics: true,
    );

    try {
      final lyrics = await _repository.getLyrics(
        song,
        forceRefresh: forceRefresh,
      );
      if (lyrics != null) {
        state = state.copyWith(
          currentLyrics: lyrics,
          isLoading: false,
          forSongId: song.id,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'No se encontraron letras para esta canción',
          forSongId: song.id,
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Error al obtener letras',
        forSongId: song.id,
      );
    }
  }

  Future<void> prefetchLyrics(Song song) async {
    try {
      final lyrics = await _repository.getLyrics(song);
      if (lyrics != null &&
          state.forSongId == song.id &&
          state.currentLyrics == null) {
        state = state.copyWith(
          currentLyrics: lyrics,
          isLoading: false,
          errorMessage: null,
        );
      }
    } catch (_) {}
  }

  void clear() {
    state = const LyricsState();
  }
}
