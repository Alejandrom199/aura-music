import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../core/errors/failures.dart';

/// Reproduce canciones de YouTube con el reproductor oficial (IFrame).
///
/// Se usa el reproductor oficial porque YouTube bloquea la descarga directa
/// del audio de la mayoría de videos musicales. Exige que el video se vea
/// (mínimo 200x200 px): la vista la pone `YoutubePlayerHost`, que debe estar
/// montada para que los comandos se ejecuten.
abstract class YoutubeVideoPlayer {
  /// Carga y reproduce [videoId]. Completa cuando empieza a sonar.
  /// Lanza [YoutubeFailure] si el video no se puede reproducir incrustado.
  Future<void> play(String videoId);

  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> seek(Duration position);

  /// [volume] de 0.0 a 1.0.
  Future<void> setVolume(double volume);
  Future<void> setPlaybackRate(double rate);

  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<bool> get isPlayingStream;

  /// Emite cuando el video actual termina.
  Stream<void> get completedStream;

  void dispose();
}

class YoutubeVideoPlayerImpl implements YoutubeVideoPlayer {
  /// Tiempo máximo para que un video empiece a sonar (incluye montar la vista).
  static const Duration _startTimeout = Duration(seconds: 25);

  /// Al apagar la pantalla, YouTube pausa el video porque la página queda
  /// oculta. MainActivity la vuelve a marcar visible en el mismo instante;
  /// si YouTube igual alcanzó a pausar, aquí se reanuda. Va en contra de las
  /// políticas de YouTube para reproductores incrustados; para quitarlo,
  /// borrar esto y el bloque de visibilidad de MainActivity.
  static const Duration _backgroundResumeDelay = Duration(milliseconds: 400);
  static const int _maxBackgroundResumeAttempts = 3;

  final YoutubePlayerController controller;

  final _durationController = StreamController<Duration>.broadcast();
  final _isPlayingController = StreamController<bool>.broadcast();
  final _completedController = StreamController<void>.broadcast();
  late final StreamSubscription<YoutubePlayerValue> _valueSubscription;

  PlayerState _lastState = PlayerState.unknown;
  String? _lastQuality;
  Duration _lastDuration = Duration.zero;

  /// Último error visto. El reproductor repite el error del video anterior
  /// en cada actualización (calidad, metadatos) hasta que cambia de estado:
  /// solo un error NUEVO significa que falló el video pedido.
  YoutubeError _lastError = YoutubeError.none;

  /// El `play` en curso: se completa al empezar a sonar o con el error.
  Completer<void>? _pendingStart;

  /// Video del `play` en curso, para pedirlo otra vez si falla al cargar.
  String? _pendingVideoId;

  /// Ya se reintentó el `play` en curso (solo se reintenta una vez).
  bool _retriedPendingStart = false;

  /// La última orden fue reproducir (no pausar ni detener).
  bool _shouldBePlaying = false;
  int _backgroundResumeAttempts = 0;

  YoutubeVideoPlayerImpl(this.controller) {
    _valueSubscription = controller.stream.listen(_onValue);
  }

  void _onValue(YoutubePlayerValue value) {
    final error = value.error;
    if (error != _lastError) {
      _lastError = error;
      if (error != YoutubeError.none) {
        debugPrint('[YouTube] error del reproductor: $error');
        if (!_retryPendingStart(error)) _failPendingStart(error);
      }
    }

    // Sirve para comprobar el modo ahorro de datos (debería ser 'tiny').
    if (value.playbackQuality != null &&
        value.playbackQuality != _lastQuality) {
      _lastQuality = value.playbackQuality;
      debugPrint('[YouTube] calidad de video: $_lastQuality');
    }

    final duration = value.metaData.duration;
    if (duration > Duration.zero && duration != _lastDuration) {
      _lastDuration = duration;
      _durationController.add(duration);
    }

    final state = value.playerState;
    if (state == _lastState) return;
    _lastState = state;

    if (state == PlayerState.paused && _shouldResumeInBackground()) {
      // Sin avisar "pausado": la notificación y la UI no parpadean.
      _scheduleBackgroundResume();
      return;
    }

    _isPlayingController.add(state == PlayerState.playing);
    if (state == PlayerState.playing) {
      _backgroundResumeAttempts = 0;
      _completePendingStart();
    } else if (state == PlayerState.ended) {
      _shouldBePlaying = false;
      _completedController.add(null);
    }
  }

  bool _shouldResumeInBackground() {
    final isInBackground =
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;
    return isInBackground &&
        _shouldBePlaying &&
        _backgroundResumeAttempts < _maxBackgroundResumeAttempts;
  }

