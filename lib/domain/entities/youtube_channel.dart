import 'package:equatable/equatable.dart';

/// Un canal de YouTube (artista, sello, etc.).
class YoutubeChannel extends Equatable {
  final String id;
  final String name;
  final String? avatarUrl;

  const YoutubeChannel({
    required this.id,
    required this.name,
    required this.avatarUrl,
  });

  /// YouTube a veces manda las fotos como "//yt3..." o "https:https://...".
  static String? normalizeImageUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    var fixed = url;
    while (fixed.startsWith('https:https:')) {
      fixed = fixed.substring('https:'.length);
    }
    if (fixed.startsWith('//')) fixed = 'https:$fixed';
    return fixed;
  }

  @override
  List<Object?> get props => [id, name, avatarUrl];
}
