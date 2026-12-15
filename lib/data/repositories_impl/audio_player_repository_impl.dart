import '../../domain/entities/playback_state.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/audio_player_repository.dart';
import '../datasources/local_audio_datasource.dart';
import '../datasources/youtube_video_player.dart';

class AudioPlayerRepositoryImpl implements AudioPlayerRepository {
  final LocalAudioDataSource _dataSource;

  AudioPlayerRepositoryImpl({
    LocalAudioDataSource? dataSource,
    required YoutubeVideoPlayer video,
  }) : _dataSource = dataSource ?? LocalAudioDataSourceImpl(video: video);

  @override
  Song? get currentSong => _dataSource.currentSong;

  @override
  List<Song> get currentPlaylist => _dataSource.currentPlaylist;

  @override
  Stream<Duration> get positionStream => _dataSource.positionStream;

  @override
  Stream<Duration?> get durationStream => _dataSource.durationStream;

  @override
  Stream<bool> get isPlayingStream => _dataSource.isPlayingStream;

  @override
  Stream<int?> get currentIndexStream => _dataSource.currentIndexStream;

  @override
  Future<void> playSong(Song song) => _dataSource.playSong(song);

  @override
  Future<void> playPlaylist(List<Song> songs, {int initialIndex = 0}) =>
      _dataSource.playPlaylist(songs, initialIndex: initialIndex);

  @override
  Future<void> pause() => _dataSource.pause();

  @override
  Future<void> resume() => _dataSource.resume();

  @override
  Future<void> stop() => _dataSource.stop();

  @override
  Future<void> seek(Duration position) => _dataSource.seek(position);

  @override
  Future<void> skipToNext() => _dataSource.skipToNext();

  @override
  Future<void> skipToPrevious() => _dataSource.skipToPrevious();

  @override
  Future<void> setVolume(double volume) => _dataSource.setVolume(volume);

  @override
  Future<void> setShuffle(bool enabled) => _dataSource.setShuffle(enabled);

  @override
  Future<void> setLoop(bool enabled) => _dataSource.setLoop(enabled);

  @override
  Future<void> setLoopMode(LoopMode mode) => _dataSource.setLoopMode(mode);

  @override
  Future<void> setRemainingRepeats(int count) =>
      _dataSource.setRemainingRepeats(count);

  @override
  Future<void> scheduleQueueRepeat(int songId, int count) =>
      _dataSource.scheduleQueueRepeat(songId, count);

  @override
  void reorderQueue(int oldIndex, int newIndex) =>
      _dataSource.reorderQueue(oldIndex, newIndex);

  @override
  void insertNextInQueue(Song song) => _dataSource.insertNextInQueue(song);

  // Funciones DJ y Mezcla de pistas
  @override
  Future<void> setMixerEnabled(bool enabled) =>
      _dataSource.setMixerEnabled(enabled);

  @override
  Future<void> setCrossfadeDuration(int seconds) =>
      _dataSource.setCrossfadeDuration(seconds);

  @override
  Future<void> setCrossfaderPosition(double position) =>
      _dataSource.setCrossfaderPosition(position);

  @override
  Future<void> triggerQuickTransition() => _dataSource.triggerQuickTransition();

  @override
  Future<void> setPlaybackRate(double rate) =>
      _dataSource.setPlaybackRate(rate);

  @override
  Future<void> toggleDeckPlayback(String deck) =>
      _dataSource.toggleDeckPlayback(deck);

  @override
  Future<void> playDeck(String deck) => _dataSource.playDeck(deck);

  @override
  Future<void> pauseDeck(String deck) => _dataSource.pauseDeck(deck);

  @override
  Future<void> cueDeck(String deck) => _dataSource.cueDeck(deck);

  @override
  Future<void> loadDeckBSong(Song song) => _dataSource.loadDeckBSong(song);

  @override
  Future<void> setDeckGain(String deck, double gain) =>
      _dataSource.setDeckGain(deck, gain);

  @override
  Future<void> triggerVinylBrake() => _dataSource.triggerVinylBrake();

  @override
  Future<void> triggerDjSfx(String sfxType) =>
      _dataSource.triggerDjSfx(sfxType);

  @override
  Future<void> toggleQuickLoop({int seconds = 4}) =>
      _dataSource.toggleQuickLoop(seconds: seconds);

  @override
  Stream<int> get remainingRepeatsStream => _dataSource.remainingRepeatsStream;

  @override
  Stream<Map<int, int>> get scheduledQueueRepeatsStream =>
      _dataSource.scheduledQueueRepeatsStream;

  @override
  Stream<bool> get isMixerEnabledStream => _dataSource.isMixerEnabledStream;

  @override
  Stream<int> get crossfadeDurationStream =>
      _dataSource.crossfadeDurationStream;

  @override
  Stream<double> get crossfaderPositionStream =>
      _dataSource.crossfaderPositionStream;

  @override
  Stream<double> get playbackRateStream => _playbackRateControllerStream;

  @override
  Stream<Song?> get nextPreparedSongStream =>
      _dataSource.nextPreparedSongStream;

  @override
  Stream<bool> get isDeckAPlayingStream => _dataSource.isDeckAPlayingStream;

  @override
  Stream<bool> get isDeckBPlayingStream => _dataSource.isDeckBPlayingStream;

  @override
  Stream<Duration> get deckBPositionStream => _dataSource.deckBPositionStream;

  @override
  Stream<Duration?> get deckBDurationStream => _dataSource.deckBDurationStream;

  @override
  Stream<bool> get isQuickLoopActiveStream =>
      _dataSource.isQuickLoopActiveStream;

  @override
  Stream<double> get deckAGainStream => _dataSource.deckAGainStream;

  @override
  Stream<double> get deckBGainStream => _dataSource.deckBGainStream;

  Stream<double> get _playbackRateControllerStream =>
      _dataSource.playbackRateStream;

  @override
  int get currentSongRemainingRepeats =>
      _dataSource.currentSongRemainingRepeats;

  @override
  Map<int, int> get scheduledQueueRepeats => _dataSource.scheduledQueueRepeats;

  @override
  bool get isMixerEnabled => _dataSource.isMixerEnabled;

  @override
  int get crossfadeDuration => _dataSource.crossfadeDuration;

  @override
  double get crossfaderPosition => _dataSource.crossfaderPosition;

  @override
  double get playbackRate => _dataSource.playbackRate;

  @override
  Song? get nextPreparedSong => _dataSource.nextPreparedSong;

  @override
  bool get isDeckAPlaying => _dataSource.isDeckAPlaying;

  @override
  bool get isDeckBPlaying => _dataSource.isDeckBPlaying;

  @override
  Duration get deckBPosition => _dataSource.deckBPosition;

  @override
  Duration get deckBDuration => _dataSource.deckBDuration;

  @override
  bool get isQuickLoopActive => _dataSource.isQuickLoopActive;

  @override
  double get deckAGain => _dataSource.deckAGain;

  @override
  double get deckBGain => _dataSource.deckBGain;

  @override
  void dispose() => _dataSource.dispose();
}