  void _scheduleBackgroundResume() {
    _backgroundResumeAttempts++;
    debugPrint(
      '[YouTube] pausado en segundo plano; reanudando (intento $_backgroundResumeAttempts)',
    );
    Future<void>.delayed(_backgroundResumeDelay, () {
      if (_shouldBePlaying && _lastState == PlayerState.paused) {
        controller.playVideo();
      }
    });
  }

  /// "Parámetro inválido" llega a veces con un video válido, sobre todo en el
  /// primer video después de abrir la app: al pedirlo otra vez, suena. Se
  /// reintenta una vez; los demás errores (no embebible, no existe) son del
  /// video y se avisan de inmediato.
  bool _retryPendingStart(YoutubeError error) {
    final videoId = _pendingVideoId;
    if (error != YoutubeError.invalidParam ||
        _pendingStart == null ||
        videoId == null ||
        _retriedPendingStart) {
      return false;
    }
    _retriedPendingStart = true;
    debugPrint('[YouTube] reintentando $videoId');
    // _lastError se deja igual: el reproductor repite el error en cada
    // actualización y no debe contarse como un fallo del reintento. Si el
    // reintento tampoco arranca, avisa el tiempo límite de [play].
    _lastState = PlayerState.unknown;
    controller.loadVideoById(videoId: videoId);
    return true;
  }

  void _completePendingStart() {
    final pending = _pendingStart;
    _pendingStart = null;
    if (pending != null && !pending.isCompleted) pending.complete();
  }

  void _failPendingStart(YoutubeError error) {
    final pending = _pendingStart;
    _pendingStart = null;
    if (pending == null || pending.isCompleted) return;
    pending.completeError(YoutubeFailure(message: _describe(error)));
  }

  static String _describe(YoutubeError error) {
    return switch (error) {
      YoutubeError.notEmbeddable ||
      YoutubeError.sameAsNotEmbeddable ||
      YoutubeError.sameAsNotEmbeddable2 =>
        'El dueño del video no permite reproducirlo fuera de YouTube.',
      YoutubeError.videoNotFound ||
      YoutubeError.cannotFindVideo => 'El video ya no está disponible.',
      _ => 'YouTube no pudo reproducir el video ($error).',
    };
  }

  @override
  Future<void> play(String videoId) async {
    // Un play nuevo reemplaza al anterior que todavía no arrancaba: no es
    // un error de ese video, así que no se le avisa al usuario.
    final replaced = _pendingStart;
    _pendingStart = null;
    if (replaced != null && !replaced.isCompleted) {
      replaced.completeError(
        const YoutubeFailure(
          message: 'Reemplazado por otra canción.',
          code: YoutubeFailure.replacedCode,
        ),
      );
    }
    final pending = Completer<void>();
    _pendingStart = pending;
    _pendingVideoId = videoId;
    _retriedPendingStart = false;
    _shouldBePlaying = true;
    _backgroundResumeAttempts = 0;
    _lastState = PlayerState.unknown;
    _lastDuration = Duration.zero;
    // El error que quede del video anterior no cuenta para este.
    _lastError = controller.value.error;

    await controller.loadVideoById(videoId: videoId);
    return pending.future.timeout(
      _startTimeout,
      onTimeout: () {
        if (identical(_pendingStart, pending)) _pendingStart = null;
        throw const YoutubeFailure(
          message: 'El video de YouTube tardó demasiado en empezar.',
        );
      },
    );
  }

  @override
  Future<void> pause() {
    _shouldBePlaying = false;
    return controller.pauseVideo();
  }

  @override
  Future<void> resume() {
    _shouldBePlaying = true;
    _backgroundResumeAttempts = 0;
    return controller.playVideo();
  }

  @override
  Future<void> stop() {
    _shouldBePlaying = false;
    _pendingStart = null;
    return controller.stopVideo();
  }

  @override
  Future<void> seek(Duration position) => controller.seekTo(
    seconds: position.inMilliseconds / 1000,
    allowSeekAhead: true,
  );

  @override
  Future<void> setVolume(double volume) =>
      controller.setVolume((volume.clamp(0.0, 1.0) * 100).round());

  @override
  Future<void> setPlaybackRate(double rate) => controller.setPlaybackRate(rate);

  @override
  Stream<Duration> get positionStream =>
      controller.videoStateStream.map((state) => state.position);

  @override
  Stream<Duration> get durationStream => _durationController.stream;

  @override
  Stream<bool> get isPlayingStream => _isPlayingController.stream;

  @override
  Stream<void> get completedStream => _completedController.stream;

  @override
  void dispose() {
    _valueSubscription.cancel();
    _durationController.close();
    _isPlayingController.close();
    _completedController.close();
    controller.close();
  }
}
