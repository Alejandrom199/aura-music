import 'dart:io';
import 'package:flutter/services.dart';

abstract class IMediaNotificationService {
  void initialize({
    required void Function() onPrevious,
    required void Function() onPlayPause,
    required void Function() onNext,
    required void Function() onStop,
  });
  Future<void> updateNotification({
    required String title,
    required String artist,
    required bool isPlaying,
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
  void Function()? _onNext;
  void Function()? _onStop;
  bool _isInitialized = false;

  @override
  void initialize({
    required void Function() onPrevious,
    required void Function() onPlayPause,
    required void Function() onNext,
    required void Function() onStop,
  }) {
    _onPrevious = onPrevious;
    _onPlayPause = onPlayPause;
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
        final action = call.arguments as String?;
        switch (action) {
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
    Uint8List? artworkBytes,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('updateNotification', {
        'title': title,
        'artist': artist,
        'isPlaying': isPlaying,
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
