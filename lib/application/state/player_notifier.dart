import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/errors/failures.dart';
import '../../core/services/media_notification_service.dart';
import '../../core/services/system_volume_service.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/audio_player_repository.dart';
import '../providers.dart';
import 'party_transport.dart';

import '../../presentation/widgets/cached_artwork_widget.dart';

class PlayerNotifier extends Notifier<PlaybackState> {
  late final AudioPlayerRepository _playerRepository;
  late final IMediaNotificationService _notificationService;
  late final ISystemVolumeService _systemVolumeService;
  final List<StreamSubscription> _subscriptions = [];

  /// Mientras hay una party activa, los controles van a la party.
  PartyTransport? partyTransport;

  /// Lo último enviado a la notificación nativa. Cada envío es un
  /// `startForegroundService`; repetirlos en ráfaga y luego detener el
  /// servicio hace que Android cierre la app
  /// (ForegroundServiceDidNotStartInTimeException).
  ({int songId, String title, bool isPlaying, int durationMs})?
  _shownNotification;

  /// Sube con cada pedido de actualizar la notificación. La portada tarda en
  /// cargar: si mientras tanto llegó otro pedido, el viejo se descarta para
  /// no dejar la notificación con un estado pasado (p. ej. "en pausa"
  /// mientras suena, y entonces sus botones hacen lo contrario).
  int _notificationRequest = 0;

  @override
  PlaybackState build() {
    _playerRepository = ref.watch(audioPlayerRepositoryProvider);
    _notificationService = ref.watch(mediaNotificationServiceProvider);
    _systemVolumeService = ref.watch(systemVolumeServiceProvider);
    _initStreams();
    _initNotificationActions();
    _initVolumeSync();
    _loadMixerPreferences();
    ref.onDispose(() {
      for (final sub in _subscriptions) {
        sub.cancel();
      }
      _stopNotification();
      _systemVolumeService.dispose();
    });
    return const PlaybackState();
  }

  void _initVolumeSync() {
    _systemVolumeService.initialize(
      onVolumeChanged: (vol) {
        state = state.copyWith(volume: vol.clamp(0.0, 1.0));
      },
    );
    _systemVolumeService.getVolume().then((vol) {
      if (vol != null) {
        state = state.copyWith(volume: vol.clamp(0.0, 1.0));
      }
    });
  }

  void _initNotificationActions() {
    _notificationService.initialize(
      onPrevious: skipToPrevious,
      onPlayPause: togglePlayPause,
      onPlay: () {
        if (!state.isPlaying) togglePlayPause();
      },
      onPause: () {
        if (state.isPlaying) togglePlayPause();
      },
      onSeek: (position) async {
        await seek(position);
        final song = state.currentSong;
        if (song != null) {
          _updateNotificationForSong(
            song,
            state.isPlaying,
            position: position,
            force: true,
          );
        }
      },
      onNext: skipToNext,
      onStop: () {
        _playerRepository.stop();
        // El servicio nativo ya se detuvo y es quien avisa: pedirle que se
        // detenga otra vez lo vuelve a arrancar y entra en bucle.
        _shownNotification = null;
        state = state.copyWith(
          isPlaying: false,
          processingState: PlayerProcessingState.idle,
        );
      },
    );
  }

  Future<void> _updateNotificationForSong(
    Song song,
    bool isPlaying, {
    Duration? position,
    bool force = false,
  }) async {
    final notification = (
      songId: song.id,
      title: song.title,
      isPlaying: isPlaying,
      durationMs: state.duration.inMilliseconds,
    );
    if (!force && notification == _shownNotification) return;
    _shownNotification = notification;
    final request = ++_notificationRequest;
    final shownPosition = position ?? state.position;

    final artworkBytes = await CachedArtworkWidget.getArtworkBytes(
      song.id,
      remoteUrl: song.artworkUrl,
    );
    if (request != _notificationRequest) return;
    await _notificationService.updateNotification(
      title: song.title,
      artist: song.artist,
      isPlaying: isPlaying,
      position: shownPosition,
      duration: state.duration,
      artworkBytes: artworkBytes,
    );
  }

  Future<void> _stopNotification() {
    _shownNotification = null;
    return _notificationService.stopNotification();
  }

