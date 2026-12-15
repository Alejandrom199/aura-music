import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/data/datasources/youtube_remote_datasource.dart';
import 'package:music_player/data/models/playlist_model.dart';
import 'package:music_player/data/models/song_model.dart';
import 'package:music_player/domain/entities/song.dart';

void main() {
  group('YoutubeSongMapper.idFor', () {
    test('es estable entre llamadas para el mismo videoId', () {
      expect(
        YoutubeSongMapper.idFor('dQw4w9WgXcQ'),
        YoutubeSongMapper.idFor('dQw4w9WgXcQ'),
      );
    });

    test('siempre es negativo para no chocar con IDs de MediaStore', () {
      for (final videoId in ['dQw4w9WgXcQ', 'a', '', 'zzzzzzzzzzz', '-_-_-_']) {
        expect(YoutubeSongMapper.idFor(videoId), lessThan(0));
      }
    });

    test('videoIds distintos dan IDs distintos', () {
      expect(
        YoutubeSongMapper.idFor('dQw4w9WgXcQ'),
        isNot(YoutubeSongMapper.idFor('9bZkp7q19f0')),
      );
    });
  });

  group('Serialización de canciones de YouTube', () {
    const youtubeSong = Song(
      id: -12345,
      title: 'Canción',
      artist: 'Canal',
      album: 'YouTube',
      uri: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      durationMs: 212000,
      source: SongSource.youtube,
      youtubeId: 'dQw4w9WgXcQ',
      artworkUrl: 'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
    );

    test('una playlist guarda y recupera el origen YouTube', () {
      final playlist = PlaylistModel(
        id: 'p1',
        name: 'Mix',
        createdAt: DateTime(2026, 12, 3),
        songs: const [youtubeSong],
      );

      final restored = PlaylistModel.fromJson(playlist.toJson()).songs.single;

      expect(restored.isYoutube, isTrue);
      expect(restored.youtubeId, 'dQw4w9WgXcQ');
      expect(restored.artworkUrl, youtubeSong.artworkUrl);
    });

    test('JSON guardado antes de YouTube se lee como canción local', () {
      final legacySong = LocalSongModel.fromJson({
        'id': 7,
        'title': 'Vieja',
        'artist': 'Artista',
        'album': 'Álbum',
        'uri': 'content://media/external/audio/media/7',
        'durationMs': 1000,
      });

      expect(legacySong.source, SongSource.local);
      expect(legacySong.youtubeId, isNull);
    });
  });
}
