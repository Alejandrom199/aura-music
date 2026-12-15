import '../entities/lyric_line.dart';
import '../entities/song.dart';

abstract class LyricsRepository {
  Future<SongLyrics?> getLyrics(Song song, {bool forceRefresh = false});
}