  void _initStreams() {
    _subscriptions.add(
      _playerRepository.positionStream.listen((position) {
        state = state.copyWith(position: position);
      }),
    );

    _subscriptions.add(
      _playerRepository.durationStream.listen((duration) {
        if (duration != null) {
          state = state.copyWith(duration: duration);
          final song = state.currentSong;
          if (song != null) _updateNotificationForSong(song, state.isPlaying);
        }
      }),
    );

    _subscriptions.add(
      _playerRepository.isPlayingStream.listen((isPlaying) {
        state = state.copyWith(isPlaying: isPlaying);
        if (state.currentSong != null) {
          _updateNotificationForSong(state.currentSong!, isPlaying);
        }
      }),
    );

    _subscriptions.add(
      _playerRepository.currentIndexStream.listen((_) {
        final current = _playerRepository.currentSong;
        if (current != null) {
          state = state.copyWith(
            currentSong: current,
            queue: _playerRepository.currentPlaylist,
            currentSongRemainingRepeats:
                _playerRepository.currentSongRemainingRepeats,
            scheduledQueueRepeats: _playerRepository.scheduledQueueRepeats,
          );
          _updateNotificationForSong(current, state.isPlaying);
          _prefetchLyrics(current);
        }
      }),
    );

    _subscriptions.add(
      _playerRepository.remainingRepeatsStream.listen((repeats) {
        state = state.copyWith(currentSongRemainingRepeats: repeats);
      }),
    );

    _subscriptions.add(
      _playerRepository.scheduledQueueRepeatsStream.listen((scheduled) {
        state = state.copyWith(scheduledQueueRepeats: scheduled);
      }),
    );

    _subscriptions.add(
      _playerRepository.isMixerEnabledStream.listen((enabled) {
        state = state.copyWith(isMixerEnabled: enabled);
      }),
    );

    _subscriptions.add(
      _playerRepository.crossfadeDurationStream.listen((duration) {
        state = state.copyWith(crossfadeDurationSeconds: duration);
      }),
    );

    _subscriptions.add(
      _playerRepository.crossfaderPositionStream.listen((pos) {
        state = state.copyWith(crossfaderPosition: pos);
      }),
    );

    _subscriptions.add(
      _playerRepository.playbackRateStream.listen((rate) {
        state = state.copyWith(playbackRate: rate);
      }),
    );

    _subscriptions.add(
      _playerRepository.nextPreparedSongStream.listen((song) {
        state = state.copyWith(nextPreparedSong: song);
      }),
    );

    _subscriptions.add(
      _playerRepository.isDeckAPlayingStream.listen((playing) {
        state = state.copyWith(isDeckAPlaying: playing);
      }),
    );

    _subscriptions.add(
      _playerRepository.isDeckBPlayingStream.listen((playing) {
        state = state.copyWith(isDeckBPlaying: playing);
      }),
    );

    _subscriptions.add(
      _playerRepository.deckBPositionStream.listen((pos) {
        state = state.copyWith(deckBPosition: pos);
      }),
    );

    _subscriptions.add(
      _playerRepository.deckBDurationStream.listen((dur) {
        if (dur != null) {
          state = state.copyWith(deckBDuration: dur);
        }
      }),
    );

    _subscriptions.add(
      _playerRepository.isQuickLoopActiveStream.listen((active) {
        state = state.copyWith(isQuickLoopActive: active);
      }),
    );

    _subscriptions.add(
      _playerRepository.deckAGainStream.listen((gain) {
        state = state.copyWith(deckAGain: gain);
      }),
    );

    _subscriptions.add(
      _playerRepository.deckBGainStream.listen((gain) {
        state = state.copyWith(deckBGain: gain);
      }),
    );
  }

  void _prefetchLyrics(Song song) {
    try {
      ref.read(lyricsNotifierProvider.notifier).prefetchLyrics(song);
      final queue = state.queue;
      final currentIndex = queue.indexWhere((s) => s.id == song.id);
      if (currentIndex != -1 && currentIndex + 1 < queue.length) {
        final nextSong = queue[currentIndex + 1];
        ref.read(lyricsNotifierProvider.notifier).prefetchLyrics(nextSong);
      }
    } catch (_) {}
  }

  Future<void> playSong(Song song) async {
    state = state.copyWith(
      currentSong: song,
      processingState: PlayerProcessingState.loading,
      clearPlaybackError: true,
    );
    try {
      await _playerRepository.playSong(song);
      state = state.copyWith(
        processingState: PlayerProcessingState.ready,
        isPlaying: true,
        queue: _playerRepository.currentPlaylist,
      );
      await _updateNotificationForSong(song, true);
      _prefetchLyrics(song);
    } catch (error) {
      // Se pidió otra canción mientras esta cargaba: la nueva manda.
      if (error is YoutubeFailure && error.wasReplaced) return;
      debugPrint(
        '[Player] No se pudo reproducir ${song.id} (${song.source.name}): $error',
      );
      state = state.copyWith(
        processingState: PlayerProcessingState.idle,
        playbackError: _describePlaybackError(song, error),
      );
      await _stopNotification();
    }
  }

