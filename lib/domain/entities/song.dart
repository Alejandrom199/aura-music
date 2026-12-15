import 'package:equatable/equatable.dart';

/// De dónde sale el audio de una pista.
enum SongSource {
  /// Archivo en el almacenamiento del dispositivo (MediaStore).
  local,

  /// Video de YouTube. Suena en el reproductor oficial (IFrame), que debe
  /// estar visible mientras reproduce.
  youtube,
}

/// Entidad de Dominio que representa una pista de audio.
/// Es completamente agnóstica de librerías de UI o del MediaStore de Android.
///
/// [id] es el ID de MediaStore para pistas locales (siempre positivo).
/// Las pistas de YouTube usan un ID negativo derivado de [youtubeId] para no
/// chocar con las locales en mapas indexados por ID (repeticiones, metadatos).
class Song extends Equatable {
  final int id;
  final String title;
  final String artist;
  final String album;
  final String uri;
  final String? data;
  final int durationMs;
  final int? albumId;
  final int? sizeBytes;
  final String? displayName;
  final SongSource source;
  final String? youtubeId;

  /// Portada remota (miniatura de YouTube). Las locales usan [albumId].
  final String? artworkUrl;

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.uri,
    this.data,
    required this.durationMs,
    this.albumId,
    this.sizeBytes,
    this.displayName,
    this.source = SongSource.local,
    this.youtubeId,
    this.artworkUrl,
  });

  bool get isYoutube => source == SongSource.youtube;

  Duration get duration => Duration(milliseconds: durationMs);

  Song copyWith({
    int? id,
    String? title,
    String? artist,
    String? album,
    String? uri,
    String? data,
    int? durationMs,
    int? albumId,
    int? sizeBytes,
    String? displayName,
    SongSource? source,
    String? youtubeId,
    String? artworkUrl,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      uri: uri ?? this.uri,
      data: data ?? this.data,
      durationMs: durationMs ?? this.durationMs,
      albumId: albumId ?? this.albumId,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      displayName: displayName ?? this.displayName,
      source: source ?? this.source,
      youtubeId: youtubeId ?? this.youtubeId,
      artworkUrl: artworkUrl ?? this.artworkUrl,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    artist,
    album,
    uri,
    data,
    durationMs,
    albumId,
    sizeBytes,
    displayName,
    source,
    youtubeId,
    artworkUrl,
  ];
}
