import 'package:equatable/equatable.dart';

/// Representa un verso individual con su marca de tiempo exacta.
class LyricLine extends Equatable {
  final Duration timestamp;
  final String text;

  const LyricLine({required this.timestamp, required this.text});

  @override
  List<Object?> get props => [timestamp, text];
}

/// Representa la letra completa de una canción, indicando si es sincronizada o estática.
class SongLyrics extends Equatable {
  final String songTitle;
  final String artist;
  final List<LyricLine> lines;
  final bool isSynced;
  final String? rawLrc;
  final String? plainLyrics;

  const SongLyrics({
    required this.songTitle,
    required this.artist,
    required this.lines,
    required this.isSynced,
    this.rawLrc,
    this.plainLyrics,
  });

  bool get isEmpty =>
      lines.isEmpty && (plainLyrics == null || plainLyrics!.trim().isEmpty);

  @override
  List<Object?> get props => [
    songTitle,
    artist,
    lines,
    isSynced,
    rawLrc,
    plainLyrics,
  ];
}
