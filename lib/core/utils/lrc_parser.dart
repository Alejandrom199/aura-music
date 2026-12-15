import '../../domain/entities/lyric_line.dart';

/// Utilidad para analizar y convertir cadenas de texto en formato LRC a objetos `LyricLine`.
class LrcParser {
  // Coincide con marcas como [01:23.45] o [01:23.456]
  static final RegExp _timestampRegex = RegExp(
    r'\[(\d{1,2}):(\d{2})(?:\.(\d{2,3}))?\]',
  );

  /// Parsea una cadena LRC completa y devuelve una lista ordenada de versos sincronizados.
  static List<LyricLine> parse(String lrcContent) {
    final lines = <LyricLine>[];
    if (lrcContent.trim().isEmpty) return lines;

    final rawLines = lrcContent.split(RegExp(r'\r?\n'));

    for (final rawLine in rawLines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;

      // Ignorar cabeceras de metadatos como [ti:...], [ar:...], [al:...]
      if (RegExp(r'^\[[a-zA-Z]+:').hasMatch(trimmed)) continue;

      // Encontrar todas las marcas de tiempo en la línea (soporta múltiples [mm:ss.xx][mm:ss.xx])
      final matches = _timestampRegex.allMatches(trimmed).toList();
      if (matches.isEmpty) continue;

      // El texto es lo que queda después de la última marca de tiempo
      final lastMatch = matches.last;
      final text = trimmed.substring(lastMatch.end).trim();
      if (text.isEmpty) continue;
      for (final match in matches) {
        final minutes = int.parse(match.group(1)!);
        final seconds = int.parse(match.group(2)!);
        final msGroup = match.group(3);

        int milliseconds = 0;
        if (msGroup != null) {
          if (msGroup.length == 2) {
            milliseconds = int.parse(msGroup) * 10;
          } else if (msGroup.length == 3) {
            milliseconds = int.parse(msGroup);
          } else {
            milliseconds = int.parse(msGroup.padRight(3, '0').substring(0, 3));
          }
        }

        final duration = Duration(
          minutes: minutes,
          seconds: seconds,
          milliseconds: milliseconds,
        );

        lines.add(LyricLine(timestamp: duration, text: text));
      }
    }

    // Ordenar cronológicamente
    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }
}
