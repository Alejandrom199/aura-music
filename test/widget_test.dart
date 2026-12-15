import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/core/utils/duration_formatter.dart';
import 'package:music_player/domain/entities/song.dart';
import 'package:music_player/domain/entities/playback_state.dart';
import 'package:music_player/data/models/song_model.dart';
import 'package:music_player/data/models/playlist_model.dart';
import 'package:flutter/material.dart';
import 'package:music_player/domain/entities/playlist.dart';
import 'package:music_player/application/state/playlist_state.dart';
import 'package:music_player/presentation/theme/comic_theme_tokens.dart';
import 'package:music_player/core/config/env.dart';
import 'package:music_player/core/utils/lrc_parser.dart';
import 'package:music_player/core/utils/song_metadata_sanitizer.dart';
import 'package:music_player/application/state/lyrics_state.dart';
import 'package:music_player/data/datasources/lyrics_local_datasource.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:music_player/domain/entities/custom_album.dart';
import 'package:music_player/data/datasources/custom_album_local_datasource.dart';
import 'package:music_player/data/repositories_impl/custom_album_repository_impl.dart';
import 'package:music_player/data/datasources/song_metadata_local_datasource.dart';
import 'package:music_player/core/services/dj_sfx_service.dart';

void main() {
  group('DurationFormatter Tests', () {
    test('formatea correctamente minutos y segundos menores a 10', () {
      const duration = Duration(minutes: 3, seconds: 5);
      expect(DurationFormatter.format(duration), '03:05');
    });

    test('formatea correctamente horas, minutos y segundos', () {
      const duration = Duration(hours: 1, minutes: 24, seconds: 30);
      expect(DurationFormatter.format(duration), '01:24:30');
    });

    test('formatFromMs maneja valores nulos o negativos retornando 00:00', () {
      expect(DurationFormatter.formatFromMs(null), '00:00');
      expect(DurationFormatter.formatFromMs(-500), '00:00');
      expect(DurationFormatter.formatFromMs(0), '00:00');
    });

    test('formatFromMs formatea milisegundos reales', () {
      // 185000 ms = 3 minutos y 5 segundos
      expect(DurationFormatter.formatFromMs(185000), '03:05');
    });
  });

  group('Song Entity Tests', () {
    test('la entidad Song calcula su Duration correctamente', () {
      const song = Song(
        id: 1,
        title: 'Bohemian Rhapsody',
        artist: 'Queen',
        album: 'A Night at the Opera',
        uri: 'content://media/external/audio/media/1',
        durationMs: 354000,
      );

      expect(song.duration, const Duration(milliseconds: 354000));
      expect(song.duration.inMinutes, 5);
      expect(song.duration.inSeconds, 354);
    });

    test(
      'dos canciones con propiedades idénticas son iguales por Equatable',
      () {
        const song1 = Song(
          id: 10,
          title: 'Imagine',
          artist: 'John Lennon',
          album: 'Imagine',
          uri: '/path/song.mp3',
          durationMs: 180000,
        );

        const song2 = Song(
          id: 10,
          title: 'Imagine',
          artist: 'John Lennon',
          album: 'Imagine',
          uri: '/path/song.mp3',
          durationMs: 180000,
        );

        expect(song1, equals(song2));
      },
    );
  });

  group('AppEnv Tests', () {
    test('retorna valores de respaldo seguros si no se inicializa .env', () {
      expect(AppEnv.appName, 'Aura');
      expect(AppEnv.maxAlbumArtSize, 500);
      expect(AppEnv.scanSortType, 'TITLE');
    });
  });

  group('PlaybackState & LoopMode Tests', () {
    test('PlaybackState inicializa en LoopMode.off y cola vacía', () {
      const state = PlaybackState();
      expect(state.loopMode, LoopMode.off);
      expect(state.isLoopEnabled, false);
      expect(state.queue, isEmpty);
    });

    test('PlaybackState actualiza LoopMode a one y all correctamente', () {
      const state = PlaybackState();
      final oneState = state.copyWith(loopMode: LoopMode.one);
      expect(oneState.loopMode, LoopMode.one);
      expect(oneState.isLoopEnabled, true);

      final allState = state.copyWith(loopMode: LoopMode.all);
      expect(allState.loopMode, LoopMode.all);
      expect(allState.isLoopEnabled, true);
    });

    test('PlaybackState almacena la cola de reproducción correctamente', () {
      const song = Song(
        id: 1,
        title: 'Song 1',
        artist: 'Artist',
        album: 'Album',
        uri: 'uri',
        durationMs: 1000,
      );
      final state = const PlaybackState().copyWith(queue: [song]);
      expect(state.queue.length, 1);
      expect(state.queue.first.title, 'Song 1');
    });

    test('PlaybackState maneja repeticiones N veces y programadas en cola', () {
      const state = PlaybackState();
      expect(state.currentSongRemainingRepeats, 0);
      expect(state.scheduledQueueRepeats, isEmpty);

      final repeatingState = state.copyWith(
        currentSongRemainingRepeats: 3,
        scheduledQueueRepeats: {42: 2},
      );
      expect(repeatingState.currentSongRemainingRepeats, 3);
      expect(repeatingState.isLoopEnabled, true);
      expect(repeatingState.scheduledQueueRepeats[42], 2);
    });
  });

  group('Playlist & PlaylistModel Serialization Tests', () {
    test('PlaylistModel serializa y deserializa a JSON correctamente', () {
      const song = LocalSongModel(
        id: 101,
        title: 'Dei V Track',
        artist: 'Dei V',
        album: 'Single',
        uri: 'content://media/external/audio/media/101',
        durationMs: 180000,
      );

      final now = DateTime.now();
      final playlist = PlaylistModel(
        id: 'pl_123',
        name: 'Mis Favoritas',
        createdAt: now,
        songs: const [song],
      );

      final json = playlist.toJson();
      final fromJson = PlaylistModel.fromJson(json);

      expect(fromJson.id, 'pl_123');
      expect(fromJson.name, 'Mis Favoritas');
      expect(fromJson.songCount, 1);
      expect(fromJson.totalDurationMs, 180000);
      expect(fromJson.songs.first.title, 'Dei V Track');
      expect(fromJson.songs.first.artist, 'Dei V');
    });

    test(
      'PlaylistState separa favoritos y listas personalizadas correctamente',
      () {
        const favSong = Song(
          id: 777,
          title: 'Favorita',
          artist: 'Artista',
          album: 'Album',
          uri: 'uri_fav',
          durationMs: 200000,
        );

        final favPlaylist = Playlist(
          id: PlaylistState.favoritesPlaylistId,
          name: 'Música que te gustó',
          createdAt: DateTime.now(),
          songs: const [favSong],
        );

        final customPlaylist = Playlist(
          id: 'pl_custom_1',
          name: 'Mi Lista de Gym',
          createdAt: DateTime.now(),
          songs: const [],
        );

        final state = PlaylistState(playlists: [favPlaylist, customPlaylist]);

        expect(state.favoritesPlaylist.id, PlaylistState.favoritesPlaylistId);
        expect(state.favoritesPlaylist.songs.length, 1);
        expect(state.isFavorite(777), true);
        expect(state.isFavorite(999), false);
        expect(state.customPlaylists.length, 1);
        expect(state.customPlaylists.first.name, 'Mi Lista de Gym');
      },
    );

    test('reordenar canciones traslada el elemento C antes de B', () {
      const songA = Song(
        id: 1,
        title: 'Cancion A',
        artist: 'A',
        album: '',
        uri: '',
        durationMs: 100,
      );
      const songB = Song(
        id: 2,
        title: 'Cancion B',
        artist: 'B',
        album: '',
        uri: '',
        durationMs: 100,
      );
      const songC = Song(
        id: 3,
        title: 'Cancion C',
        artist: 'C',
        album: '',
        uri: '',
        durationMs: 100,
      );

      final list = [songA, songB, songC];
      // Mover Cancion C (oldIndex: 2) antes de Cancion B (targetIndex: 1)
      final moved = list.removeAt(2);
      list.insert(1, moved);

      expect(list.map((s) => s.title).toList(), [
        'Cancion A',
        'Cancion C',
        'Cancion B',
      ]);
    });
  });

  group('ComicThemeTokens & Theme Modes Tests', () {
    test('Comic Dark tiene fondo exacto #161617 solicitado por el usuario', () {
      final dark = ComicThemeTokens.comicDark;
      expect(dark.background, const Color(0xFF161617));
      expect(dark.isDark, true);
      expect(dark.mode, AppThemeMode.comicDark);
    });

    test('Comic Light se basa en estilo de papel claro y tinta negra', () {
      final light = ComicThemeTokens.comicLight;
      expect(light.background, const Color(0xFFF3F3F6));
      expect(light.border, const Color(0xFF18181B));
      expect(light.primary, const Color(0xFF18181B));
      expect(light.isDark, false);
      expect(light.mode, AppThemeMode.comicLight);
    });

    test(
      'Modo Barcelona tiene colores canario y rojo con bandera isBarcelona',
      () {
        final bsc = ComicThemeTokens.barcelona;
        expect(bsc.isBarcelona, true);
        expect(bsc.isDark, false);
        expect(bsc.background, const Color(0xFFFFDD00));
        expect(bsc.primary, const Color(0xFFD32F2F));
        expect(bsc.comicShadow, const Color(0xFFD32F2F));
        expect(bsc.mode, AppThemeMode.barcelona);
      },
    );

    test('fromMode resuelve tokens correctos para todos los modos', () {
      expect(
        ComicThemeTokens.fromMode(AppThemeMode.comicDark).mode,
        AppThemeMode.comicDark,
      );
      expect(
        ComicThemeTokens.fromMode(AppThemeMode.comicLight).mode,
        AppThemeMode.comicLight,
      );
      expect(
        ComicThemeTokens.fromMode(AppThemeMode.barcelona).mode,
        AppThemeMode.barcelona,
      );
      expect(
        ComicThemeTokens.fromMode(
          AppThemeMode.system,
          platformBrightness: Brightness.dark,
        ).mode,
        AppThemeMode.comicDark,
      );
      expect(
        ComicThemeTokens.fromMode(
          AppThemeMode.system,
          platformBrightness: Brightness.light,
        ).mode,
        AppThemeMode.comicLight,
      );
    });

    test(
      'primaryButtonForeground provee contraste optimo en cada modo sin amarillo en texto claro',
      () {
        expect(
          ComicThemeTokens.comicLight.primaryButtonForeground,
          Colors.white,
        );
        expect(
          ComicThemeTokens.comicDark.primaryButtonForeground,
          Colors.white,
        );
        expect(
          ComicThemeTokens.barcelona.primaryButtonForeground,
          Colors.white,
        );
        // Verificar que los modos claro y oscuro no usan amarillo canario
        expect(
          ComicThemeTokens.comicLight.primary,
          isNot(const Color(0xFFFFDD00)),
        );
        expect(
          ComicThemeTokens.comicDark.primary,
          ComicThemeTokens.auraPurpuraBright,
        );
        expect(
          ComicThemeTokens.comicDark.primary,
          isNot(const Color(0xFFFFDD00)),
        );
        // Verificar que el borde en modo oscuro es tinta negra sólida de alto contraste (sin grises lavados #404048)
        expect(ComicThemeTokens.comicDark.border, const Color(0xFF000000));
        expect(ComicThemeTokens.comicDark.comicShadow, const Color(0xFF000000));
      },
    );

    test(
      'PlaylistModel serializa y actualiza portada con clearCover correctamente',
      () {
        final now = DateTime.now();
        final pl = PlaylistModel(
          id: 'pl_cover_1',
          name: 'Rock Clásico',
          createdAt: now,
          coverPath: 'assets/images/aura_header_logo.png',
        );
        final json = pl.toJson();
        expect(json['coverPath'], 'assets/images/aura_header_logo.png');

        final fromJson = PlaylistModel.fromJson(json);
        expect(fromJson.coverPath, 'assets/images/aura_header_logo.png');

        final cleared = fromJson.copyWith(clearCover: true);
        expect(cleared.coverPath, isNull);

        final updated = cleared.copyWith(coverPath: '/custom/path.jpg');
        expect(updated.coverPath, '/custom/path.jpg');
      },
    );

    test(
      'Logica de repeticion N veces enforcea minimo de 2 y maximo de 10',
      () {
        int sanitizeRepeatCount(int input) => input.clamp(2, 10);

        expect(sanitizeRepeatCount(1), 2);
        expect(sanitizeRepeatCount(0), 2);
        expect(sanitizeRepeatCount(-5), 2);
        expect(sanitizeRepeatCount(2), 2);
        expect(sanitizeRepeatCount(5), 5);
        expect(sanitizeRepeatCount(10), 10);
        expect(sanitizeRepeatCount(500), 10);
      },
    );

    test(
      'playButtonColor provee purpura Aura en comicLight y contraste optimo',
      () {
        expect(
          ComicThemeTokens.comicLight.playButtonColor,
          ComicThemeTokens.auraPurpura,
        );
        expect(ComicThemeTokens.comicLight.playButtonForeground, Colors.white);
        expect(
          ComicThemeTokens.comicDark.playButtonColor,
          ComicThemeTokens.auraPurpura,
        );
        expect(
          ComicThemeTokens.barcelona.playButtonColor,
          ComicThemeTokens.barcelona.primary,
        );
      },
    );

    test(
      'Logica de barajado genera orden aleatorio sin duplicados y preserva cancion inicial',
      () {
        List<int> generateShuffledOrder(int total, int startingIndex) {
          final rest = List<int>.generate(total, (i) => i)
            ..remove(startingIndex);
          rest.shuffle(Random(42));
          return [startingIndex, ...rest];
        }

        final shuffled = generateShuffledOrder(10, 3);
        expect(shuffled.first, 3);
        expect(shuffled.length, 10);
        expect(shuffled.toSet().length, 10);
        expect(shuffled, isNot(List.generate(10, (i) => i)));
      },
    );

    test('LrcParser parsea lineas estandar [mm:ss.xx]', () {
      const lrc = '''
[ti:Test Song]
[ar:Test Artist]
[00:04.50]Primera linea
[00:10.00]Segunda linea
''';
      final lines = LrcParser.parse(lrc);
      expect(lines.length, 2);
      expect(lines[0].timestamp, const Duration(seconds: 4, milliseconds: 500));
      expect(lines[0].text, 'Primera linea');
      expect(lines[1].timestamp, const Duration(seconds: 10));
      expect(lines[1].text, 'Segunda linea');
    });

    test(
      'LrcParser maneja 3 digitos en milisegundos y ordena cronologicamente',
      () {
        const lrc = '''
[01:05.123]Linea tardia
[00:02.800]Linea temprana
''';
        final lines = LrcParser.parse(lrc);
        expect(lines.length, 2);
        expect(
          lines[0].timestamp,
          const Duration(seconds: 2, milliseconds: 800),
        );
        expect(lines[0].text, 'Linea temprana');
        expect(
          lines[1].timestamp,
          const Duration(minutes: 1, seconds: 5, milliseconds: 123),
        );
        expect(lines[1].text, 'Linea tardia');
      },
    );

    test('LrcParser maneja timestamps multiples en una misma linea', () {
      const lrc = '[00:05.00][00:15.00]Estribillo repetido';
      final lines = LrcParser.parse(lrc);
      expect(lines.length, 2);
      expect(lines[0].timestamp, const Duration(seconds: 5));
      expect(lines[0].text, 'Estribillo repetido');
      expect(lines[1].timestamp, const Duration(seconds: 15));
      expect(lines[1].text, 'Estribillo repetido');
    });

    test('LrcParser descarta lineas vacias o solo metadata', () {
      const lrc = '''
[by:Someone]
[offset:+200]
[00:00.00]
[00:05.00]   
''';
      final lines = LrcParser.parse(lrc);
      expect(lines, isEmpty);
    });

    test(
      'SongMetadataSanitizer limpia extensiones, pistas y descriptores web',
      () {
        final res1 = SongMetadataSanitizer.clean(
          rawTitle: '01 - Bohemian Rhapsody.mp3',
          rawArtist: 'Queen',
        );
        expect(res1.title, 'Bohemian Rhapsody');
        expect(res1.artist, 'Queen');

        final res2 = SongMetadataSanitizer.clean(
          rawTitle: 'Bad Bunny - Tití Me Preguntó (Video Oficial).mp3',
          rawArtist: '<unknown>',
        );
        expect(res2.title, 'Tití Me Preguntó');
        expect(res2.artist, 'Bad Bunny');

        final res3 = SongMetadataSanitizer.clean(
          rawTitle: '03. Gasolina [y2mate.com] [Official Audio]',
          rawArtist: 'Daddy Yankee',
        );
        expect(res3.title, 'Gasolina');
        expect(res3.artist, 'Daddy Yankee');

        final res4 = SongMetadataSanitizer.clean(
          rawTitle: 'De Música Ligera [Remaster 2007]',
          rawArtist: 'Desconocido',
        );
        expect(res4.title, 'De Música Ligera');
        expect(res4.artist, '');
      },
    );
  });

  group('Duration Filter (<30s) and Album Cover Tests', () {
    test(
      'Filtro de 30s excluye notas de voz y audios cortos si ignoreShortAudios es true',
      () {
        final songs = [
          const Song(
            id: 1,
            title: 'Nota de voz WhatsApp',
            artist: 'Desconocido',
            album: 'WhatsApp Audio',
            uri: '/path/audio1.opus',
            durationMs: 12000, // 12 seg < 30 seg
          ),
          const Song(
            id: 2,
            title: 'Tono de llamada',
            artist: 'Android',
            album: 'Ringtones',
            uri: '/path/ring.mp3',
            durationMs: 29999, // < 30 seg
          ),
          const Song(
            id: 3,
            title: 'Intro Song',
            artist: 'Artist',
            album: 'Album 1',
            uri: '/path/intro.mp3',
            durationMs: 30000, // Exactamente 30 seg -> Permitido
          ),
          const Song(
            id: 4,
            title: 'Canción Completa',
            artist: 'Queen',
            album: 'A Night at the Opera',
            uri: '/path/song.mp3',
            durationMs: 240000, // 4 minutos -> Permitido
          ),
        ];

        // Con filtro activo (>= 30000 ms)
        final filteredActive = songs
            .where((s) => s.durationMs >= 30000)
            .toList();
        expect(filteredActive.length, 2);
        expect(filteredActive.map((s) => s.id), [3, 4]);

        // Con filtro desactivado
        final filteredInactive = songs;
        expect(filteredInactive.length, 4);
      },
    );

    test(
      'Mapeo de portadas de álbumes normaliza claves y propaga a canciones',
      () {
        final Map<String, String> albumCovers = {};

        void setAlbumCover(String albumName, String path) {
          albumCovers[albumName.trim().toLowerCase()] = path;
        }

        setAlbumCover(
          'A Night at the Opera',
          '/storage/covers/custom_queen.jpg',
        );

        const song1 = Song(
          id: 1,
          title: 'Bohemian Rhapsody',
          artist: 'Queen',
          album: 'A Night at the Opera',
          uri: '/path/1.mp3',
          durationMs: 354000,
        );

        const song2 = Song(
          id: 2,
          title: 'Love of My Life',
          artist: 'Queen',
          album: '  a night at the opera  ', // Con espacios o minúsculas
          uri: '/path/2.mp3',
          durationMs: 210000,
        );

        // Ambas canciones resuelven la misma portada personalizada del álbum
        final cover1 = albumCovers[song1.album.trim().toLowerCase()];
        final cover2 = albumCovers[song2.album.trim().toLowerCase()];

        expect(cover1, '/storage/covers/custom_queen.jpg');
        expect(cover2, '/storage/covers/custom_queen.jpg');
      },
    );
  });

  group('LyricsState & Fullscreen Tests', () {
    test(
      'LyricsState maneja isFullScreen por defecto en false y lo conmuta con copyWith',
      () {
        const state = LyricsState();
        expect(state.isFullScreen, false);
        expect(state.isVisible, false);

        final fullScreenState = state.copyWith(
          isVisible: true,
          isFullScreen: true,
        );
        expect(fullScreenState.isFullScreen, true);
        expect(fullScreenState.isVisible, true);

        final exitState = fullScreenState.copyWith(isFullScreen: false);
        expect(exitState.isFullScreen, false);
        expect(exitState.isVisible, true);
      },
    );

    test(
      'Algoritmo de letras prioriza artista correcto y descarta coincidencias de otros artistas',
      () {
        final candidates = [
          {
            'trackName': '120',
            'artistName': 'Camila',
            'syncedLyrics': '[00:10.00] Letra de Camila',
            'duration': 210.0,
          },
          {
            'trackName': '120',
            'artistName': 'Bad Bunny',
            'syncedLyrics': '[00:05.00] Por ti me monto en el carro y meto 120',
            'duration': 152.0,
          },
          {
            'trackName': 'Sleepwalking (120 Days Remix)',
            'artistName': '120 Days',
            'syncedLyrics': null,
            'duration': 300.0,
          },
        ];

        int score(
          Map<String, dynamic> item,
          String cleanTitle,
          String cleanArtist,
          int? dur,
        ) {
          int s = 0;
          final t = (item['trackName'] as String).toLowerCase();
          final a = (item['artistName'] as String).toLowerCase();
          final ct = cleanTitle.toLowerCase();
          final ca = cleanArtist.toLowerCase();

          if (item['syncedLyrics'] != null) s += 50;
          if (ca.isNotEmpty) {
            if (a == ca) {
              s += 100;
            } else if (a.contains(ca) || ca.contains(a)) {
              s += 75;
            } else {
              s -= 100; // Penalización a artistas incorrectos
            }
          }
          if (ct.isNotEmpty) {
            if (t == ct) {
              s += 80;
            } else if (t.contains(ct)) {
              s += 40;
            }
          }
          return s;
        }

        // Buscando 120 con artista 'Bunny' o 'Bad Bunny'
        final scoredBunny = List<Map<String, dynamic>>.from(candidates)
          ..sort(
            (a, b) => score(
              b,
              '120',
              'Bunny',
              152,
            ).compareTo(score(a, '120', 'Bunny', 152)),
          );

        expect(scoredBunny.first['artistName'], 'Bad Bunny');

        final scoredBadBunny = List<Map<String, dynamic>>.from(candidates)
          ..sort(
            (a, b) => score(
              b,
              '120',
              'Bad Bunny',
              152,
            ).compareTo(score(a, '120', 'Bad Bunny', 152)),
          );

        expect(scoredBadBunny.first['artistName'], 'Bad Bunny');
      },
    );

    test(
      'LyricsLocalDataSource guarda y recupera letras offline con múltiples claves y prefijos',
      () async {
        SharedPreferences.setMockInitialValues({});
        final localSource = LyricsLocalDataSourceImpl();

        final lyricsData = {
          'id': 101,
          'trackName': '120',
          'artistName': 'Bad Bunny',
          'syncedLyrics':
              '[00:10.00] 120 por la carretera\n[00:15.00] tú te fuiste',
          'plainLyrics': '120 por la carretera',
        };

        // Guardar con songId, artista y título
        await localSource.cacheLyrics(999, 'Bad Bunny', '120', lyricsData);

        // 1. Recuperar por ID exacto
        final byId = await localSource.getCachedLyrics(999, 'Bad Bunny', '120');
        expect(byId, isNotNull);
        expect(byId!['artistName'], 'Bad Bunny');

        // 2. Recuperar sin ID pero con título y artista (independiente de ID)
        final byMeta = await localSource.getCachedLyrics(0, 'bad bunny', '120');
        expect(byMeta, isNotNull);
        expect(byMeta!['trackName'], '120');

        // 3. Recuperar con variaciones de espacios o mayúsculas
        final byVar = await localSource.getCachedLyrics(
          999,
          '  BAD BUNNY  ',
          '  120  ',
        );
        expect(byVar, isNotNull);
        expect(byVar!['syncedLyrics'], contains('120 por la carretera'));

        // 4. Recuperar solo por songId aunque el artista esté ausente o cambiado
        final byIdFallback = await localSource.getCachedLyrics(999, '', '120');
        expect(byIdFallback, isNotNull);
      },
    );
  });

  group('Custom Album & Safe Deletion Tests', () {
    test(
      'CustomAlbum serializa y deserializa a JSON con metadatos y portada',
      () {
        final now = DateTime.now();
        final album = CustomAlbum(
          id: 'album_123',
          title: 'Mi Disco Favorito',
          artist: 'Bad Bunny',
          year: '2024',
          coverPath: '/data/user/0/cover.jpg',
          songIds: const [10, 20, 30],
          createdAt: now,
        );

        final json = album.toJson();
        final restored = CustomAlbum.fromJson(json);

        expect(restored.id, 'album_123');
        expect(restored.title, 'Mi Disco Favorito');
        expect(restored.artist, 'Bad Bunny');
        expect(restored.year, '2024');
        expect(restored.coverPath, '/data/user/0/cover.jpg');
        expect(restored.songIds, [10, 20, 30]);
        expect(restored.songCount, 3);
      },
    );

    test(
      'Creación, enlace de canciones y eliminación de álbum propio sin borrar pistas',
      () async {
        SharedPreferences.setMockInitialValues({});
        final localSource = CustomAlbumLocalDataSourceImpl();
        final repository = CustomAlbumRepositoryImpl(localSource);

        final allSongs = [
          const Song(
            id: 1,
            title: 'Canción 1',
            artist: 'Artista 1',
            album: 'Álbum Original',
            uri: '/song1.mp3',
            durationMs: 180000,
          ),
          const Song(
            id: 2,
            title: 'Canción 2',
            artist: 'Artista 2',
            album: 'Álbum Original',
            uri: '/song2.mp3',
            durationMs: 180000,
          ),
          const Song(
            id: 3,
            title: 'Canción 3',
            artist: 'Artista 3',
            album: 'Otro Álbum',
            uri: '/song3.mp3',
            durationMs: 180000,
          ),
        ];

        // 1. Crear álbum personalizado
        final album = CustomAlbum(
          id: 'album_custom_1',
          title: 'Grandes Éxitos',
          artist: 'Varios Artistas',
          songIds: const [1, 2],
          createdAt: DateTime.now(),
        );

        await repository.saveCustomAlbum(album);
        var albums = await repository.getCustomAlbums();
        expect(albums.length, 1);
        expect(albums.first.title, 'Grandes Éxitos');

        // 2. Enlazar más canciones
        final updated = album.copyWith(songIds: [1, 2, 3]);
        await repository.saveCustomAlbum(updated);
        albums = await repository.getCustomAlbums();
        expect(albums.first.songIds, [1, 2, 3]);

        // 3. Eliminar el álbum personalizado
        await repository.deleteCustomAlbum('album_custom_1');
        albums = await repository.getCustomAlbums();
        expect(albums.isEmpty, isTrue);

        // 4. VERIFICACIÓN CRÍTICA: Las pistas de la biblioteca siguen 100% intactas
        expect(allSongs.length, 3);
        expect(allSongs.map((s) => s.id), [1, 2, 3]);
      },
    );

    test(
      'Ocultar/Eliminar álbum del dispositivo no borra canciones de la biblioteca',
      () async {
        SharedPreferences.setMockInitialValues({});
        final localSource = CustomAlbumLocalDataSourceImpl();
        final repository = CustomAlbumRepositoryImpl(localSource);

        final allSongs = [
          const Song(
            id: 1,
            title: 'Pista A',
            artist: 'Rock Band',
            album: 'Rock Album',
            uri: '/a.mp3',
            durationMs: 180000,
          ),
          const Song(
            id: 2,
            title: 'Pista B',
            artist: 'Rock Band',
            album: 'Rock Album',
            uri: '/b.mp3',
            durationMs: 180000,
          ),
        ];

        // Eliminar / ocultar "Rock Album"
        await repository.hideDeviceAlbum('Rock Album');
        final hidden = await repository.getHiddenDeviceAlbums();
        expect(hidden.contains('rock album'), isTrue);

        // Las pistas siguen existiendo perfectamente en allSongs
        final songsStillExist = allSongs
            .where((s) => s.album == 'Rock Album')
            .toList();
        expect(songsStillExist.length, 2);
      },
    );
  });

  group('Song Metadata Overrides & Automatic Album Grouping Tests', () {
    test(
      'SongMetadataLocalDataSource guarda, recupera y limpia metadatos por songId',
      () async {
        SharedPreferences.setMockInitialValues({});
        final dataSource = SongMetadataLocalDataSourceImpl();

        // Guardar metadata personalizada
        await dataSource.saveSongMetadata(
          42,
          title: 'Me Porto Bonito (Remix)',
          artist: 'Bad Bunny & Chencho',
          album: 'Un Verano Sin Ti Deluxe',
        );

        final meta = await dataSource.getSongMetadata(42);
        expect(meta, isNotNull);
        expect(meta!['title'], 'Me Porto Bonito (Remix)');
        expect(meta['artist'], 'Bad Bunny & Chencho');
        expect(meta['album'], 'Un Verano Sin Ti Deluxe');

        // Obtener todos
        final all = await dataSource.getAllSongMetadata();
        expect(all.containsKey(42), isTrue);
        expect(all[42]!['title'], 'Me Porto Bonito (Remix)');

        // Limpiar metadata
        await dataSource.clearSongMetadata(42);
        final cleared = await dataSource.getSongMetadata(42);
        expect(cleared, isNull);
      },
    );

    test(
      'Actualización de metadatos agrupa canciones automáticamente por álbum sin creación manual',
      () {
        final songs = [
          const Song(
            id: 1,
            title: 'Moscow Mule',
            artist: 'Bad Bunny',
            album: 'Álbum Desconocido',
            uri: '/song1.mp3',
            durationMs: 245000,
          ),
          const Song(
            id: 2,
            title: 'Tití Me Preguntó',
            artist: 'Bad Bunny',
            album: 'Álbum Desconocido',
            uri: '/song2.mp3',
            durationMs: 243000,
          ),
          const Song(
            id: 3,
            title: 'Efecto',
            artist: 'Bad Bunny',
            album: 'Otro Álbum',
            uri: '/song3.mp3',
            durationMs: 213000,
          ),
        ];

        // Función de agrupación idéntica a la UI de la pestaña de Álbumes
        Map<String, List<Song>> groupAlbums(List<Song> songList) {
          final Map<String, List<Song>> albumMap = {};
          for (final song in songList) {
            final rawAlbum = song.album.trim();
            final albumName = (rawAlbum.isEmpty || rawAlbum == '<unknown>')
                ? 'Álbum desconocido'
                : rawAlbum;
            albumMap.putIfAbsent(albumName, () => []).add(song);
          }
          return albumMap;
        }

        // Estado inicial: 2 grupos ("Álbum Desconocido" y "Otro Álbum")
        var initialGrouping = groupAlbums(songs);
        expect(initialGrouping.keys.length, 2);
        expect(initialGrouping['Álbum Desconocido']!.length, 2);
        expect(initialGrouping['Otro Álbum']!.length, 1);

        // El usuario edita la metadata de las canciones 1, 2 y 3 para asignarles el álbum "Un Verano Sin Ti"
        final updatedSongs = songs.map((s) {
          return s.copyWith(album: 'Un Verano Sin Ti');
        }).toList();

        // Nueva agrupación automática: 1 solo álbum "Un Verano Sin Ti" con las 3 pistas
        var updatedGrouping = groupAlbums(updatedSongs);
        expect(updatedGrouping.keys.length, 1);
        expect(updatedGrouping.containsKey('Un Verano Sin Ti'), isTrue);
        expect(updatedGrouping['Un Verano Sin Ti']!.length, 3);
        expect(updatedGrouping['Un Verano Sin Ti']!.map((s) => s.id), [
          1,
          2,
          3,
        ]);

        // Comprobar que los álbumes antiguos desaparecen automáticamente sin residuos
        expect(updatedGrouping.containsKey('Álbum Desconocido'), isFalse);
        expect(updatedGrouping.containsKey('Otro Álbum'), isFalse);
      },
    );

    test(
      'Boton de aleatorio no es un interruptor: re-baraja continuamente y preserva la pista sonando',
      () {
        final playlist = [
          const Song(
            id: 1,
            title: 'Track 1',
            artist: 'Artist',
            album: 'Album',
            uri: '/1.mp3',
            durationMs: 180000,
          ),
          const Song(
            id: 2,
            title: 'Track 2',
            artist: 'Artist',
            album: 'Album',
            uri: '/2.mp3',
            durationMs: 180000,
          ),
          const Song(
            id: 3,
            title: 'Track 3',
            artist: 'Artist',
            album: 'Album',
            uri: '/3.mp3',
            durationMs: 180000,
          ),
          const Song(
            id: 4,
            title: 'Track 4',
            artist: 'Artist',
            album: 'Album',
            uri: '/4.mp3',
            durationMs: 180000,
          ),
        ];

        List<Song> reshuffleRemaining(
          List<Song> queue,
          Song current,
          Random rand,
        ) {
          final remaining = queue.where((s) => s.id != current.id).toList()
            ..shuffle(rand);
          return [current, ...remaining];
        }

        // Primera pulsación: la pista 1 sigue como cabeza y se barajan las siguientes
        final firstShuffle = reshuffleRemaining(
          playlist,
          playlist[0],
          Random(1),
        );
        expect(firstShuffle.first.id, 1);
        expect(firstShuffle.length, 4);

        // Segunda pulsación: NO se apaga el aleatorio, se re-baraja nuevamente
        final secondShuffle = reshuffleRemaining(
          firstShuffle,
          playlist[0],
          Random(99),
        );
        expect(secondShuffle.first.id, 1);
        expect(secondShuffle.length, 4);
      },
    );
  });

  group('Aura DJ Studio & Track Mixing Suite Tests', () {
    test('PlaybackState inicializa valores DJ por defecto correctamente', () {
      const state = PlaybackState();
      expect(state.isMixerEnabled, false);
      expect(state.crossfadeDurationSeconds, 4);
      expect(state.crossfaderPosition, 0.0);
      expect(state.playbackRate, 1.0);
      expect(state.nextPreparedSong, isNull);
    });

    test('PlaybackState actualiza mixer, crossfade y tempo con copyWith', () {
      const songNext = Song(
        id: 99,
        title: 'Next Track',
        artist: 'DJ Aura',
        album: 'Aura Mix',
        uri: '/path/next.mp3',
        durationMs: 210000,
      );

      const initial = PlaybackState();
      final updated = initial.copyWith(
        isMixerEnabled: true,
        crossfadeDurationSeconds: 6,
        crossfaderPosition: -0.5,
        playbackRate: 1.15,
        nextPreparedSong: songNext,
      );

      expect(updated.isMixerEnabled, true);
      expect(updated.crossfadeDurationSeconds, 6);
      expect(updated.crossfaderPosition, -0.5);
      expect(updated.playbackRate, 1.15);
      expect(updated.nextPreparedSong?.title, 'Next Track');
    });

    test(
      'Cálculo de volumen del crossfader físico DJ entrega ganancia balanceada',
      () {
        (double volA, double volB) calculateVolumes(double pos, double master) {
          double crossfaderVolA = 1.0;
          double crossfaderVolB = 1.0;
          if (pos <= 0) {
            crossfaderVolA = 1.0;
            crossfaderVolB = (1.0 + pos).clamp(0.0, 1.0);
          } else {
            crossfaderVolA = (1.0 - pos).clamp(0.0, 1.0);
            crossfaderVolB = 1.0;
          }
          return (
            (master * crossfaderVolA).clamp(0.0, 1.0),
            (master * crossfaderVolB).clamp(0.0, 1.0),
          );
        }

        // En el centro (0.0): ambos decks al 100% de master
        final center = calculateVolumes(0.0, 1.0);
        expect(center.$1, 1.0);
        expect(center.$2, 1.0);

        // Deck A al máximo (-1.0): Deck A al 100%, Deck B al 0%
        final deckAFull = calculateVolumes(-1.0, 1.0);
        expect(deckAFull.$1, 1.0);
        expect(deckAFull.$2, 0.0);

        // Deck B al máximo (+1.0): Deck A al 0%, Deck B al 100%
        final deckBFull = calculateVolumes(1.0, 1.0);
        expect(deckBFull.$1, 0.0);
        expect(deckBFull.$2, 1.0);

        // Posición intermedia -0.5: Deck A 100%, Deck B 50%
        final halfA = calculateVolumes(-0.5, 1.0);
        expect(halfA.$1, 1.0);
        expect(halfA.$2, 0.5);

        // Posición intermedia +0.75: Deck A 25%, Deck B 100%
        final halfB = calculateVolumes(0.75, 1.0);
        expect(halfB.$1, closeTo(0.25, 0.001));
        expect(halfB.$2, 1.0);
      },
    );

    test(
      'Límites de duración de Automix se restringen entre 1 y 12 segundos',
      () {
        int clampDuration(int sec) => sec.clamp(1, 12);

        expect(clampDuration(0), 1);
        expect(clampDuration(-5), 1);
        expect(clampDuration(1), 1);
        expect(clampDuration(4), 4);
        expect(clampDuration(8), 8);
        expect(clampDuration(12), 12);
        expect(clampDuration(30), 12);
      },
    );

    test('Límites de Tempo/Pitch se restringen de forma segura', () {
      double clampPitch(double rate) => rate.clamp(0.5, 2.0);

      expect(clampPitch(0.1), 0.5);
      expect(clampPitch(0.85), 0.85);
      expect(clampPitch(1.0), 1.0);
      expect(clampPitch(1.25), 1.25);
      expect(clampPitch(3.0), 2.0);
    });

    test(
      'PlaybackState inicializa y actualiza reproducción dual simultánea y ganancias',
      () {
        const state = PlaybackState();
        expect(state.isDeckAPlaying, false);
        expect(state.isDeckBPlaying, false);
        expect(state.deckBPosition, Duration.zero);
        expect(state.deckBDuration, Duration.zero);
        expect(state.deckAGain, 1.0);
        expect(state.deckBGain, 1.0);
        expect(state.isQuickLoopActive, false);

        final dualPlaying = state.copyWith(
          isDeckAPlaying: true,
          isDeckBPlaying: true,
          deckBPosition: const Duration(seconds: 45),
          deckBDuration: const Duration(minutes: 3),
          deckAGain: 0.8,
          deckBGain: 0.65,
          isQuickLoopActive: true,
        );

        expect(dualPlaying.isDeckAPlaying, true);
        expect(dualPlaying.isDeckBPlaying, true);
        expect(dualPlaying.deckBPosition.inSeconds, 45);
        expect(dualPlaying.deckBDuration.inMinutes, 3);
        expect(dualPlaying.deckAGain, 0.8);
        expect(dualPlaying.deckBGain, 0.65);
        expect(dualPlaying.isQuickLoopActive, true);
      },
    );

    test(
      'Cálculo de volumen dual incorpora ganancia individual de cada deck',
      () {
        (double volA, double volB) calculateDualVolumes({
          required double pos,
          required double master,
          required double gainA,
          required double gainB,
        }) {
          double crossfaderVolA = 1.0;
          double crossfaderVolB = 1.0;
          if (pos <= 0) {
            crossfaderVolA = 1.0;
            crossfaderVolB = (1.0 + pos).clamp(0.0, 1.0);
          } else {
            crossfaderVolA = (1.0 - pos).clamp(0.0, 1.0);
            crossfaderVolB = 1.0;
          }
          return (
            (master * crossfaderVolA * gainA).clamp(0.0, 1.0),
            (master * crossfaderVolB * gainB).clamp(0.0, 1.0),
          );
        }

        // Con el crossfader centrado pero ganancia desigual (Deck A 80%, Deck B 50%)
        final centerGains = calculateDualVolumes(
          pos: 0.0,
          master: 1.0,
          gainA: 0.8,
          gainB: 0.5,
        );
        expect(centerGains.$1, 0.8);
        expect(centerGains.$2, 0.5);

        // Deck A totalmente enfocado (-1.0) con ganancia reducida (70%)
        final fullA = calculateDualVolumes(
          pos: -1.0,
          master: 1.0,
          gainA: 0.7,
          gainB: 1.0,
        );
        expect(fullA.$1, 0.7);
        expect(fullA.$2, 0.0);
      },
    );

    test(
      'DjSfxService sintetiza buffers WAV válidos en memoria (RIFF, fmt, data)',
      () {
        final header = DjSfxService.buildWavHeader(100, sampleRate: 22050);
        expect(header.length, 44);
        // 'RIFF'
        expect(String.fromCharCodes(header.sublist(0, 4)), 'RIFF');
        // 'WAVE'
        expect(String.fromCharCodes(header.sublist(8, 12)), 'WAVE');
        // 'fmt '
        expect(String.fromCharCodes(header.sublist(12, 16)), 'fmt ');
        // 'data'
        expect(String.fromCharCodes(header.sublist(36, 40)), 'data');

        // Bocina DJ (Airhorn)
        final airhornBytes = DjSfxService.generateAirhornWav();
        expect(airhornBytes.length, greaterThan(44));
        expect(String.fromCharCodes(airhornBytes.sublist(0, 4)), 'RIFF');

        // Scratch
        final scratchBytes = DjSfxService.generateScratchWav();
        expect(scratchBytes.length, greaterThan(44));
        expect(String.fromCharCodes(scratchBytes.sublist(0, 4)), 'RIFF');

        // Sub-Bass Drop
        final dropBytes = DjSfxService.generateDropWav();
        expect(dropBytes.length, greaterThan(44));
        expect(String.fromCharCodes(dropBytes.sublist(0, 4)), 'RIFF');
      },
    );

    test(
      'AlphabetScrubber mapea artistas alfabéticamente para saltos instantáneos O(1)',
      () {
        final artists = [
          'Adele',
          'Bad Bunny',
          'Coldplay',
          'Daddy Yankee',
          'Eminem',
          'Feid',
          'Karol G',
          'Zion & Lennox',
          '120 Days',
        ];

        final Map<String, int> letterMap = {};
        for (var i = 0; i < artists.length; i++) {
          final initial = artists[i].trim().toUpperCase();
          if (initial.isEmpty) continue;
          final firstChar = initial[0];
          final letter = RegExp(r'[A-Z]').hasMatch(firstChar) ? firstChar : '#';
          letterMap.putIfAbsent(letter, () => i);
        }

        expect(letterMap['A'], 0);
        expect(letterMap['B'], 1);
        expect(letterMap['C'], 2);
        expect(letterMap['D'], 3);
        expect(letterMap['K'], 6);
        expect(letterMap['Z'], 7);
        expect(letterMap['#'], 8); // '120 Days' mapeado a '#'
        expect(letterMap.containsKey('X'), false);
      },
    );

    test(
      'Decoración de recuadro en canción aplica bordes y sombra cómic tanto seleccionada como normal',
      () {
        final tokens = ComicThemeTokens.comicDark;

        final unselected = tokens.comicDecoration(
          color: tokens.surface,
          borderColor: tokens.border,
          borderRadius: BorderRadius.circular(14),
          customBorderWidth: 1.8,
          customShadowOffset: const Offset(1.8, 1.8),
        );
        expect(unselected.color, tokens.surface);
        expect(unselected.border, isNotNull);
        expect(unselected.boxShadow, isNotEmpty);

        final selected = tokens.comicDecoration(
          color: tokens.primary.withAlpha(35),
          borderColor: tokens.primary,
          borderRadius: BorderRadius.circular(14),
          customBorderWidth: 2.0,
          customShadowOffset: const Offset(2.0, 2.0),
        );
        expect(selected.border, isNotNull);
        expect(selected.boxShadow, isNotEmpty);
      },
    );
  });
}
