import 'package:equatable/equatable.dart';

/// Una playlist de YouTube encontrada en la búsqueda.
class YoutubePlaylist extends Equatable {
  final String id;
  final String title;

  /// Lo que informa YouTube; puede incluir videos que ya no están.
  final int videoCount;
  final String? thumbnailUrl;

  const YoutubePlaylist({
    required this.id,
    required this.title,
    required this.videoCount,
    required this.thumbnailUrl,
  });

  /// Portada subida por el dueño de la playlist (cuadrada), no la miniatura
  /// de un video.
  static bool isCustomCover(String? url) =>
      url != null && url.contains('/pl_c/');

  static final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_-]{10,}$');

  /// Id de la playlist si [text] es un link de YouTube con `list=`
  /// (youtube.com/playlist?list=..., watch?v=...&list=..., music.youtube.com).
  /// Null si no lo es.
  static String? idFromLink(String text) {
    final trimmed = text.trim();
    if (!trimmed.contains('list=')) return null;
    final uri = Uri.tryParse(
      trimmed.startsWith('http') ? trimmed : 'https://$trimmed',
    );
    if (uri == null || !uri.host.contains('youtu')) return null;
    final id = uri.queryParameters['list'];
    if (id == null || !_idPattern.hasMatch(id)) return null;
    return id;
  }

  @override
  List<Object?> get props => [id, title, videoCount, thumbnailUrl];
}
