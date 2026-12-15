import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/errors/failures.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/youtube_channel.dart';
import '../../domain/entities/youtube_playlist.dart';

/// Búsqueda en YouTube: canciones (con páginas), playlists y relacionados.
///
/// Solo busca: la reproducción va por el reproductor oficial
/// (`YoutubeVideoPlayer`), porque YouTube bloquea la descarga directa del
/// audio de la mayoría de videos musicales.
abstract class YoutubeRemoteDataSource {
  /// Busca videos y los devuelve como [Song] de origen YouTube.
  /// Lanza [YoutubeFailure] si YouTube no responde.
  Future<List<Song>> search(String query);

  /// Página siguiente de la última [search]; vacía si no hay más.
  Future<List<Song>> searchMore();

  Future<List<YoutubePlaylist>> searchPlaylists(String query);
  Future<YoutubePlaylist> playlist(String playlistId);
  Future<List<Song>> playlistSongs(String playlistId, {int limit = 100});
  Future<List<Song>> related(String videoId);

  Future<List<YoutubeChannel>> searchChannels(String query);
  Future<YoutubeChannel> channel(String channelId);
  Future<List<Song>> channelSongs(String channelId);
  Future<List<Song>> channelSongsMore();

  void dispose();
}

class YoutubeRemoteDataSourceImpl implements YoutubeRemoteDataSource {
  final YoutubeExplode _client;

  /// Cursor de la última búsqueda, para pedir la página siguiente.
  VideoSearchList? _lastSearch;

  /// Cursor de los videos del último canal abierto.
  ChannelUploadsList? _lastUploads;
  String _lastQuery = '';

  YoutubeRemoteDataSourceImpl({YoutubeExplode? client})
    : _client = client ?? YoutubeExplode();

  @override
  Future<List<Song>> search(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return const [];

    try {
      final results = await _client.search.search(trimmedQuery);
      _lastSearch = results;
      _lastQuery = trimmedQuery;
      return _toSongs(results);
    } catch (e) {
      throw YoutubeFailure(message: 'Búsqueda "$trimmedQuery" falló: $e');
    }
  }

  @override
  Future<List<Song>> searchMore() async {
    final current = _lastSearch;
    if (current == null) return const [];
    try {
      final next = await current.nextPage();
      _lastSearch = next;
      return next == null ? const [] : _toSongs(next);
    } catch (e) {
      throw YoutubeFailure(
        message: 'Más resultados de "$_lastQuery" falló: $e',
      );
    }
  }

  @override
  Future<List<YoutubePlaylist>> searchPlaylists(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return const [];
    try {
      final results = await _client.search.searchContent(
        trimmedQuery,
        filter: TypeFilters.playlist,
      );
      return results
          .whereType<SearchPlaylist>()
          .map(
            (p) => YoutubePlaylist(
              id: p.id.value,
              title: p.title,
              videoCount: p.videoCount,
              thumbnailUrl: p.thumbnails.isEmpty
                  ? null
                  : p.thumbnails.last.url.toString(),
            ),
          )
          .toList();
    } catch (e) {
      throw YoutubeFailure(
        message: 'Búsqueda de playlists "$trimmedQuery" falló: $e',
      );
    }
  }

  @override
  Future<YoutubePlaylist> playlist(String playlistId) async {
    try {
      final result = await _client.playlists.getWithCover(playlistId);
      final playlist = result.playlist;
      return YoutubePlaylist(
        id: playlist.id.value,
        title: playlist.title,
        videoCount: playlist.videoCount ?? 0,
        // La portada original; si no hay, la del primer video.
        thumbnailUrl: result.coverUrl ?? playlist.thumbnails.highResUrl,
      );
    } catch (e) {
      throw YoutubeFailure(message: 'Playlist $playlistId no se pudo leer: $e');
    }
  }

