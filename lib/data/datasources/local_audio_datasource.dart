import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import '../../core/errors/failures.dart';
import '../../core/services/dj_sfx_service.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/song.dart';
import 'youtube_video_player.dart';

abstract class LocalAudioDataSource {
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

class LocalAudioDataSourceImpl implements LocalAudioDataSource {
  final AudioPlayer _playerA;
  final AudioPlayer _playerB;
  String _activeDeck = 'A'; // 'A' o 'B'

  List<Song> _currentPlaylist = [];
  List<Song> _unshuffledPlaylist = [];
  int? _currentIndex;
  bool _isShuffle = false;
  LoopMode _loopMode = LoopMode.off;
  int _remainingRepeats = 0;
  final Map<int, int> _scheduledQueueRepeats = {};

  // Estado del Mezclador / DJ
  bool _isMixerEnabled = false;
  int _crossfadeDuration = 4; // 1s a 12s
  double _crossfaderPosition = 0.0; // -1.0 (Deck A) a 1.0 (Deck B)
  double _playbackRate = 1.0; // 0.8 a 1.5
  Song? _nextPreparedSong;
  bool _isTransitioning = false;
  double _masterVolume = 1.0;
  double _deckAFadeFactor = 1.0;
  double _deckBFadeFactor = 1.0;
  Timer? _fadeTimer;
  Duration? _currentDuration;

  final IDjSfxService _sfxService;
  final YoutubeVideoPlayer _video;

  /// La pista actual es de YouTube y suena en el reproductor de video,
  /// no en los decks de audio. Mientras tanto, controles y eventos se
  /// enrutan al video y el crossfade/DJ queda desactivado.
  bool _isVideoActive = false;

  /// La última canción de la lista terminó (sin repetir). El próximo "play"
  /// la vuelve a empezar desde cero en vez de reanudar un reproductor parado.
  bool _finishedQueue = false;
  bool _isDeckAPlaying = false;
  bool _isDeckBPlaying = false;
  Duration _deckBPosition = Duration.zero;
  Duration? _deckBDuration;
  double _deckAGain = 1.0;
  double _deckBGain = 1.0;
  bool _isQuickLoopActive = false;
  Duration? _quickLoopStart;
  Duration _quickLoopDuration = const Duration(seconds: 4);

  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _durationController =
      StreamController<Duration?>.broadcast();
  final StreamController<bool> _isPlayingController =
      StreamController<bool>.broadcast();
  final StreamController<int?> _currentIndexController =
      StreamController<int?>.broadcast();
  final StreamController<int> _remainingRepeatsController =
      StreamController<int>.broadcast();
  final StreamController<Map<int, int>> _scheduledQueueRepeatsController =
      StreamController<Map<int, int>>.broadcast();
  final StreamController<bool> _isMixerEnabledController =
      StreamController<bool>.broadcast();
  final StreamController<int> _crossfadeDurationController =
      StreamController<int>.broadcast();
  final StreamController<double> _crossfaderPositionController =
      StreamController<double>.broadcast();
  final StreamController<double> _playbackRateController =
      StreamController<double>.broadcast();
  final StreamController<Song?> _nextPreparedSongController =
      StreamController<Song?>.broadcast();
  final StreamController<bool> _isDeckAPlayingController =
      StreamController<bool>.broadcast();
  final StreamController<bool> _isDeckBPlayingController =
      StreamController<bool>.broadcast();
  final StreamController<Duration> _deckBPositionController =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _deckBDurationController =
      StreamController<Duration?>.broadcast();
  final StreamController<bool> _isQuickLoopActiveController =
      StreamController<bool>.broadcast();
  final StreamController<double> _deckAGainController =
      StreamController<double>.broadcast();
  final StreamController<double> _deckBGainController =
      StreamController<double>.broadcast();

  final List<StreamSubscription> _subscriptions = [];

  LocalAudioDataSourceImpl({
    AudioPlayer? player,
    AudioPlayer? playerA,
    AudioPlayer? playerB,
    IDjSfxService? sfxService,
    required this._video,
  }) : _playerA = player ?? playerA ?? AudioPlayer(),
       _playerB = playerB ?? AudioPlayer(),
       _sfxService = sfxService ?? DjSfxService() {
    _initPlayers();
  }

