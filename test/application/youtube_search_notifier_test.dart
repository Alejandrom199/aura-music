import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/application/providers.dart';
import 'package:music_player/application/state/youtube_search_state.dart';
import 'package:music_player/core/errors/failures.dart';
import 'package:music_player/domain/entities/playback_state.dart';
import 'package:music_player/domain/entities/song.dart';
import 'package:music_player/domain/entities/youtube_channel.dart';
import 'package:music_player/domain/entities/youtube_playlist.dart';
import 'package:music_player/domain/repositories/youtube_repository.dart';

Song _youtubeSong(String videoId) => Song(
  id: -videoId.length,
  title: 'Canción $videoId',
  artist: 'Canal',
  album: 'YouTube',
  uri: 'https://www.youtube.com/watch?v=$videoId',
  durationMs: 1000,
  source: SongSource.youtube,
  youtubeId: videoId,
);

/// Cada búsqueda queda pendiente hasta que la prueba la completa.
class _ControlledYoutubeRepository implements YoutubeRepository {
  final pending = <String, Completer<List<Song>>>{};

  @override
  Future<List<Song>> search(String query) {
    final completer = Completer<List<Song>>();
    pending[query] = completer;
    return completer.future;
  }

  /// Páginas siguientes que devolverá [searchMore], en orden.
  final morePages = <List<Song>>[];
  int searchMoreCalls = 0;

  @override
  Future<List<Song>> searchMore() async {
    searchMoreCalls++;
    return morePages.isEmpty ? const [] : morePages.removeAt(0);
  }

  @override
  Future<List<YoutubePlaylist>> searchPlaylists(String query) async => [
    YoutubePlaylist(
      id: 'PL1',
      title: 'Lista $query',
      videoCount: 3,
      thumbnailUrl: null,
    ),
  ];

  @override
  Future<List<Song>> playlistSongs(
    String playlistId, {
    int limit = 100,
  }) async => const [];

  @override
  Future<YoutubePlaylist> playlist(String playlistId) async => YoutubePlaylist(
    id: playlistId,
    title: 'Lista',
    videoCount: 0,
    thumbnailUrl: null,
  );

  @override
  Future<List<YoutubeChannel>> searchChannels(String query) async => [
    YoutubeChannel(id: 'UC1', name: 'Canal $query', avatarUrl: null),
  ];

  @override
  Future<YoutubeChannel> channel(String channelId) async =>
      YoutubeChannel(id: channelId, name: 'Canal', avatarUrl: null);

  @override
  Future<List<Song>> channelSongs(String channelId) async => const [];

  @override
  Future<List<Song>> channelSongsMore() async => const [];

  @override
  Future<List<Song>> related(String videoId) async => [_youtubeSong('rel')];
}