  @override
  Future<List<Song>> playlistSongs(String playlistId, {int limit = 100}) async {
    try {
      final videos = await _client.playlists
          .getVideos(playlistId)
          .take(limit)
          .toList();
      return _toSongs(videos);
    } catch (e) {
      throw YoutubeFailure(message: 'Playlist $playlistId no se pudo leer: $e');
    }
  }

  @override
  Future<List<Song>> related(String videoId) async {
    try {
      final video = await _client.videos.get(videoId);
      final related = await _client.videos.getRelatedVideos(video);
      return related == null ? const [] : _toSongs(related);
    } catch (e) {
      throw YoutubeFailure(message: 'Relacionados de $videoId falló: $e');
    }
  }

  @override
  Future<List<YoutubeChannel>> searchChannels(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return const [];
    try {
      final results = await _client.search.searchContent(
        trimmedQuery,
        filter: TypeFilters.channel,
      );
      return results
          .whereType<SearchChannel>()
          .map(
            (c) => YoutubeChannel(
              id: c.id.value,
              name: c.name,
              avatarUrl: YoutubeChannel.normalizeImageUrl(
                c.thumbnails.isEmpty ? null : c.thumbnails.last.url.toString(),
              ),
            ),
          )
          .toList();
    } catch (e) {
      throw YoutubeFailure(
        message: 'Búsqueda de canales "$trimmedQuery" falló: $e',
      );
    }
  }

  @override
  Future<YoutubeChannel> channel(String channelId) async {
    try {
      final channel = await _client.channels.get(channelId);
      return YoutubeChannel(
        id: channel.id.value,
        name: channel.title,
        avatarUrl: YoutubeChannel.normalizeImageUrl(channel.logoUrl),
      );
    } catch (e) {
      throw YoutubeFailure(message: 'Canal $channelId no se pudo leer: $e');
    }
  }

  @override
  Future<List<Song>> channelSongs(String channelId) async {
    try {
      final uploads = await _client.channels.getUploadsFromPage(channelId);
      _lastUploads = uploads;
      return _toSongs(uploads);
    } catch (e) {
      throw YoutubeFailure(message: 'Videos del canal $channelId falló: $e');
    }
  }

  @override
  Future<List<Song>> channelSongsMore() async {
    final current = _lastUploads;
    if (current == null) return const [];
    try {
      final next = await current.nextPage();
      _lastUploads = next;
      return next == null ? const [] : _toSongs(next);
    } catch (e) {
      throw YoutubeFailure(message: 'Más videos del canal falló: $e');
    }
  }

  // Los directos no tienen duración ni fin: no sirven como canción.
  static List<Song> _toSongs(Iterable<Video> videos) => videos
      // Duración 0: directos o estrenos de un canal, tampoco sirven.
      .where((video) => !video.isLive && video.duration != Duration.zero)
      .map(YoutubeSongMapper.fromVideo)
      .toList();

  @override
  void dispose() => _client.close();
}

/// Traduce videos de YouTube a la entidad [Song].
class YoutubeSongMapper {
  YoutubeSongMapper._();

  static Song fromVideo(Video video) {
    final videoId = video.id.value;
    return Song(
      id: idFor(videoId),
      title: video.title,
      artist: video.author,
      album: 'YouTube',
      uri: 'https://www.youtube.com/watch?v=$videoId',
      durationMs: video.duration?.inMilliseconds ?? 0,
      source: SongSource.youtube,
      youtubeId: videoId,
      artworkUrl: video.thumbnails.highResUrl,
    );
  }

  /// ID estable y siempre negativo, para no chocar con los IDs de
  /// MediaStore (positivos). Usa FNV-1a porque `String.hashCode` no
  /// garantiza el mismo valor entre ejecuciones y el ID se guarda en
  /// playlists y preferencias.
  static int idFor(String videoId) {
    const fnvOffsetBasis = 0x811c9dc5;
    const fnvPrime = 0x01000193;
    var hash = fnvOffsetBasis;
    for (final codeUnit in videoId.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * fnvPrime) & 0xffffffff;
    }
    return -(hash & 0x7fffffff) - 1;
  }
}
