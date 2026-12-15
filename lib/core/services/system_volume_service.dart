import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract class ISystemVolumeService {
  void initialize({required void Function(double volume) onVolumeChanged});
  Future<double?> getVolume();
  Future<void> setVolume(double volume);
  void dispose();
}

class SystemVolumeServiceImpl implements ISystemVolumeService {
  static const MethodChannel _channel = MethodChannel(
    'com.app.musicplayer/volume',
  );

  void Function(double volume)? _onVolumeChanged;
  bool _isInitialized = false;

  bool get _isSupported {
    if (kIsWeb) return false;
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

  @override
  void initialize({required void Function(double volume) onVolumeChanged}) {
    _onVolumeChanged = onVolumeChanged;
    if (!_isInitialized) {
      if (_isSupported) {
        _channel.setMethodCallHandler(_handleMethodCall);
      }
      _isInitialized = true;
    }
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onVolumeChanged') {
      final vol = call.arguments;
      if (vol is num) {
        _onVolumeChanged?.call(vol.toDouble());
      }
    }
  }

  @override
  Future<double?> getVolume() async {
    if (!_isSupported) return null;
    try {
      final vol = await _channel.invokeMethod<num>('getVolume');
      return vol?.toDouble();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod('setVolume', {'volume': volume});
    } catch (_) {}
  }

  @override
  void dispose() {
    _onVolumeChanged = null;
    if (_isInitialized) {
      if (_isSupported) {
        _channel.setMethodCallHandler(null);
      }
      _isInitialized = false;
    }
  }
}