void main() {
  late _ControlledYoutubeRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _ControlledYoutubeRepository();
    container = ProviderContainer(
      overrides: [youtubeRepositoryProvider.overrideWithValue(repository)],
    );
  });

  tearDown(() => container.dispose());

  YoutubeSearchState currentState() =>
      container.read(youtubeSearchNotifierProvider);

  test('muestra los resultados de la búsqueda', () async {
    final notifier = container.read(youtubeSearchNotifierProvider.notifier);

    final search = notifier.search('  queen  ');
    expect(currentState().isLoading, isTrue);
    expect(currentState().query, 'queen');

    repository.pending['queen']!.complete([_youtubeSong('abc')]);
    await search;

    expect(currentState().isLoading, isFalse);
    expect(currentState().results.single.youtubeId, 'abc');
  });

  test(
    'una respuesta vieja no pisa los resultados de la búsqueda nueva',
    () async {
      final notifier = container.read(youtubeSearchNotifierProvider.notifier);

      final oldSearch = notifier.search('queen');
      final newSearch = notifier.search('bad bunny');

      repository.pending['bad bunny']!.complete([_youtubeSong('nuevo')]);
      await newSearch;
      repository.pending['queen']!.complete([_youtubeSong('viejo')]);
      await oldSearch;

      expect(currentState().query, 'bad bunny');
      expect(currentState().results.single.youtubeId, 'nuevo');
    },
  );

  test('si YouTube falla, muestra un error y deja de cargar', () async {
    final notifier = container.read(youtubeSearchNotifierProvider.notifier);

    final search = notifier.search('queen');
    repository.pending['queen']!.completeError(const YoutubeFailure());
    await search;

    expect(currentState().isLoading, isFalse);
    expect(currentState().results, isEmpty);
    expect(currentState().errorMessage, isNotNull);
  });

  test('una búsqueda vacía no llama a YouTube', () async {
    await container.read(youtubeSearchNotifierProvider.notifier).search('   ');

    expect(repository.pending, isEmpty);
    expect(currentState().hasSearched, isFalse);
  });

  test('al bajar trae más resultados sin repetir videos', () async {
    final notifier = container.read(youtubeSearchNotifierProvider.notifier);
    final search = notifier.search('queen');
    repository.pending['queen']!.complete([
      _youtubeSong('a'),
      _youtubeSong('b'),
    ]);
    await search;

    repository.morePages.add([_youtubeSong('b'), _youtubeSong('c')]);
    await notifier.loadMore();
    expect(currentState().results.map((s) => s.youtubeId), ['a', 'b', 'c']);
    expect(currentState().hasMore, isTrue);

    // Página vacía: ya no hay más y no se vuelve a pedir.
    await notifier.loadMore();
    expect(currentState().hasMore, isFalse);
    await notifier.loadMore();
    expect(repository.searchMoreCalls, 2);
  });

  test('en modo playlists busca playlists', () async {
    final notifier = container.read(youtubeSearchNotifierProvider.notifier);
    await notifier.setMode(YoutubeSearchMode.playlists);
    await notifier.search('salsa');

    expect(currentState().playlists.single.title, 'Lista salsa');
    expect(repository.pending, isEmpty);
  });

  test('recomendaciones relacionadas con la última canción', () async {
    await container
        .read(youtubeSearchNotifierProvider.notifier)
        .loadRecommendations(seedVideoId: 'x');

    expect(currentState().recommendations.single.youtubeId, 'rel');
    expect(currentState().recommendationsSeed, 'x');
  });

  test('en modo canales busca canales', () async {
    final notifier = container.read(youtubeSearchNotifierProvider.notifier);
    await notifier.setMode(YoutubeSearchMode.channels);
    await notifier.search('bad bunny');

    expect(currentState().channels.single.name, 'Canal bad bunny');
    expect(repository.pending, isEmpty);
  });

  test('arregla las fotos de canal que YouTube manda mal', () {
    expect(
      YoutubeChannel.normalizeImageUrl('https:https://yt3.ggpht.com/a=s176'),
      'https://yt3.ggpht.com/a=s176',
    );
    expect(
      YoutubeChannel.normalizeImageUrl('//yt3.ggpht.com/a'),
      'https://yt3.ggpht.com/a',
    );
    expect(YoutubeChannel.normalizeImageUrl(''), isNull);
  });

  test('reconoce la portada personalizada de una playlist', () {
    expect(
      YoutubePlaylist.isCustomCover(
        'https://i.ytimg.com/pl_c/PL123/studio_square_thumbnail.jpg',
      ),
      isTrue,
    );
    expect(
      YoutubePlaylist.isCustomCover('https://i.ytimg.com/vi/abc/hqdefault.jpg'),
      isFalse,
    );
  });

  test('reconoce links de playlist de YouTube', () {
    const id = 'PL8vlQ3EW76EIFpbWQvn6Enb2-SwUaDMYD';
    const casos = {
      'https://youtube.com/playlist?list=$id&si=O2BH9QHKsgyTMteg': id,
      'https://www.youtube.com/watch?v=abc123&list=$id': id,
      'music.youtube.com/playlist?list=$id': id,
      '  https://youtube.com/playlist?list=$id  ': id,
      'bad bunny': null,
      'https://ejemplo.com/playlist?list=$id': null,
      'https://youtube.com/playlist?list=corto': null,
    };
    casos.forEach((texto, esperado) {
      expect(YoutubePlaylist.idFromLink(texto), esperado, reason: texto);
    });
  });

  test('PlaybackState limpia el error solo cuando se pide', () {
    const failed = PlaybackState(playbackError: 'falló');

    expect(failed.copyWith(isPlaying: true).playbackError, 'falló');
    expect(failed.copyWith(clearPlaybackError: true).playbackError, isNull);
  });
}
