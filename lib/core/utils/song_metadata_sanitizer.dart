/// Limpiador y normalizador de metadatos de canciones locales.
/// Elimina extensiones de archivo, números de pista, etiquetas de YouTube/descarga,
/// y separa artista de título cuando los archivos MP3 vienen mal etiquetados.
class CleanSongInfo {
  final String title;
  final String artist;

  const CleanSongInfo({required this.title, required this.artist});
}

class SongMetadataSanitizer {
  static CleanSongInfo clean({
    required String rawTitle,
    required String rawArtist,
  }) {
    String title = rawTitle;
    String artist = rawArtist;

    // 1. Quitar extensiones de archivo de audio
    title = title.replaceAll(
      RegExp(r'\.(mp3|m4a|flac|wav|aac|ogg|opus|wma)$', caseSensitive: false),
      '',
    );

    // 2. Quitar prefijos numéricos o de pistas ("track 01 - ", "01 - ", "01. ", "1. ", "01_")
    title = title.replaceAll(
      RegExp(r'^(?:track\s*[\d_]+|[\d]+)\s*[\.\-_]\s*', caseSensitive: false),
      '',
    );
    artist = artist.replaceAll(
      RegExp(r'^(?:track\s*[\d_]+|[\d]+)\s*[\.\-_]\s*', caseSensitive: false),
      '',
    );

    // 3. Quitar marcas de descargadores web ([y2mate.com], [SPOTIFY], [MP3], etc.)
    title = title.replaceAll(
      RegExp(
        r'\[.*?(?:y2mate|spotify|mp3|youtube|descargado|320kbps|rip).*?\]',
        caseSensitive: false,
      ),
      '',
    );

    // 4. Si el artista es desconocido o vacío y el título contiene " - ", separar
    final isArtistUnknown =
        artist.trim().isEmpty ||
        artist.toLowerCase().contains('unknown') ||
        artist.toLowerCase().contains('desconocido') ||
        artist.toLowerCase().contains('<unknown>') ||
        artist.toLowerCase().contains('artista desconocido');

    if (title.contains(' - ')) {
      final parts = title.split(' - ');
      if (isArtistUnknown && parts.length >= 2) {
        artist = parts[0].trim();
        title = parts.sublist(1).join(' - ').trim();
      } else if (artist.isNotEmpty &&
          title.toLowerCase().startsWith('${artist.toLowerCase()} - ')) {
        title = title.substring(artist.length + 3).trim();
      }
    } else if (isArtistUnknown) {
      artist = '';
    }

    // 5. Quitar descriptores de video/audio oficiales entre paréntesis o corchetes
    final descriptors = [
      RegExp(
        r'\(.*?(?:official|oficial|video|audio|lyrics|letra|remaster|live|en vivo|versi[oó]n|explicit|clean|visualizer|hd|4k|1080p).*?\)',
        caseSensitive: false,
      ),
      RegExp(
        r'\[.*?(?:official|oficial|video|audio|lyrics|letra|remaster|live|en vivo|versi[oó]n|explicit|clean|visualizer|hd|4k|1080p).*?\]',
        caseSensitive: false,
      ),
    ];
    for (final reg in descriptors) {
      title = title.replaceAll(reg, '');
    }

    // 6. Limpieza de caracteres y signos residuales
    title = title.replaceAll(RegExp(r'^[\s\-_./]+|[\s\-_./]+$'), '').trim();
    artist = artist.replaceAll(RegExp(r'^[\s\-_./]+|[\s\-_./]+$'), '').trim();

    if (artist.toLowerCase().contains('unknown') ||
        artist.toLowerCase().contains('desconocido') ||
        artist.toLowerCase().contains('<unknown>')) {
      artist = '';
    }

    return CleanSongInfo(
      title: title.isNotEmpty ? title : rawTitle.trim(),
      artist: artist,
    );
  }
}
