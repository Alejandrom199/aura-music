import 'package:equatable/equatable.dart';
import 'song.dart';

enum PlayerProcessingState { idle, loading, buffering, ready, completed }

enum LoopMode {
  off, // No repetir (se detiene al final de la cola)
  all, // Repetir toda la lista
  one, // Repetir una vez / la misma pista continuamente
}

class PlaybackState extends Equatable {
  final Song? currentSong;
  final bool isPlaying;
  final PlayerProcessingState processingState;
  final Duration position;
  final Duration duration;
  final double volume;
  final bool isShuffleEnabled;
  final LoopMode loopMode;
  final List<Song> queue;
  final int
  currentSongRemainingRepeats; // > 0 si la pista actual tiene repeticiones N asignadas
  final Map<int, int>
  scheduledQueueRepeats; // songId -> repeticiones asignadas en la cola
  final bool isMixerEnabled;
  final int crossfadeDurationSeconds;
  final double
  crossfaderPosition; // -1.0 = Deck A (100%), 0.0 = Centro (50%/50%), +1.0 = Deck B (100%)
  final double playbackRate;
  final Song? nextPreparedSong;
  final bool isDeckAPlaying;
  final bool isDeckBPlaying;
  final Duration deckBPosition;
  final Duration deckBDuration;
  final double deckAGain;
  final double deckBGain;
  final bool isQuickLoopActive;

  /// Motivo del último intento de reproducción fallido, para avisar al
  /// usuario. Se limpia al empezar el siguiente intento.
  final String? playbackError;

  const PlaybackState({
    this.currentSong,
    this.isPlaying = false,
    this.processingState = PlayerProcessingState.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1.0,
    this.isShuffleEnabled = false,
    this.loopMode = LoopMode.off,
    this.queue = const [],
    this.currentSongRemainingRepeats = 0,
    this.scheduledQueueRepeats = const {},
    this.isMixerEnabled = false,
    this.crossfadeDurationSeconds = 4,
    this.crossfaderPosition = 0.0,
    this.playbackRate = 1.0,
    this.nextPreparedSong,
    this.isDeckAPlaying = false,
    this.isDeckBPlaying = false,
    this.deckBPosition = Duration.zero,
    this.deckBDuration = Duration.zero,
    this.deckAGain = 1.0,
    this.deckBGain = 1.0,
    this.isQuickLoopActive = false,
    this.playbackError,
  });

  bool get isLoopEnabled =>
      loopMode != LoopMode.off || currentSongRemainingRepeats > 0;

  PlaybackState copyWith({
    Song? currentSong,
    bool? isPlaying,
    PlayerProcessingState? processingState,
    Duration? position,
    Duration? duration,
    double? volume,
    bool? isShuffleEnabled,
    LoopMode? loopMode,
    List<Song>? queue,
    int? currentSongRemainingRepeats,
    Map<int, int>? scheduledQueueRepeats,
    bool? isMixerEnabled,
    int? crossfadeDurationSeconds,
    double? crossfaderPosition,
    double? playbackRate,
    Song? nextPreparedSong,
    bool clearNextPreparedSong = false,
    bool? isDeckAPlaying,
    bool? isDeckBPlaying,
    Duration? deckBPosition,
    Duration? deckBDuration,
    double? deckAGain,
    double? deckBGain,
    bool? isQuickLoopActive,
    String? playbackError,
    bool clearPlaybackError = false,
  }) {
    return PlaybackState(
      currentSong: currentSong ?? this.currentSong,
      isPlaying: isPlaying ?? this.isPlaying,
      processingState: processingState ?? this.processingState,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      isShuffleEnabled: isShuffleEnabled ?? this.isShuffleEnabled,
      loopMode: loopMode ?? this.loopMode,
      queue: queue ?? this.queue,
      currentSongRemainingRepeats:
          currentSongRemainingRepeats ?? this.currentSongRemainingRepeats,
      scheduledQueueRepeats:
          scheduledQueueRepeats ?? this.scheduledQueueRepeats,
      isMixerEnabled: isMixerEnabled ?? this.isMixerEnabled,
      crossfadeDurationSeconds:
          crossfadeDurationSeconds ?? this.crossfadeDurationSeconds,
      crossfaderPosition: crossfaderPosition ?? this.crossfaderPosition,
      playbackRate: playbackRate ?? this.playbackRate,
      nextPreparedSong: clearNextPreparedSong
          ? null
          : (nextPreparedSong ?? this.nextPreparedSong),
      isDeckAPlaying: isDeckAPlaying ?? this.isDeckAPlaying,
      isDeckBPlaying: isDeckBPlaying ?? this.isDeckBPlaying,
      deckBPosition: deckBPosition ?? this.deckBPosition,
      deckBDuration: deckBDuration ?? this.deckBDuration,
      deckAGain: deckAGain ?? this.deckAGain,
      deckBGain: deckBGain ?? this.deckBGain,
      isQuickLoopActive: isQuickLoopActive ?? this.isQuickLoopActive,
      playbackError: clearPlaybackError
          ? null
          : (playbackError ?? this.playbackError),
    );
  }

  @override
  List<Object?> get props => [
    currentSong,
    isPlaying,
    processingState,
    position,
    duration,
    volume,
    isShuffleEnabled,
    loopMode,
    queue,
    currentSongRemainingRepeats,
    scheduledQueueRepeats,
    isMixerEnabled,
    crossfadeDurationSeconds,
    crossfaderPosition,
    playbackRate,
    nextPreparedSong,
    isDeckAPlaying,
    isDeckBPlaying,
    deckBPosition,
    deckBDuration,
    deckAGain,
    deckBGain,
    isQuickLoopActive,
    playbackError,
  ];
}
