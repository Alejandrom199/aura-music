import 'package:equatable/equatable.dart';

import 'song.dart';

/// Cuántas veces y cuándo se escuchó una canción.
class PlayRecord extends Equatable {
  final Song song;
  final int playCount;
  final DateTime lastPlayedAt;

  const PlayRecord({
    required this.song,
    required this.playCount,
    required this.lastPlayedAt,
  });

  @override
  List<Object?> get props => [song, playCount, lastPlayedAt];
}

/// Un artista que el usuario escucha, con la canción suya que más oye
/// (de ahí sale la foto).
class TopArtist extends Equatable {
  final String name;
  final int playCount;
  final Song topSong;

  /// Sus canciones escuchadas, de la más oída a la menos.
  final List<Song> songs;

  const TopArtist({
    required this.name,
    required this.playCount,
    required this.topSong,
    required this.songs,
  });

  @override
  List<Object?> get props => [name, playCount, topSong, songs];
}

/// Lo que el usuario escuchó en este teléfono. Es la base del inicio
/// personalizado ("lo que más escuchas", "escuchado recientemente"...).
///
/// Inmutable: cada escucha devuelve un historial nuevo.
class ListeningHistory extends Equatable {
  /// Máximo de canciones recordadas. Al pasarse, se olvida la que hace más
  /// tiempo no se escucha.
  static const int maxRecords = 300;

  /// R-H1: tiempo de escucha para que cuente como "escuchada".
  static const Duration minListenTime = Duration(seconds: 30);

  /// R-H2: para "lo que más escuchas" hay que haberla oído al menos 2 veces
  /// (una sola vez no es "seguido").
  static const int minPlaysForFrequent = 2;

  /// Nombres de artista que no son artistas reales.
  static const Set<String> _unknownArtists = {
    '',
    '<unknown>',
    'unknown',
    'artista desconocido',
  };

  final List<PlayRecord> records;

  const ListeningHistory([this.records = const []]);

  bool get isEmpty => records.isEmpty;

  /// R-H1: una canción cuenta como escuchada al pasar [minListenTime]; si
  /// dura menos de un minuto, al pasar la mitad. Así saltar una canción a
  /// los pocos segundos no la cuenta.
  static bool countsAsPlay(Duration listened, Duration songDuration) {
    final isShort =
        songDuration > Duration.zero &&
        songDuration < const Duration(minutes: 1);
    final needed = isShort ? songDuration ~/ 2 : minListenTime;
    return listened >= needed;
  }

  /// Misma canción = mismo video de YouTube o mismo archivo local.
  static String keyOf(Song song) =>
      song.youtubeId != null ? 'yt:${song.youtubeId}' : 'local:${song.id}';

  /// Suma una escucha de [song] en [at].
  ListeningHistory recordPlay(Song song, DateTime at) {
    final key = keyOf(song);
    final previous = records.where((r) => keyOf(r.song) == key);
    final updated = PlayRecord(
      // La versión más nueva de los datos (título o portada pudieron cambiar).
      song: song,
      playCount: previous.isEmpty ? 1 : previous.first.playCount + 1,
      lastPlayedAt: at,
    );
    final others = records.where((r) => keyOf(r.song) != key).toList();
    final next = [updated, ...others];
    if (next.length > maxRecords) {
      next.sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
      next.removeRange(maxRecords, next.length);
    }
    return ListeningHistory(next);
  }

  /// Lo último escuchado primero.
  List<Song> recent({int limit = 12}) {
    final sorted = [...records]
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    return sorted.take(limit).map((r) => r.song).toList();
  }

  /// R-H2: las más escuchadas (mínimo [minPlaysForFrequent] veces). Empate:
  /// gana la escuchada más recientemente.
  List<PlayRecord> frequent({int limit = 10}) {
    final sorted =
        records.where((r) => r.playCount >= minPlaysForFrequent).toList()
          ..sort(_byPlaysThenRecent);
    return sorted.take(limit).toList();
  }

  /// R-H3: artistas por total de escuchas de sus canciones. Se agrupan sin
  /// importar mayúsculas ni espacios; los "desconocidos" no cuentan.
  List<TopArtist> topArtists({int limit = 8}) {
    final byArtist = <String, List<PlayRecord>>{};
    for (final record in records) {
      final name = record.song.artist.trim();
      final key = name.toLowerCase();
      if (_unknownArtists.contains(key)) continue;
      byArtist.putIfAbsent(key, () => []).add(record);
    }
    final artists = byArtist.values.map((list) {
      list.sort(_byPlaysThenRecent);
      return TopArtist(
        name: list.first.song.artist.trim(),
        playCount: list.fold(0, (sum, r) => sum + r.playCount),
        topSong: list.first.song,
        songs: list.map((r) => r.song).toList(),
      );
    }).toList()..sort((a, b) => b.playCount.compareTo(a.playCount));
    return artists.take(limit).toList();
  }

  /// R-H4: canción de YouTube en la que basar "Para ti": la más escuchada;
  /// si ninguna se repite, la última. Null si no hay de YouTube.
  Song? recommendationSeed() {
    final youtube = records.where((r) => r.song.youtubeId != null).toList();
    if (youtube.isEmpty) return null;
    final frequentYoutube =
        youtube.where((r) => r.playCount >= minPlaysForFrequent).toList()
          ..sort(_byPlaysThenRecent);
    if (frequentYoutube.isNotEmpty) return frequentYoutube.first.song;
    youtube.sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    return youtube.first.song;
  }

  /// Si el usuario ya escuchó esta canción (para no recomendársela).
  bool contains(Song song) {
    final key = keyOf(song);
    return records.any((r) => keyOf(r.song) == key);
  }

  static int _byPlaysThenRecent(PlayRecord a, PlayRecord b) {
    final byPlays = b.playCount.compareTo(a.playCount);
    return byPlays != 0 ? byPlays : b.lastPlayedAt.compareTo(a.lastPlayedAt);
  }

  @override
  List<Object?> get props => [records];
}
