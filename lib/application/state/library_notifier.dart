import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/datasources/song_metadata_local_datasource.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/media_query_repository.dart';
import '../providers.dart';
import 'library_state.dart';

class LibraryNotifier extends Notifier<LibraryState> {
  late final MediaQueryRepository _mediaRepository;
  late final SongMetadataLocalDataSource _metadataDataSource;
  List<Song> _rawSongs = [];

  @override
  LibraryState build() {
    _mediaRepository = ref.watch(mediaQueryRepositoryProvider);
    _metadataDataSource = ref.watch(songMetadataLocalDataSourceProvider);
    Future.microtask(() => checkAndLoad());
    return const LibraryState();
  }

  List<Song> _applyDurationFilter(List<Song> songs, bool ignoreShort) {
    if (!ignoreShort) return songs;
    return songs.where((s) => s.durationMs >= 30000).toList();
  }

  Future<void> checkAndLoad() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final prefs = await SharedPreferences.getInstance();
    final ignoreShort = prefs.getBool('settings_ignore_short_audios') ?? true;
    state = state.copyWith(ignoreShortAudios: ignoreShort);

    final hasPerm = await _mediaRepository.checkPermission();
    if (!hasPerm) {
      final granted = await _mediaRepository.requestPermission();
      if (!granted) {
        state = state.copyWith(
          isLoading: false,
          hasPermission: false,
          errorMessage:
              'Permiso para acceder a los archivos de música denegado.',
        );
        return;
      }
    }

    await refreshLibrary();
  }

  Future<void> refreshLibrary() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final fetched = await _mediaRepository.fetchLocalSongs();
      final overrides = await _metadataDataSource.getAllSongMetadata();

      _rawSongs = fetched.map((s) {
        final override = overrides[s.id];
        if (override != null) {
          final t = override['title']?.trim();
          final a = override['artist']?.trim();
          final alb = override['album']?.trim();
          return s.copyWith(
            title: (t != null && t.isNotEmpty) ? t : s.title,
            artist: (a != null && a.isNotEmpty) ? a : s.artist,
            album: (alb != null && alb.isNotEmpty) ? alb : s.album,
          );
        }
        return s;
      }).toList();

      final filtered = _applyDurationFilter(_rawSongs, state.ignoreShortAudios);
      state = state.copyWith(
        isLoading: false,
        hasPermission: true,
        allSongs: filtered,
        filteredSongs: filtered,
      );
      if (state.searchQuery.isNotEmpty) {
        filter(state.searchQuery);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Ocurrió un error al escanear los archivos de audio.',
      );
    }
  }

  Future<void> setIgnoreShortAudios(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_ignore_short_audios', value);

    final filtered = _applyDurationFilter(_rawSongs, value);
    state = state.copyWith(
      ignoreShortAudios: value,
      allSongs: filtered,
      filteredSongs: filtered,
    );
    if (state.searchQuery.isNotEmpty) {
      filter(state.searchQuery);
    }
  }

  Future<void> toggleIgnoreShortAudios() async {
    await setIgnoreShortAudios(!state.ignoreShortAudios);
  }

  void filter(String query) {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty) {
      state = state.copyWith(searchQuery: '', filteredSongs: state.allSongs);
    } else {
      final filtered = state.allSongs.where((song) {
        final titleMatch = song.title.toLowerCase().contains(cleanQuery);
        final artistMatch = song.artist.toLowerCase().contains(cleanQuery);
        final albumMatch = song.album.toLowerCase().contains(cleanQuery);
        return titleMatch || artistMatch || albumMatch;
      }).toList();

      state = state.copyWith(searchQuery: query, filteredSongs: filtered);
    }
  }

  Future<void> updateSongMetadata({
    required int songId,
    required String title,
    required String artist,
    required String album,
  }) async {
    final cleanTitle = title.trim();
    final cleanArtist = artist.trim();
    final cleanAlbum = album.trim();

    await _metadataDataSource.saveSongMetadata(
      songId,
      title: cleanTitle,
      artist: cleanArtist,
      album: cleanAlbum,
    );

    Song? updatedSong;
    _rawSongs = _rawSongs.map((s) {
      if (s.id == songId) {
        updatedSong = s.copyWith(
          title: cleanTitle.isNotEmpty ? cleanTitle : s.title,
          artist: cleanArtist.isNotEmpty ? cleanArtist : s.artist,
          album: cleanAlbum.isNotEmpty ? cleanAlbum : s.album,
        );
        return updatedSong!;
      }
      return s;
    }).toList();

    final filtered = _applyDurationFilter(_rawSongs, state.ignoreShortAudios);
    state = state.copyWith(allSongs: filtered, filteredSongs: filtered);
    if (state.searchQuery.isNotEmpty) {
      filter(state.searchQuery);
    }

    if (updatedSong != null) {
      ref
          .read(playerNotifierProvider.notifier)
          .updateSongInPlayback(updatedSong!);
    }
  }
}