  Future<void> playPlaylist(List<Song> songs, {int initialIndex = 0}) async {
    if (songs.isEmpty) return;
    final song = songs[initialIndex.clamp(0, songs.length - 1)];
    state = state.copyWith(
      currentSong: song,
      processingState: PlayerProcessingState.loading,
      clearPlaybackError: true,
    );
    try {
      await _playerRepository.playPlaylist(songs, initialIndex: initialIndex);
      state = state.copyWith(
        processingState: PlayerProcessingState.ready,
        isPlaying: true,
        queue: _playerRepository.currentPlaylist,
      );
      await _updateNotificationForSong(song, true);
      _prefetchLyrics(song);
    } catch (error) {
      // Se pidió otra canción mientras esta cargaba: la nueva manda.
      if (error is YoutubeFailure && error.wasReplaced) return;
      debugPrint(
        '[Player] No se pudo reproducir ${song.id} (${song.source.name}): $error',
      );
      state = state.copyWith(
        processingState: PlayerProcessingState.idle,
        playbackError: _describePlaybackError(song, error),
      );
      await _stopNotification();
    }
  }

  String _describePlaybackError(Song song, Object error) {
    // El motivo real (p. ej. "el dueño no permite reproducirlo fuera de
    // YouTube") ayuda más que un genérico "revisa tu conexión".
    if (error is YoutubeFailure) {
      return 'No se pudo reproducir "${song.title}": ${error.message}';
    }
    if (song.isYoutube) {
      return 'No se pudo reproducir "${song.title}" desde YouTube. '
          'Revisa tu conexión o prueba con otro resultado.';
    }
    return 'No se pudo reproducir "${song.title}".';
  }

  Future<void> togglePlayPause() async {
    final party = partyTransport;
    if (party != null) return party.togglePlayPause();
    if (state.isPlaying) {
      await _playerRepository.pause();
    } else {
      await _playerRepository.resume();
    }
  }

  Future<void> stop() async {
    await _playerRepository.stop();
    await _stopNotification();
    state = state.copyWith(
      isPlaying: false,
      processingState: PlayerProcessingState.idle,
      position: Duration.zero,
    );
  }

  Future<void> seek(Duration position) async {
    final party = partyTransport;
    if (party != null) return party.seek(position);
    await _playerRepository.seek(position);
  }

  Future<void> skipToNext() async {
    final party = partyTransport;
    if (party != null) return party.skipToNext();
    await _playerRepository.skipToNext();
  }

  Future<void> skipToPrevious() async {
    final party = partyTransport;
    if (party != null) return party.skipToPrevious();
    await _playerRepository.skipToPrevious();
  }

  Future<void> toggleShuffle() async {
    await shuffleAndReorder();
  }

  Future<void> shuffleAndReorder() async {
    await _playerRepository.setShuffle(true);
    state = state.copyWith(
      isShuffleEnabled: true,
      queue: List<Song>.from(_playerRepository.currentPlaylist),
    );
  }

  Future<void> setShuffle(bool enabled) async {
    await _playerRepository.setShuffle(enabled);
    state = state.copyWith(
      isShuffleEnabled: enabled,
      queue: List<Song>.from(_playerRepository.currentPlaylist),
    );
  }

  Future<void> cycleLoopMode() async {
    final nextMode = switch (state.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await _playerRepository.setLoopMode(nextMode);
    state = state.copyWith(loopMode: nextMode);
  }

  Future<void> toggleLoop() async {
    await cycleLoopMode();
  }

  Future<void> setSongRemainingRepeats(int count) async {
    final sanitized = count <= 0 ? 0 : count.clamp(2, 10);
    await _playerRepository.setRemainingRepeats(sanitized);
    state = state.copyWith(currentSongRemainingRepeats: sanitized);
  }

  Future<void> scheduleQueueRepeat(int songId, int count) async {
    final sanitized = count <= 0 ? 0 : count.clamp(2, 10);
    await _playerRepository.scheduleQueueRepeat(songId, sanitized);
    final updated = Map<int, int>.from(state.scheduledQueueRepeats);
    if (sanitized <= 0) {
      updated.remove(songId);
    } else {
      updated[songId] = sanitized;
    }
    state = state.copyWith(scheduledQueueRepeats: updated);
  }

  void reorderQueue(int oldIndex, int newIndex) {
    _playerRepository.reorderQueue(oldIndex, newIndex);
    state = state.copyWith(
      queue: List<Song>.from(_playerRepository.currentPlaylist),
    );
  }

  void insertNextInQueue(Song song) {
    _playerRepository.insertNextInQueue(song);
    state = state.copyWith(
      queue: List<Song>.from(_playerRepository.currentPlaylist),
    );
  }

  double _lastNonZeroVolume = 0.7;

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    if (clamped > 0.0) {
      _lastNonZeroVolume = clamped;
    }
    state = state.copyWith(volume: clamped);
    await _systemVolumeService.setVolume(clamped);
    // Asegurar que la ganancia interna de audio se mantenga al máximo en Android
    // para que el volumen físico del sistema gobierne la amplitud del sonido
    await _playerRepository.setVolume(1.0);
  }

