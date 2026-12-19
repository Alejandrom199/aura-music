import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/domain/entities/listening_history.dart';
import 'package:music_player/domain/entities/song.dart';

Song yt(String id, {String artist = 'Bad Bunny', int seconds = 200}) => Song(
  id: -id.hashCode.abs(),
  title: 'Canción $id',
  artist: artist,
  album: 'YouTube',
  uri: 'yt:$id',
  durationMs: seconds * 1000,
  source: SongSource.youtube,
  youtubeId: id,
);

Song local(int id, {String artist = 'Maluma'}) => Song(
  id: id,
  title: 'Local $id',
  artist: artist,
  album: 'Disco',
  uri: 'content://$id',
  durationMs: 180000,
);

void main() {
  final t0 = DateTime(2026, 12, 18, 10);
  DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

  group('R-H1: cuándo cuenta como escuchada', () {
    test('Dada una canción normal, cuenta a los 30 s y no antes', () {
      const song = Duration(minutes: 3);
      expect(
        ListeningHistory.countsAsPlay(const Duration(seconds: 29), song),
        isFalse,
      );
      expect(
        ListeningHistory.countsAsPlay(const Duration(seconds: 30), song),
        isTrue,
      );
    });
    test('Dada una canción de 40 s, cuenta a la mitad (20 s)', () {
      const song = Duration(seconds: 40);
      expect(
        ListeningHistory.countsAsPlay(const Duration(seconds: 19), song),
        isFalse,
      );
      expect(
        ListeningHistory.countsAsPlay(const Duration(seconds: 20), song),
        isTrue,
      );
    });
    test('Sin duración conocida, usa los 30 s', () {
      expect(
        ListeningHistory.countsAsPlay(
          const Duration(seconds: 30),
          Duration.zero,
        ),
        isTrue,
      );
    });
  });

  test('escuchar la misma canción dos veces suma, no la duplica', () {
    final history = const ListeningHistory()
        .recordPlay(yt('a'), at(0))
        .recordPlay(yt('a'), at(5));
    expect(history.records, hasLength(1));
    expect(history.records.single.playCount, 2);
    expect(history.records.single.lastPlayedAt, at(5));
  });

  test('una local y una de YouTube con el mismo id no se mezclan', () {
    final song = local(7);
    final history = const ListeningHistory()
        .recordPlay(song, at(0))
        .recordPlay(yt('7'), at(1));
    expect(history.records, hasLength(2));
  });

  test('recientes: lo último primero', () {
    final history = const ListeningHistory()
        .recordPlay(yt('a'), at(0))
        .recordPlay(yt('b'), at(1))
        .recordPlay(yt('a'), at(2));
    expect(history.recent().map((s) => s.youtubeId), ['a', 'b']);
  });

  test(
    'R-H2: lo más escuchado pide al menos 2 escuchas; empate = reciente',
    () {
      var history = const ListeningHistory();
      history = history.recordPlay(yt('una_vez'), at(0));
      for (var i = 0; i < 3; i++) {
        history = history.recordPlay(yt('tres'), at(i));
      }
      history = history
          .recordPlay(yt('dos_vieja'), at(1))
          .recordPlay(yt('dos_vieja'), at(2))
          .recordPlay(yt('dos_nueva'), at(8))
          .recordPlay(yt('dos_nueva'), at(9));
      expect(history.frequent().map((r) => r.song.youtubeId), [
        'tres',
        'dos_nueva',
        'dos_vieja',
      ]);
    },
  );

  test(
    'R-H3: artistas agrupados sin importar mayúsculas; sin desconocidos',
    () {
      final history = const ListeningHistory()
          .recordPlay(yt('a', artist: 'Bad Bunny'), at(0))
          .recordPlay(yt('a', artist: 'Bad Bunny'), at(1))
          .recordPlay(yt('b', artist: 'bad bunny '), at(2))
          .recordPlay(yt('c', artist: 'Karol G'), at(3))
          .recordPlay(local(1, artist: '<unknown>'), at(4));
      final artists = history.topArtists();
      expect(artists.map((a) => a.name), ['Bad Bunny', 'Karol G']);
      expect(artists.first.playCount, 3);
      expect(artists.first.topSong.youtubeId, 'a');
    },
  );

  test('R-H4: la semilla es la de YouTube más escuchada, si no la última', () {
    final soloUna = const ListeningHistory()
        .recordPlay(yt('vieja'), at(0))
        .recordPlay(yt('nueva'), at(1))
        .recordPlay(local(3), at(2));
    expect(soloUna.recommendationSeed()?.youtubeId, 'nueva');

    final conFavorita = soloUna
        .recordPlay(yt('vieja'), at(3))
        .recordPlay(yt('nueva'), at(4))
        .recordPlay(yt('vieja'), at(5));
    expect(conFavorita.recommendationSeed()?.youtubeId, 'vieja');

    expect(
      const ListeningHistory().recordPlay(local(1), at(0)).recommendationSeed(),
      isNull,
    );
  });

  test('pasado el máximo, se olvida la que hace más tiempo no suena', () {
    var history = const ListeningHistory();
    for (var i = 0; i <= ListeningHistory.maxRecords; i++) {
      history = history.recordPlay(yt('s$i'), at(i));
    }
    expect(history.records, hasLength(ListeningHistory.maxRecords));
    expect(history.contains(yt('s0')), isFalse);
    expect(history.contains(yt('s${ListeningHistory.maxRecords}')), isTrue);
  });
}
