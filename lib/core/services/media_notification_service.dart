import 'dart:io';
import 'package:flutter/services.dart';

abstract class IMediaNotificationService {
  void initialize({
    required void Function() onPrevious,
    required void Function() onPlayPause,
    required void Function() onPlay,
    required void Function() onPause,
    required void Function(Duration position) onSeek,
    required void Function() onNext,
    required void Function() onStop,
  });

  /// [position] y [duration] arman la barra para adelantar de la
  /// notificación y la pantalla de bloqueo.
  Future<void> updateNotification({
    required String title,
    required String artist,
    required bool isPlaying,
    required Duration position,
    required Duration duration,
    Uint8List? artworkBytes,
  });
  Future<void> stopNotification();
}

class MediaNotificationServiceImpl implements IMediaNotificationService {
  static const MethodChannel _channel = MethodChannel(
    'com.app.musicplayer/media_notification',
  );

  void Function()? _onPrevious;
  void Function()? _onPlayPause;
  void Function()? _onPlay;
  void Function()? _onPause;
  void Function(Duration position)? _onSeek;
  void Function()? _onNext;
  void Function()? _onStop;
  bool _isInitialized = false;

  @override
  void initialize({
    required void Function() onPrevious,
    required void Function() onPlayPause,
    required void Function() onPlay,
    required void Function() onPause,
    required void Function(Duration position) onSeek,
    required void Function() onNext,
    required void Function() onStop,
  }) {
    _onPrevious = onPrevious;
    _onPlayPause = onPlayPause;
    _onPlay = onPlay;
    _onPause = onPause;
    _onSeek = onSeek;
    _onNext = onNext;
    _onStop = onStop;

    if (!_isInitialized) {
      _channel.setMethodCallHandler(_handleMethodCall);
      _isInitialized = true;
    }
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onAction':
        final action = call.arguments as String? ?? '';
        if (action.startsWith('seek:')) {
          final ms = int.tryParse(action.substring('seek:'.length));
          if (ms != null) _onSeek?.call(Duration(milliseconds: ms));
          break;
        }
        switch (action) {
          case 'play':
            _onPlay?.call();
            break;
          case 'pause':
            _onPause?.call();
            break;
          case 'previous':
            _onPrevious?.call();
            break;
          case 'play_pause':
            _onPlayPause?.call();
            break;
          case 'next':
            _onNext?.call();
            break;
          case 'stop':
            _onStop?.call();
            break;
        }
        break;
    }
  }

  @override
  Future<void> updateNotification({
    required String title,
    required String artist,
    required bool isPlaying,
    required Duration position,
    required Duration duration,
    Uint8List? artworkBytes,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('updateNotification', {
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
        'positionMs': position.inMilliseconds,
        'durationMs': duration.inMilliseconds,
        'artworkBytes': artworkBytes,
      });
    } catch (_) {
      // Manejo silencioso en plataformas que no lo soporten
    }
  }

  @override
  Future<void> stopNotification() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopNotification');
    } catch (_) {
      // Manejo silencioso
    }
  }
}