  AudioPlayer get _activePlayer => _activeDeck == 'A' ? _playerA : _playerB;
  AudioPlayer get _standbyPlayer => _activeDeck == 'A' ? _playerB : _playerA;

  void _initPlayers() {
    AudioPlayer.global.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: true,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
      ),
    );

    _listenDeck(_playerA, 'A');
    _listenDeck(_playerB, 'B');
    _listenVideo();
  }

  void _listenVideo() {
    _subscriptions.addAll([
      _video.positionStream.listen((pos) {
        if (_isVideoActive) _positionController.add(pos);
      }),
      _video.durationStream.listen((dur) {
        if (!_isVideoActive) return;
        _currentDuration = dur;
        _durationController.add(dur);
      }),
      _video.isPlayingStream.listen((isPlaying) {
        if (_isVideoActive) _isPlayingController.add(isPlaying);
      }),
      _video.completedStream.listen((_) {
        if (_isVideoActive) _handleTrackCompleted();
      }),
    ]);
  }

  Future<void> _deactivateVideo() async {
    if (!_isVideoActive) return;
    _isVideoActive = false;
    await _video.stop();
  }

  void _listenDeck(AudioPlayer player, String deckId) {
    _subscriptions.add(
      player.onPositionChanged.listen((pos) {
        if (deckId == 'A') {
          if (_activeDeck == 'A') {
            _positionController.add(pos);
            _checkAutomixTrigger(pos);
          }
          if (_isQuickLoopActive &&
              _quickLoopStart != null &&
              _activeDeck == 'A') {
            if (pos >= _quickLoopStart! + _quickLoopDuration) {
              player.seek(_quickLoopStart!);
            }
          }
        } else {
          _deckBPosition = pos;
          _deckBPositionController.add(pos);
          if (_activeDeck == 'B') {
            _positionController.add(pos);
            _checkAutomixTrigger(pos);
          }
          if (_isQuickLoopActive &&
              _quickLoopStart != null &&
              _activeDeck == 'B') {
            if (pos >= _quickLoopStart! + _quickLoopDuration) {
              player.seek(_quickLoopStart!);
            }
          }
        }
      }),
    );

    _subscriptions.add(
      player.onDurationChanged.listen((dur) {
        if (deckId == 'A') {
          if (_activeDeck == 'A') {
            _currentDuration = dur;
            _durationController.add(dur);
          }
        } else {
          _deckBDuration = dur;
          _deckBDurationController.add(dur);
          if (_activeDeck == 'B') {
            _currentDuration = dur;
            _durationController.add(dur);
          }
        }
      }),
    );

    _subscriptions.add(
      player.onPlayerStateChanged.listen((state) {
        final isPlaying = (state == PlayerState.playing);
        if (deckId == 'A') {
          _isDeckAPlaying = isPlaying;
          _isDeckAPlayingController.add(isPlaying);
        } else {
          _isDeckBPlaying = isPlaying;
          _isDeckBPlayingController.add(isPlaying);
        }
        _isPlayingController.add(_isDeckAPlaying || _isDeckBPlaying);
      }),
    );

    _subscriptions.add(
      player.onPlayerComplete.listen((_) {
        if (_activeDeck == deckId && !_isTransitioning) {
          _handleTrackCompleted();
        }
      }),
    );
  }

  void _checkAutomixTrigger(Duration pos) {
    if (!_isMixerEnabled || _isTransitioning) return;
    if (_currentDuration == null) return;

    final crossfadeDur = Duration(seconds: _crossfadeDuration);
    if (_currentDuration! <= crossfadeDur + const Duration(seconds: 2)) return;

    if (pos >= _currentDuration! - crossfadeDur) {
      _startAutomixCrossfade();
    }
  }

  Future<void> _applyVolumes() async {
    double crossfaderVolA = 1.0;
    double crossfaderVolB = 1.0;

    if (_crossfaderPosition <= 0) {
      crossfaderVolA = 1.0;
      crossfaderVolB = (1.0 + _crossfaderPosition).clamp(0.0, 1.0);
    } else {
      crossfaderVolA = (1.0 - _crossfaderPosition).clamp(0.0, 1.0);
      crossfaderVolB = 1.0;
    }

    final finalVolA =
        (_masterVolume * crossfaderVolA * _deckAGain * _deckAFadeFactor).clamp(
          0.0,
          1.0,
        );
    final finalVolB =
        (_masterVolume * crossfaderVolB * _deckBGain * _deckBFadeFactor).clamp(
          0.0,
          1.0,
        );

    await Future.wait([
      _playerA.setVolume(finalVolA),
      _playerB.setVolume(finalVolB),
    ]);
  }

  Song? _peekNextSong() {
    if (_currentPlaylist.isEmpty || _currentIndex == null) return null;
    if (_remainingRepeats > 1) {
      return _currentPlaylist[_currentIndex!];
    }
    if (_loopMode == LoopMode.one) {
      return _currentPlaylist[_currentIndex!];
    }
    if (_currentIndex! + 1 < _currentPlaylist.length) {
      return _currentPlaylist[_currentIndex! + 1];
    }
    if (_loopMode == LoopMode.all && _currentPlaylist.isNotEmpty) {
      return _currentPlaylist.first;
    }
    return null;
  }

  void _updatePreparedSong() {
    _nextPreparedSong = _peekNextSong();
    _nextPreparedSongController.add(_nextPreparedSong);
  }

  Future<void> _startAutomixCrossfade({int? customDurationSeconds}) async {
    if (_isTransitioning) return;
    final nextSong = _peekNextSong();
    if (nextSong == null) return;
    // El video no se puede mezclar con los decks: cambia al terminar.
    if (_isVideoActive || nextSong.isYoutube) return;

    _isTransitioning = true;
    _fadeTimer?.cancel();

    final durationSec = customDurationSeconds ?? _crossfadeDuration;
    final outgoingDeck = _activeDeck;
    final incomingDeck = _activeDeck == 'A' ? 'B' : 'A';
    final incomingPlayer = incomingDeck == 'A' ? _playerA : _playerB;
    final outgoingPlayer = outgoingDeck == 'A' ? _playerA : _playerB;

    if (incomingDeck == 'A') {
      _deckAFadeFactor = 0.0;
    } else {
      _deckBFadeFactor = 0.0;
    }
    await _applyVolumes();

    try {
      await _playSongInternalOnPlayer(incomingPlayer, nextSong);
      await incomingPlayer.setPlaybackRate(_playbackRate);
    } catch (_) {
      _deckAFadeFactor = 1.0;
      _deckBFadeFactor = 1.0;
      _isTransitioning = false;
      await _applyVolumes();
      return;
    }

    final totalSteps = (durationSec * 20).clamp(10, 240);
    final stepDelay = Duration(
      milliseconds: (durationSec * 1000 ~/ totalSteps).clamp(20, 200),
    );
    int currentStep = 0;

    _fadeTimer = Timer.periodic(stepDelay, (timer) async {
      currentStep++;
      final progress = (currentStep / totalSteps).clamp(0.0, 1.0);

      final outgoingFactor = 1.0 - progress;
      final incomingFactor = progress;

      if (outgoingDeck == 'A') {
        _deckAFadeFactor = outgoingFactor;
        _deckBFadeFactor = incomingFactor;
      } else {
        _deckBFadeFactor = outgoingFactor;
        _deckAFadeFactor = incomingFactor;
      }

      await _applyVolumes();

      if (progress >= 1.0 || !_isTransitioning) {
        timer.cancel();
        _fadeTimer = null;

        await outgoingPlayer.stop();
        _activeDeck = incomingDeck;
        _deckAFadeFactor = 1.0;
        _deckBFadeFactor = 1.0;
        await _applyVolumes();

        await _advanceIndexAfterTransition();
        _isTransitioning = false;
      }
    });
  }

  Future<void> _advanceIndexAfterTransition() async {
    if (_currentPlaylist.isEmpty) return;

    if (_remainingRepeats > 1) {
      _remainingRepeats--;
      _remainingRepeatsController.add(_remainingRepeats);
      _updatePreparedSong();
      return;
    } else if (_remainingRepeats == 1) {
      _remainingRepeats = 0;
      _remainingRepeatsController.add(0);
    }

    if (_loopMode == LoopMode.one) {
      _updatePreparedSong();
      return;
    }

    if (_currentIndex != null) {
      final nextIndex = _currentIndex! + 1;
      if (nextIndex < _currentPlaylist.length) {
        _currentIndex = nextIndex;
        _currentIndexController.add(_currentIndex);
      } else if (_loopMode == LoopMode.all) {
        if (_isShuffle && _currentPlaylist.length > 1) {
          _currentPlaylist.shuffle();
        }
        _currentIndex = 0;
        _currentIndexController.add(_currentIndex);
      }

      if (_currentIndex != null && _currentIndex! < _currentPlaylist.length) {
        final current = _currentPlaylist[_currentIndex!];
        if (_scheduledQueueRepeats.containsKey(current.id)) {
          _remainingRepeats = _scheduledQueueRepeats.remove(current.id)!;
          _scheduledQueueRepeatsController.add(
            Map.unmodifiable(_scheduledQueueRepeats),
          );
          _remainingRepeatsController.add(_remainingRepeats);
        }
      }
    }

    _updatePreparedSong();
  }

  Future<void> _playIndex(int index) async {
    if (index < 0 || index >= _currentPlaylist.length) return;
    _finishedQueue = false;
    _fadeTimer?.cancel();
    _isTransitioning = false;
    _deckAFadeFactor = 1.0;
    _deckBFadeFactor = 1.0;

    _currentIndex = index;
    _currentIndexController.add(_currentIndex);

    final song = _currentPlaylist[index];
    if (_scheduledQueueRepeats.containsKey(song.id)) {
      _remainingRepeats = _scheduledQueueRepeats.remove(song.id)!;
      _scheduledQueueRepeatsController.add(
        Map.unmodifiable(_scheduledQueueRepeats),
      );
      _remainingRepeatsController.add(_remainingRepeats);
    } else {
      _remainingRepeats = 0;
      _remainingRepeatsController.add(0);
    }

    await Future.wait([_playerA.stop(), _playerB.stop()]);

    await _applyVolumes();
    await _playSongInternalOnPlayer(_activePlayer, song);
    // En un deck detenido, cambiar la velocidad puede reanudarlo.
    if (!song.isYoutube) await _activePlayer.setPlaybackRate(_playbackRate);
    _updatePreparedSong();
  }

  Future<void> _handleTrackCompleted() async {
    if (_currentPlaylist.isEmpty) return;

    if (_remainingRepeats > 1) {
      _remainingRepeats--;
      _remainingRepeatsController.add(_remainingRepeats);
      if (_currentIndex != null &&
          _currentIndex! >= 0 &&
          _currentIndex! < _currentPlaylist.length) {
        final current = _currentPlaylist[_currentIndex!];
        await _activePlayer.stop();
        await _playSongInternalOnPlayer(_activePlayer, current);
      }
      _updatePreparedSong();
      return;
    } else if (_remainingRepeats == 1) {
      _remainingRepeats = 0;
      _remainingRepeatsController.add(0);
    } else if (_loopMode == LoopMode.one) {
      if (_currentIndex != null &&
          _currentIndex! >= 0 &&
          _currentIndex! < _currentPlaylist.length) {
        final current = _currentPlaylist[_currentIndex!];
        await _activePlayer.stop();
        await _playSongInternalOnPlayer(_activePlayer, current);
      }
      _updatePreparedSong();
      return;
    }

    if (_currentIndex != null) {
      if (_currentIndex! + 1 < _currentPlaylist.length) {
        await _playIndex(_currentIndex! + 1);
      } else if (_loopMode == LoopMode.all) {
        if (_isShuffle && _currentPlaylist.length > 1) {
          _currentPlaylist.shuffle();
        }
        await _playIndex(0);
      } else {
        // El video se deja cargado (no se apaga): así el "play" siguiente lo
        // reinicia en el mismo lugar y se sigue viendo.
        await _activePlayer.stop();
        _finishedQueue = true;
      }
    }
  }

  Source _resolveSource(String uri) {
    if (uri.startsWith('content://') ||
        uri.startsWith('http://') ||
        uri.startsWith('https://')) {
      return UrlSource(uri);
    }
    return DeviceFileSource(uri);
  }

  Future<void> _playSongInternalOnPlayer(AudioPlayer player, Song song) async {
    // Las pistas de YouTube no tienen archivo local: el reintento por
    // MediaStore de abajo reproduciría otra canción con el mismo ID.
    if (song.isYoutube) {
      await _playYoutubeSong(song);
      return;
    }
    await _deactivateVideo();

    Object? lastError;

    if (song.data != null && song.data!.isNotEmpty) {
      try {
        await player.play(DeviceFileSource(song.data!));
        return;
      } catch (e) {
        lastError = e;
      }
    }

    if (song.uri.isNotEmpty) {
      try {
        await player.play(_resolveSource(song.uri));
        return;
      } catch (e) {
        lastError ??= e;
      }
    }

    try {
      final canonicalUri = 'content://media/external/audio/media/${song.id}';
      await player.play(UrlSource(canonicalUri));
      return;
    } catch (e) {
      lastError ??= e;
    }

    throw AudioPlaybackFailure(message: lastError.toString());
  }

  Future<void> _playYoutubeSong(Song song) async {
    final videoId = song.youtubeId;
    if (videoId == null || videoId.isEmpty) {
      throw AudioPlaybackFailure(
        message:
            'La pista "${song.title}" es de YouTube pero no tiene videoId.',
      );
    }

    _isVideoActive = true;
    await _video.setVolume(_masterVolume);
    await _video.play(videoId);
  }

  @override
  Song? get currentSong {
    if (_currentIndex != null &&
        _currentIndex! >= 0 &&
        _currentIndex! < _currentPlaylist.length) {
      return _currentPlaylist[_currentIndex!];
    }
    return null;
  }

  @override
  List<Song> get currentPlaylist => List.unmodifiable(_currentPlaylist);

  @override
  Stream<Duration> get positionStream => _positionController.stream;

  @override
  Stream<Duration?> get durationStream => _durationController.stream;

  @override
  Stream<bool> get isPlayingStream => _isPlayingController.stream;

  @override
  Stream<int?> get currentIndexStream => _currentIndexController.stream;

  @override
  Stream<int> get remainingRepeatsStream => _remainingRepeatsController.stream;

  @override
  Stream<Map<int, int>> get scheduledQueueRepeatsStream =>
      _scheduledQueueRepeatsController.stream;

  @override
  Stream<bool> get isMixerEnabledStream => _isMixerEnabledController.stream;

  @override
  Stream<int> get crossfadeDurationStream =>
      _crossfadeDurationController.stream;

  @override
  Stream<double> get crossfaderPositionStream =>
      _crossfaderPositionController.stream;

  @override
  Stream<double> get playbackRateStream => _playbackRateController.stream;

  @override
  Stream<Song?> get nextPreparedSongStream =>
      _nextPreparedSongController.stream;

  @override
  int get currentSongRemainingRepeats => _remainingRepeats;

  @override
  Map<int, int> get scheduledQueueRepeats =>
      Map.unmodifiable(_scheduledQueueRepeats);

  @override
  bool get isMixerEnabled => _isMixerEnabled;

  @override
  int get crossfadeDuration => _crossfadeDuration;

  @override
  double get crossfaderPosition => _crossfaderPosition;

  @override
  double get playbackRate => _playbackRate;

  @override
  Song? get nextPreparedSong => _nextPreparedSong;

  @override
  Future<void> setMixerEnabled(bool enabled) async {
    _isMixerEnabled = enabled;
    _isMixerEnabledController.add(enabled);
  }

  @override
  Future<void> setCrossfadeDuration(int seconds) async {
    _crossfadeDuration = seconds.clamp(1, 12);
    _crossfadeDurationController.add(_crossfadeDuration);
  }

  @override
  Future<void> setCrossfaderPosition(double position) async {
    _crossfaderPosition = position.clamp(-1.0, 1.0);
    _crossfaderPositionController.add(_crossfaderPosition);
    await _applyVolumes();
  }

  @override
  Future<void> triggerQuickTransition() async {
    if (_isTransitioning || _currentPlaylist.isEmpty) return;
    await _startAutomixCrossfade(customDurationSeconds: 2);
  }

  @override
  Future<void> setPlaybackRate(double rate) async {
    _playbackRate = rate.clamp(0.5, 2.0);
    await Future.wait([
      _playerA.setPlaybackRate(_playbackRate),
      _playerB.setPlaybackRate(_playbackRate),
      if (_isVideoActive) _video.setPlaybackRate(_playbackRate),
    ]);
    _playbackRateController.add(_playbackRate);
  }

  @override
  Stream<bool> get isDeckAPlayingStream => _isDeckAPlayingController.stream;

  @override
  Stream<bool> get isDeckBPlayingStream => _isDeckBPlayingController.stream;

  @override
  Stream<Duration> get deckBPositionStream => _deckBPositionController.stream;

  @override
  Stream<Duration?> get deckBDurationStream => _deckBDurationController.stream;

  @override
  Stream<bool> get isQuickLoopActiveStream =>
      _isQuickLoopActiveController.stream;

  @override
  Stream<double> get deckAGainStream => _deckAGainController.stream;

  @override
  Stream<double> get deckBGainStream => _deckBGainController.stream;

  @override
  bool get isDeckAPlaying => _isDeckAPlaying;

  @override
  bool get isDeckBPlaying => _isDeckBPlaying;

  @override
  Duration get deckBPosition => _deckBPosition;

  @override
  Duration get deckBDuration => _deckBDuration ?? Duration.zero;

  @override
  bool get isQuickLoopActive => _isQuickLoopActive;

  @override
  double get deckAGain => _deckAGain;

  @override
  double get deckBGain => _deckBGain;

  @override
  Future<void> setDeckGain(String deck, double gain) async {
    if (deck == 'A') {
      _deckAGain = gain.clamp(0.0, 1.0);
      _deckAGainController.add(_deckAGain);
    } else {
      _deckBGain = gain.clamp(0.0, 1.0);
      _deckBGainController.add(_deckBGain);
    }
    await _applyVolumes();
  }

  @override
  Future<void> toggleDeckPlayback(String deck) async {
    if (deck == 'A') {
      if (_isDeckAPlaying) {
        await pauseDeck('A');
      } else {
        await playDeck('A');
      }
    } else {
      if (_isDeckBPlaying) {
        await pauseDeck('B');
      } else {
        await playDeck('B');
      }
    }
  }

  @override
  Future<void> playDeck(String deck) async {
    if (deck == 'A') {
      if (_playerA.state == PlayerState.paused) {
        await _playerA.resume();
      } else if (currentSong != null) {
        await _playSongInternalOnPlayer(_playerA, currentSong!);
      }
    } else {
      if (_playerB.state == PlayerState.paused) {
        await _playerB.resume();
      } else if (_nextPreparedSong != null) {
        await _playSongInternalOnPlayer(_playerB, _nextPreparedSong!);
      }
    }
  }

  @override
  Future<void> pauseDeck(String deck) async {
    if (deck == 'A') {
      await _playerA.pause();
    } else {
      await _playerB.pause();
    }
  }

  @override
  Future<void> cueDeck(String deck) async {
    if (deck == 'A') {
      await _playerA.pause();
      await _playerA.seek(Duration.zero);
    } else {
      await _playerB.pause();
      await _playerB.seek(Duration.zero);
    }
  }

  @override
  Future<void> loadDeckBSong(Song song) async {
    // El deck B es de audio; el video de YouTube no se puede cargar ahí.
    if (song.isYoutube) return;
    _nextPreparedSong = song;
    _nextPreparedSongController.add(_nextPreparedSong);
    if (_isDeckBPlaying) {
      await _playerB.stop();
    }
  }

  @override
  Future<void> triggerVinylBrake() async {
    if (_isVideoActive) return; // Efecto de los decks de audio.
    final targetPlayer = _activePlayer;
    final initialRate = _playbackRate;
    final steps = [0.75, 0.50, 0.25, 0.10, 0.05];
    for (final rate in steps) {
      try {
        await targetPlayer.setPlaybackRate(rate);
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 70));
    }
    await targetPlayer.pause();
    try {
      await targetPlayer.setPlaybackRate(initialRate);
    } catch (_) {}
  }

  @override
  Future<void> triggerDjSfx(String sfxType) async {
    final type = switch (sfxType.toLowerCase()) {
      'scratch' => DjSfxType.scratch,
      'drop' => DjSfxType.drop,
      _ => DjSfxType.airhorn,
    };
    await _sfxService.playSfx(type);
  }

  @override
  Future<void> toggleQuickLoop({int seconds = 4}) async {
    if (_isVideoActive) return; // El loop rápido es de los decks de audio.
    if (_isQuickLoopActive) {
      _isQuickLoopActive = false;
      _quickLoopStart = null;
      _isQuickLoopActiveController.add(false);
    } else {
      _isQuickLoopActive = true;
      _quickLoopDuration = Duration(seconds: seconds);
      final currentPos = await _activePlayer.getCurrentPosition();
      _quickLoopStart = currentPos ?? Duration.zero;
      _isQuickLoopActiveController.add(true);
    }
  }

  @override
  Future<void> playSong(Song song) async {
    try {
      _currentPlaylist = [song];
      _unshuffledPlaylist = [song];
      _currentIndex = 0;
      await _playIndex(0);
    } on Failure {
      rethrow; // Conserva el motivo real (p. ej. YoutubeFailure).
    } catch (e) {
      throw AudioPlaybackFailure(message: e.toString());
    }
  }

  @override
  Future<void> playPlaylist(List<Song> songs, {int initialIndex = 0}) async {
    if (songs.isEmpty) return;
    try {
      _unshuffledPlaylist = List.from(songs);
      final safeIndex = initialIndex.clamp(0, songs.length - 1);

      if (_isShuffle && songs.length > 1) {
        final pickedSong = songs[safeIndex];
        final remaining = List<Song>.from(songs)
          ..removeAt(safeIndex)
          ..shuffle();
        _currentPlaylist = [pickedSong, ...remaining];
        _currentIndex = 0;
      } else {
        _currentPlaylist = List.from(songs);
        _currentIndex = safeIndex;
      }

      await _playIndex(_currentIndex!);
    } on Failure {
      rethrow; // Conserva el motivo real (p. ej. YoutubeFailure).
    } catch (e) {
      throw AudioPlaybackFailure(message: e.toString());
    }
  }

  @override
  Future<void> pause() async {
    if (_isVideoActive) return _video.pause();
    await _activePlayer.pause();
    if (_isTransitioning) {
      await _standbyPlayer.pause();
    }
  }

  @override
  Future<void> resume() async {
    final index = _currentIndex;
    if (_finishedQueue && index != null) return _playIndex(index);
    if (_isVideoActive) return _video.resume();
    await _activePlayer.resume();
    if (_isTransitioning) {
      await _standbyPlayer.resume();
    }
  }

  @override
  Future<void> stop() async {
    _finishedQueue = false;
    _fadeTimer?.cancel();
    _isTransitioning = false;
    _deckAFadeFactor = 1.0;
    _deckBFadeFactor = 1.0;
    await Future.wait([_playerA.stop(), _playerB.stop(), _deactivateVideo()]);
  }

  @override
  Future<void> seek(Duration position) async {
    if (_isVideoActive) return _video.seek(position);
    await _activePlayer.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    if (_currentPlaylist.isEmpty) return;
    final nextIsYoutube = _peekNextSong()?.isYoutube ?? false;
    if (_isMixerEnabled &&
        !_isTransitioning &&
        !_isVideoActive &&
        !nextIsYoutube) {
      await _startAutomixCrossfade(customDurationSeconds: 2);
      return;
    }
    if (_currentIndex != null) {
      if (_currentIndex! + 1 < _currentPlaylist.length) {
        await _playIndex(_currentIndex! + 1);
      } else if (_loopMode == LoopMode.all) {
        if (_isShuffle && _currentPlaylist.length > 1) {
          _currentPlaylist.shuffle();
        }
        await _playIndex(0);
      }
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_currentPlaylist.isEmpty) return;
    if (_currentIndex != null && _currentIndex! > 0) {
      await _playIndex(_currentIndex! - 1);
    } else if (_loopMode == LoopMode.all && _currentPlaylist.isNotEmpty) {
      await _playIndex(_currentPlaylist.length - 1);
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    _masterVolume = volume.clamp(0.0, 1.0);
    await _applyVolumes();
    if (_isVideoActive) await _video.setVolume(_masterVolume);
  }

  @override
  Future<void> setShuffle(bool enabled) async {
    _isShuffle = enabled;
    if (enabled) {
      if (_currentPlaylist.length > 1) {
        if (_unshuffledPlaylist.isEmpty ||
            _unshuffledPlaylist.length != _currentPlaylist.length) {
          _unshuffledPlaylist = List.from(_currentPlaylist);
        }
        final current = currentSong;
        if (current != null) {
          final remaining =
              _currentPlaylist.where((s) => s.id != current.id).toList()
                ..shuffle();
          _currentPlaylist = [current, ...remaining];
          _currentIndex = 0;
          _currentIndexController.add(_currentIndex);
        } else {
          _currentPlaylist.shuffle();
          _currentIndex = 0;
          _currentIndexController.add(_currentIndex);
        }
      }
    } else {
      if (_unshuffledPlaylist.isNotEmpty &&
          _unshuffledPlaylist.length == _currentPlaylist.length) {
        final current = currentSong;
        _currentPlaylist = List.from(_unshuffledPlaylist);
        if (current != null) {
          final newIdx = _currentPlaylist.indexWhere((s) => s.id == current.id);
          _currentIndex = newIdx != -1 ? newIdx : 0;
          _currentIndexController.add(_currentIndex);
        }
      }
    }
    _updatePreparedSong();
  }

  @override
  Future<void> setLoop(bool enabled) async {
    await setLoopMode(enabled ? LoopMode.all : LoopMode.off);
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    _loopMode = mode;
    final releaseMode = mode == LoopMode.one
        ? ReleaseMode.loop
        : ReleaseMode.release;
    await Future.wait([
      _playerA.setReleaseMode(releaseMode),
      _playerB.setReleaseMode(releaseMode),
    ]);
    _updatePreparedSong();
  }

  @override
  Future<void> setRemainingRepeats(int count) async {
    _remainingRepeats = count.clamp(0, 99);
    _remainingRepeatsController.add(_remainingRepeats);
    _updatePreparedSong();
  }

  @override
  Future<void> scheduleQueueRepeat(int songId, int count) async {
    if (count <= 0) {
      _scheduledQueueRepeats.remove(songId);
    } else {
      _scheduledQueueRepeats[songId] = count;
    }
    _scheduledQueueRepeatsController.add(
      Map.unmodifiable(_scheduledQueueRepeats),
    );
    _updatePreparedSong();
  }

  @override
  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _currentPlaylist.length) return;
    final currentSong = this.currentSong;
    final song = _currentPlaylist.removeAt(oldIndex);
    final targetIndex = newIndex.clamp(0, _currentPlaylist.length);
    _currentPlaylist.insert(targetIndex, song);
    if (currentSong != null) {
      _currentIndex = _currentPlaylist.indexWhere(
        (s) => s.id == currentSong.id,
      );
      _currentIndexController.add(_currentIndex);
    }
    _updatePreparedSong();
  }

  @override
  void insertNextInQueue(Song song) {
    if (_currentPlaylist.isEmpty) {
      playSong(song);
      return;
    }
    final insertIndex =
        (_currentIndex != null &&
            _currentIndex! >= 0 &&
            _currentIndex! + 1 <= _currentPlaylist.length)
        ? _currentIndex! + 1
        : _currentPlaylist.length;
    _currentPlaylist.insert(insertIndex, song);
    _updatePreparedSong();
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _positionController.close();
    _durationController.close();
    _isPlayingController.close();
    _currentIndexController.close();
    _remainingRepeatsController.close();
    _scheduledQueueRepeatsController.close();
    _isMixerEnabledController.close();
    _crossfadeDurationController.close();
    _crossfaderPositionController.close();
    _playbackRateController.close();
    _nextPreparedSongController.close();
    _isDeckAPlayingController.close();
    _isDeckBPlayingController.close();
    _deckBPositionController.close();
    _deckBDurationController.close();
    _isQuickLoopActiveController.close();
    _deckAGainController.close();
    _deckBGainController.close();
    _sfxService.dispose();
    _playerA.dispose();
    _playerB.dispose();
  }
}
