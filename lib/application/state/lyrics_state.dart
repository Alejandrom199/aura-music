import 'package:equatable/equatable.dart';
import '../../domain/entities/lyric_line.dart';

class LyricsState extends Equatable {
  final SongLyrics? currentLyrics;
  final bool isLoading;
  final bool isVisible;
  final bool isFullScreen;
  final String? errorMessage;
  final int? forSongId;

  const LyricsState({
    this.currentLyrics,
    this.isLoading = false,
    this.isVisible = false,
    this.isFullScreen = false,
    this.errorMessage,
    this.forSongId,
  });

  LyricsState copyWith({
    SongLyrics? currentLyrics,
    bool? isLoading,
    bool? isVisible,
    bool? isFullScreen,
    String? errorMessage,
    int? forSongId,
    bool clearLyrics = false,
  }) {
    return LyricsState(
      currentLyrics: clearLyrics ? null : (currentLyrics ?? this.currentLyrics),
      isLoading: isLoading ?? this.isLoading,
      isVisible: isVisible ?? this.isVisible,
      isFullScreen: isFullScreen ?? this.isFullScreen,
      errorMessage: errorMessage ?? this.errorMessage,
      forSongId: forSongId ?? this.forSongId,
    );
  }

  @override
  List<Object?> get props => [
    currentLyrics,
    isLoading,
    isVisible,
    isFullScreen,
    errorMessage,
    forSongId,
  ];
}
