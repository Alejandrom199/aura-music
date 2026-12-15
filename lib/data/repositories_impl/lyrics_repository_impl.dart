import '../../core/utils/lrc_parser.dart';
import '../../core/utils/song_metadata_sanitizer.dart';
import '../../domain/entities/lyric_line.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/lyrics_repository.dart';
import '../datasources/lyrics_local_datasource.dart';
import '../datasources/lyrics_remote_datasource.dart';

class LyricsRepositoryImpl implements LyricsRepository {
  final LyricsLocalDataSource _localDataSource;
  final LyricsRemoteDataSource _remoteDataSource;

  LyricsRepositoryImpl(this._localDataSource, this._remoteDataSource);

  @override
  Future<SongLyrics?> getLyrics(Song song, {bool forceRefresh = false}) async {
    final clean = SongMetadataSanitizer.clean(
      rawTitle: song.title,
      rawArtist: song.artist,
    );
    final targetArtist = clean.artist.trim().toLowerCase();
    final effectiveTitle = clean.title.isNotEmpty ? clean.title : song.title;
    final effectiveArtist = clean.artist.isNotEmpty
        ? clean.artist
        : song.artist;

    // 1. Intentar cargar desde caché local permanente (offline-first)
    Map<String, dynamic>? cached;
    if (!forceRefresh) {
      cached = await _localDataSource.getCachedLyrics(
        song.id,
        effectiveArtist,
        effectiveTitle,
      );
      if (cached != null) {
        final cachedArtist =
            (cached['artistName'] as String?)?.trim().toLowerCase() ?? '';
        final isMismatch =
            targetArtist.isNotEmpty &&
            cachedArtist.isNotEmpty &&
            !cachedArtist.contains(targetArtist) &&
            !targetArtist.contains(cachedArtist);

        if (!isMismatch) {
          final lyrics = _mapToSongLyrics(song, cached);
          if (lyrics != null) return lyrics;
        }
      }
    }

    // 2. Consultar LRCLIB si no estaba en caché o si se forzó actualización
    try {
      final remoteData = await _remoteDataSource.fetchLyrics(
        title: effectiveTitle,
        artist: effectiveArtist,
        durationSec: song.durationMs > 0 ? song.durationMs ~/ 1000 : null,
      );

      if (remoteData != null) {
        // Guardar en almacenamiento permanente del teléfono
        await _localDataSource.cacheLyrics(
          song.id,
          effectiveArtist,
          effectiveTitle,
          remoteData,
        );
        return _mapToSongLyrics(song, remoteData);
      }
    } catch (_) {
      // Dispositivo offline o sin conexión a internet
    }

    // 3. Fallback de contingencia: si no hay internet pero existía una versión en caché, usarla
    if (cached != null) {
      final lyrics = _mapToSongLyrics(song, cached);
      if (lyrics != null) return lyrics;
    }

    return null;
  }

  SongLyrics? _mapToSongLyrics(Song song, Map<String, dynamic> data) {
    final synced = data['syncedLyrics'] as String?;
    final plain = data['plainLyrics'] as String?;

    if (synced != null && synced.trim().isNotEmpty) {
      final parsedLines = LrcParser.parse(synced);
      if (parsedLines.isNotEmpty) {
        return SongLyrics(
          songTitle: song.title,
          artist: song.artist,
          lines: parsedLines,
          isSynced: true,
          rawLrc: synced,
          plainLyrics: plain,
        );
      }
    }

    if (plain != null && plain.trim().isNotEmpty) {
      return SongLyrics(
        songTitle: song.title,
        artist: song.artist,
        lines: const [],
        isSynced: false,
        plainLyrics: plain,
      );
    }

    return null;
  }
}
