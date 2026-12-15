import 'package:on_audio_query/on_audio_query.dart' as query;
import '../../core/constants/app_constants.dart';
import '../../core/utils/song_metadata_sanitizer.dart';
import '../../domain/entities/song.dart';

class LocalSongModel extends Song {
  const LocalSongModel({
    required super.id,
    required super.title,
    required super.artist,
    required super.album,
    required super.uri,
    super.data,
    required super.durationMs,
    super.albumId,
    super.sizeBytes,
    super.displayName,
    super.source,
    super.youtubeId,
    super.artworkUrl,
  });

  /// Copia cualquier [Song] (local o de YouTube) para poder serializarla.
  factory LocalSongModel.fromEntity(Song song) {
    return LocalSongModel(
      id: song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      uri: song.uri,
      data: song.data,
      durationMs: song.durationMs,
      albumId: song.albumId,
      sizeBytes: song.sizeBytes,
      displayName: song.displayName,
      source: song.source,
      youtubeId: song.youtubeId,
      artworkUrl: song.artworkUrl,
    );
  }

  factory LocalSongModel.fromAudioQuery(query.SongModel raw) {
    final contentUri = (raw.uri != null && raw.uri!.isNotEmpty) ? raw.uri! : '';

    final rawArtist =
        (raw.artist != null &&
            raw.artist!.isNotEmpty &&
            raw.artist != '<unknown>')
        ? raw.artist!
        : '';
    final rawTitle = raw.title.isNotEmpty ? raw.title : (raw.displayName);

    final cleanInfo = SongMetadataSanitizer.clean(
      rawTitle: rawTitle,
      rawArtist: rawArtist,
    );

    final resolvedTitle = cleanInfo.title.isNotEmpty
        ? cleanInfo.title
        : (raw.title.isNotEmpty ? raw.title : AppConstants.unknownTitle);
    final resolvedArtist = cleanInfo.artist.isNotEmpty
        ? cleanInfo.artist
        : (rawArtist.isNotEmpty ? rawArtist : AppConstants.unknownArtist);

    return LocalSongModel(
      id: raw.id,
      title: resolvedTitle,
      artist: resolvedArtist,
      album:
          (raw.album != null &&
              raw.album!.isNotEmpty &&
              raw.album != '<unknown>')
          ? raw.album!
          : AppConstants.unknownAlbum,
      uri: contentUri.isNotEmpty ? contentUri : raw.data,
      data: raw.data.isNotEmpty ? raw.data : null,
      durationMs: raw.duration ?? 0,
      albumId: raw.albumId,
      sizeBytes: raw.size,
      displayName: raw.displayName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'album': album,
      'uri': uri,
      'data': data,
      'durationMs': durationMs,
      'albumId': albumId,
      'sizeBytes': sizeBytes,
      'displayName': displayName,
      'source': source.name,
      'youtubeId': youtubeId,
      'artworkUrl': artworkUrl,
    };
  }

  factory LocalSongModel.fromJson(Map<String, dynamic> json) {
    return LocalSongModel(
      id: json['id'] as int,
      title: json['title'] as String,
      artist: json['artist'] as String,
      album: json['album'] as String,
      uri: json['uri'] as String,
      data: json['data'] as String?,
      durationMs: json['durationMs'] as int? ?? 0,
      albumId: json['albumId'] as int?,
      sizeBytes: json['sizeBytes'] as int?,
      displayName: json['displayName'] as String?,
      // Las playlists guardadas antes de existir YouTube no traen 'source'.
      source: SongSource.values.asNameMap()[json['source']] ?? SongSource.local,
      youtubeId: json['youtubeId'] as String?,
      artworkUrl: json['artworkUrl'] as String?,
    );
  }
}
