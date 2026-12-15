import '../entities/song.dart';
import '../entities/youtube_channel.dart';
import '../entities/youtube_playlist.dart';

/// Búsqueda en YouTube. Los errores llegan como `YoutubeFailure` (sin red o
/// YouTube cambió su formato).
abstract class YoutubeRepository {
  /// Primera página de canciones para [query].
  Future<List<Song>> search(String query);

  /// Página siguiente de la última búsqueda; vacía si no hay más.
  Future<List<Song>> searchMore();

  Future<List<YoutubePlaylist>> searchPlaylists(String query);

  /// Datos de una playlist por id (p. ej. de un link pegado).
  Future<YoutubePlaylist> playlist(String playlistId);

  /// Canciones de la playlist, como máximo [limit].
  Future<List<Song>> playlistSongs(String playlistId, {int limit});

  Future<List<YoutubeChannel>> searchChannels(String query);

  /// Datos del canal (nombre y foto en buena calidad).
  Future<YoutubeChannel> channel(String channelId);

  /// Videos del canal, del más nuevo al más viejo (primera página).
  Future<List<Song>> channelSongs(String channelId);

  /// Página siguiente de la última [channelSongs]; vacía si no hay más.
  Future<List<Song>> channelSongsMore();

  /// Canciones relacionadas con [videoId], para las recomendaciones.
  Future<List<Song>> related(String videoId);
}
