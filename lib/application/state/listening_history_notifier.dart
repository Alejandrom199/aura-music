import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/song_model.dart';
import '../../domain/entities/listening_history.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/song.dart';
import '../providers.dart';

/// Lleva el historial de escucha: mira el reproductor y, cuando una canción
/// suena el tiempo suficiente (R-H1), le suma una escucha. Se guarda en el
/// teléfono.
///
/// Tiene que estar vivo mientras corre la app (lo mantiene `main.dart`).
class ListeningHistoryNotifier extends Notifier<ListeningHistory> {
  static const String prefsKey = 'listening_history';

  /// Un salto de posición mayor no es reproducción sino un adelanto (seek),
  /// y no suma tiempo escuchado.
  static const Duration _maxPlaybackStep = Duration(seconds: 2);

  /// Volver al principio desde más allá de esto es empezar de nuevo
  /// (repetir), y cuenta como otra escucha.
  static const Duration _restartFrom = Duration(seconds: 10);
  static const Duration _restartTo = Duration(seconds: 2);

  /// Canción que está sonando ahora y cuánto se escuchó de verdad.
  String? _sessionKey;
  Duration _listened = Duration.zero;
  Duration _lastPosition = Duration.zero;
  bool _counted = false;

  @override
  ListeningHistory build() {
    _load();
    ref.listen(playerNotifierProvider, (_, player) => _onPlayer(player));
    return const ListeningHistory();
  }

  void _onPlayer(PlaybackState player) {
    final song = player.currentSong;
    if (song == null) return;

    final key = ListeningHistory.keyOf(song);
    final position = player.position;
    final restarted = _lastPosition > _restartFrom && position < _restartTo;
    if (key != _sessionKey || restarted) {
      _sessionKey = key;
      _listened = Duration.zero;
      _counted = false;
      _lastPosition = position;
      return;
    }

    final step = position - _lastPosition;
    _lastPosition = position;
    if (!player.isPlaying || step <= Duration.zero || step > _maxPlaybackStep) {
      return;
    }
    _listened += step;

    final duration = player.duration > Duration.zero
        ? player.duration
        : song.duration;
    if (!_counted && ListeningHistory.countsAsPlay(_listened, duration)) {
      _counted = true;
      recordPlay(song);
    }
  }

  /// Suma una escucha de [song] ahora. Público para las pruebas.
  Future<void> recordPlay(Song song, {DateTime? at}) async {
    state = state.recordPlay(song, at ?? DateTime.now());
    await _persist();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || !ref.mounted) return;
      final loaded = (jsonDecode(raw) as List)
          .cast<Map<String, dynamic>>()
          .map(_fromJson)
          .toList();
      // Si mientras cargaba ya se registró una escucha, se suma encima.
      var history = ListeningHistory(loaded);
      for (final record in state.records.reversed) {
        history = history.recordPlay(record.song, record.lastPlayedAt);
      }
      state = history;
    } catch (error) {
      // Datos dañados: se empieza de cero en vez de romper el inicio.
      debugPrint('[Historial] No se pudo leer: $error');
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      prefsKey,
      jsonEncode(state.records.map(_toJson).toList()),
    );
  }

  static Map<String, dynamic> _toJson(PlayRecord r) => {
    'song': LocalSongModel.fromEntity(r.song).toJson(),
    'playCount': r.playCount,
    'lastPlayedAt': r.lastPlayedAt.toIso8601String(),
  };

  static PlayRecord _fromJson(Map<String, dynamic> json) => PlayRecord(
    song: LocalSongModel.fromJson(
      Map<String, dynamic>.from(json['song'] as Map),
    ),
    playCount: json['playCount'] as int,
    lastPlayedAt: DateTime.parse(json['lastPlayedAt'] as String),
  );
}
