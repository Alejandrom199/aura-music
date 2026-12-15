import '../entities/playback_state.dart';
import '../entities/song.dart';

abstract class AudioPlayerRepository {
  Future<void> playSong(Song song);
  Future<void> playPlaylist(List<Song> songs, {int initialIndex = 0});
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> skipToNext();
  Future<void> skipToPrevious();
  Future<void> setVolume(double volume);
  Future<void> setShuffle(bool enabled);
  Future<void> setLoop(bool enabled);
  Future<void> setLoopMode(LoopMode mode);
  Future<void> setRemainingRepeats(int count);
  Future<void> scheduleQueueRepeat(int songId, int count);
  void reorderQueue(int oldIndex, int newIndex);
  void insertNextInQueue(Song song);

  // Funciones DJ y Mezcla de pistas
  Future<void> setMixerEnabled(bool enabled);
  Future<void> setCrossfadeDuration(int seconds);
  Future<void> setCrossfaderPosition(double position);
  Future<void> triggerQuickTransition();
  Future<void> setPlaybackRate(double rate);
  Future<void> toggleDeckPlayback(String deck);
  Future<void> playDeck(String deck);
  Future<void> pauseDeck(String deck);
  Future<void> cueDeck(String deck);
  Future<void> loadDeckBSong(Song song);
  Future<void> setDeckGain(String deck, double gain);
  Future<void> triggerVinylBrake();
  Future<void> triggerDjSfx(String sfxType);
  Future<void> toggleQuickLoop({int seconds = 4});

  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;
  Stream<bool> get isPlayingStream;
  Stream<int?> get currentIndexStream;
  Stream<int> get remainingRepeatsStream;
  Stream<Map<int, int>> get scheduledQueueRepeatsStream;
  Stream<bool> get isMixerEnabledStream;
  Stream<int> get crossfadeDurationStream;
  Stream<double> get crossfaderPositionStream;
  Stream<double> get playbackRateStream;
  Stream<Song?> get nextPreparedSongStream;
  Stream<bool> get isDeckAPlayingStream;
  Stream<bool> get isDeckBPlayingStream;
  Stream<Duration> get deckBPositionStream;
  Stream<Duration?> get deckBDurationStream;
  Stream<bool> get isQuickLoopActiveStream;
  Stream<double> get deckAGainStream;
  Stream<double> get deckBGainStream;

  Song? get currentSong;
  List<Song> get currentPlaylist;
  int get currentSongRemainingRepeats;
  Map<int, int> get scheduledQueueRepeats;
  bool get isMixerEnabled;
  int get crossfadeDuration;
  double get crossfaderPosition;
  double get playbackRate;
  Song? get nextPreparedSong;
  bool get isDeckAPlaying;
  bool get isDeckBPlaying;
  Duration get deckBPosition;
  Duration get deckBDuration;
  bool get isQuickLoopActive;
  double get deckAGain;
  double get deckBGain;

  void dispose();
}