  Future<void> toggleMute() async {
    if (state.volume > 0.0) {
      _lastNonZeroVolume = state.volume;
      await setVolume(0.0);
    } else {
      await setVolume(_lastNonZeroVolume > 0.0 ? _lastNonZeroVolume : 0.7);
    }
  }

  void updateSongInPlayback(Song updatedSong) {
    var changed = false;
    var newCurrent = state.currentSong;
    if (state.currentSong?.id == updatedSong.id) {
      newCurrent = updatedSong;
      changed = true;
    }
    final newQueue = state.queue
        .map((s) => s.id == updatedSong.id ? updatedSong : s)
        .toList();
    if (changed || newQueue != state.queue) {
      state = state.copyWith(currentSong: newCurrent, queue: newQueue);
      if (newCurrent != null) {
        _updateNotificationForSong(newCurrent, state.isPlaying);
      }
    }
  }

  // Métodos de Control DJ & Mezclador (Crossfade / Pitch / Quick Mix)
  void _loadMixerPreferences() {
    SharedPreferences.getInstance()
        .then((prefs) {
          final isEnabled = prefs.getBool('aura_mixer_enabled') ?? false;
          final crossfade = prefs.getInt('aura_crossfade_duration') ?? 4;
          setMixerEnabled(isEnabled);
          setCrossfadeDuration(crossfade);
        })
        .catchError((_) {});
  }

  Future<void> toggleMixerEnabled() async {
    await setMixerEnabled(!state.isMixerEnabled);
  }

  Future<void> setMixerEnabled(bool enabled) async {
    state = state.copyWith(isMixerEnabled: enabled);
    await _playerRepository.setMixerEnabled(enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('aura_mixer_enabled', enabled);
    } catch (_) {}
  }

  Future<void> setCrossfadeDuration(int seconds) async {
    final clamped = seconds.clamp(1, 12);
    state = state.copyWith(crossfadeDurationSeconds: clamped);
    await _playerRepository.setCrossfadeDuration(clamped);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('aura_crossfade_duration', clamped);
    } catch (_) {}
  }

  Future<void> setCrossfaderPosition(double position) async {
    final clamped = position.clamp(-1.0, 1.0);
    state = state.copyWith(crossfaderPosition: clamped);
    await _playerRepository.setCrossfaderPosition(clamped);
  }

  Future<void> triggerQuickTransition() async {
    await _playerRepository.triggerQuickTransition();
  }

  Future<void> setPlaybackRate(double rate) async {
    final clamped = rate.clamp(0.5, 2.0);
    state = state.copyWith(playbackRate: clamped);
    await _playerRepository.setPlaybackRate(clamped);
  }

  Future<void> toggleDeckPlayback(String deck) async {
    await _playerRepository.toggleDeckPlayback(deck);
  }

  Future<void> cueDeck(String deck) async {
    await _playerRepository.cueDeck(deck);
  }

  Future<void> setDeckGain(String deck, double gain) async {
    final clamped = gain.clamp(0.0, 1.0);
    if (deck == 'A') {
      state = state.copyWith(deckAGain: clamped);
    } else {
      state = state.copyWith(deckBGain: clamped);
    }
    await _playerRepository.setDeckGain(deck, clamped);
  }

  Future<void> loadDeckBSong(Song song) async {
    state = state.copyWith(nextPreparedSong: song);
    await _playerRepository.loadDeckBSong(song);
  }

  Future<void> triggerVinylBrake() async {
    await _playerRepository.triggerVinylBrake();
  }

  Future<void> triggerDjSfx(String sfxType) async {
    await _playerRepository.triggerDjSfx(sfxType);
  }

  Future<void> toggleQuickLoop({int seconds = 4}) async {
    await _playerRepository.toggleQuickLoop(seconds: seconds);
  }
}
