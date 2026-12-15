import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/youtube_remote_datasource.dart';
import '../../domain/entities/party.dart';
import '../../domain/entities/song.dart';
import '../providers.dart';
import 'party_session_state.dart';
import 'party_transport.dart';

/// Hace sonar en este teléfono lo que dice la party.
///
/// - Cambia de canción cuando cambia en la party y salta a la posición
///   esperada (regla R5) usando la hora del servidor.
/// - Cada [_tick] corrige si el reproductor se desfasó más de [_maxDrift].
/// - Cuando la canción llega a su fin pide "siguiente"; el servidor evita
///   el salto doble si varios teléfonos lo piden a la vez (regla R4).
/// - Mientras dura la party, los controles del reproductor (incluida la
///   notificación) mandan la orden a la party ([PartyTransport]).
class PartySyncController implements PartyTransport {
  static const Duration _tick = Duration(seconds: 2);
  static const Duration _maxDrift = Duration(milliseconds: 1500);

  final Ref _ref;
  Timer? _timer;
  bool _isActive = false;
  bool _isApplying = false;

  String? _loadedItemId;
  String? _skipRequestedForItemId;

  PartySyncController(this._ref) {
    _ref.listen<PartySessionState>(
      partySessionNotifierProvider,
      (_, next) => _onSessionChanged(next),
      fireImmediately: true,
    );
    _ref.onDispose(_stop);
  }

  /// La diferencia de reloj la mide PartySessionNotifier al entrar.
  DateTime get _serverNow => _ref.read(partySessionNotifierProvider).serverNow;

  void _onSessionChanged(PartySessionState session) {
    if (session.isInParty && !_isActive) {
      _start();
    } else if (!session.isInParty && _isActive) {
      _stop();
      _ref.read(playerNotifierProvider.notifier).stop();
      return;
    }
    if (_isActive) _apply();
  }

  void _start() {
    _isActive = true;
    _ref.read(playerNotifierProvider.notifier).partyTransport = this;
    _timer = Timer.periodic(_tick, (_) => _apply());
  }

  void _stop() {
    _isActive = false;
    _timer?.cancel();
    _timer = null;
    _loadedItemId = null;
    _skipRequestedForItemId = null;
    final player = _ref.read(playerNotifierProvider.notifier);
    if (identical(player.partyTransport, this)) player.partyTransport = null;
  }

  Future<void> _apply() async {
    if (!_isActive || _isApplying) return;
    _isApplying = true;
    try {
      await _applyPartyState(_ref.read(partySessionNotifierProvider));
    } catch (e) {
      debugPrint('[PartySync] Error aplicando la party: $e');
    } finally {
      _isApplying = false;
    }
  }

  Future<void> _applyPartyState(PartySessionState session) async {
    final item = session.currentItem;
    final playback = session.playback;
    final player = _ref.read(playerNotifierProvider.notifier);
    final repository = _ref.read(audioPlayerRepositoryProvider);
    final local = _ref.read(playerNotifierProvider);

    if (item == null || playback == null) {
      if (_loadedItemId != null && local.isPlaying) await repository.pause();
      return;
    }

    final expected = playback.expectedPositionAt(_serverNow);

    // Fin de la canción: pedir la siguiente (una vez por canción).
    final duration = item.durationMs > 0
        ? Duration(milliseconds: item.durationMs)
        : local.duration;
    if (playback.isPlaying &&
        duration > Duration.zero &&
        expected >= duration &&
        _skipRequestedForItemId != item.id) {
      _skipRequestedForItemId = item.id;
      await _ref
          .read(partySessionNotifierProvider.notifier)
          .advanceAfterSongEnded();
      return;
    }

    if (item.id != _loadedItemId) {
      _loadedItemId = item.id;
      await player.playSong(_songFor(item));
      // Cargar el video toma tiempo: recalcular dónde debería ir ahora.
      final now = _ref.read(partySessionNotifierProvider).playback;
      await repository.seek((now ?? playback).expectedPositionAt(_serverNow));
      if (!(now ?? playback).isPlaying) await repository.pause();
      return;
    }

    if (playback.isPlaying != local.isPlaying) {
      playback.isPlaying ? await repository.resume() : await repository.pause();
    }
    final drift = (local.position - expected).abs();
    if (drift > _maxDrift) await repository.seek(expected);
  }

  static Song _songFor(PartyQueueItem item) => Song(
    id: YoutubeSongMapper.idFor(item.youtubeId),
    title: item.title,
    artist: item.artist,
    album: 'YouTube',
    uri: 'https://www.youtube.com/watch?v=${item.youtubeId}',
    durationMs: item.durationMs,
    source: SongSource.youtube,
    youtubeId: item.youtubeId,
    artworkUrl: item.artworkUrl,
  );

  // ---------------------------------------------------------------------------
  // PartyTransport: los controles del teléfono mandan la orden a la party.
  // ---------------------------------------------------------------------------

  PartySessionState get _session => _ref.read(partySessionNotifierProvider);

  @override
  Future<void> togglePlayPause() {
    final local = _ref.read(playerNotifierProvider);
    return _ref
        .read(partySessionNotifierProvider.notifier)
        .setPlayback(
          isPlaying: !(_session.playback?.isPlaying ?? false),
          position: local.position,
        );
  }

  @override
  Future<void> skipToNext() =>
      _ref.read(partySessionNotifierProvider.notifier).voteSkip();

  @override
  Future<void> skipToPrevious() =>
      _ref.read(partySessionNotifierProvider.notifier).previous();

  @override
  Future<void> seek(Duration position) => _ref
      .read(partySessionNotifierProvider.notifier)
      .setPlayback(
        isPlaying: _session.playback?.isPlaying ?? true,
        position: position,
      );
}
