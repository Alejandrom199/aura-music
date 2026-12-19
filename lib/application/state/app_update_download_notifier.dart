import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ota_update/ota_update.dart';

import '../../domain/entities/app_release.dart';

/// En qué va la descarga de una versión nueva.
enum AppUpdateDownloadPhase { idle, downloading, installing, failed }

class AppUpdateDownloadState {
  final AppUpdateDownloadPhase phase;
  final AppRelease? release;

  /// De 0 a 1; null mientras no se sabe cuánto falta.
  final double? progress;
  final String? error;

  const AppUpdateDownloadState({
    this.phase = AppUpdateDownloadPhase.idle,
    this.release,
    this.progress,
    this.error,
  });

  bool get isActive =>
      phase == AppUpdateDownloadPhase.downloading ||
      phase == AppUpdateDownloadPhase.installing;
}

/// Baja el APK nuevo y abre el instalador de Android.
///
/// Vive fuera del diálogo para que la descarga siga aunque el usuario lo
/// cierre y siga usando la app (o la deje en segundo plano).
class AppUpdateDownloadNotifier extends Notifier<AppUpdateDownloadState> {
  StreamSubscription<OtaEvent>? _subscription;

  @override
  AppUpdateDownloadState build() {
    ref.onDispose(() => _subscription?.cancel());
    return const AppUpdateDownloadState();
  }

  /// Empieza a bajar [release]. Si ya hay una descarga en curso, no hace nada.
  void start(AppRelease release) {
    if (state.isActive) return;
    _subscription?.cancel();
    state = AppUpdateDownloadState(
      phase: AppUpdateDownloadPhase.downloading,
      release: release,
    );
    try {
      _subscription = OtaUpdate()
          .execute(
            release.apkUrl,
            destinationFilename: 'aura-music-${release.version}.apk',
          )
          .listen(
            _onEvent,
            onError: (Object _) => _fail('No se pudo descargar la versión.'),
          );
    } catch (_) {
      _fail('No se pudo descargar la versión.');
    }
  }

  /// Vuelve a intentar la última versión que falló.
  void retry() {
    final release = state.release;
    if (release != null) start(release);
  }

  /// Olvida el error (el usuario cerró el aviso).
  void dismissError() {
    if (state.phase == AppUpdateDownloadPhase.failed) {
      state = const AppUpdateDownloadState();
    }
  }

  void _onEvent(OtaEvent event) {
    switch (event.status) {
      case OtaStatus.DOWNLOADING:
        final percent = double.tryParse(event.value ?? '');
        state = AppUpdateDownloadState(
          phase: AppUpdateDownloadPhase.downloading,
          release: state.release,
          progress: percent == null ? null : percent / 100,
        );
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
        // El instalador de Android ya está en pantalla.
        state = AppUpdateDownloadState(
          phase: AppUpdateDownloadPhase.installing,
          release: state.release,
          progress: 1,
        );
      case OtaStatus.ALREADY_RUNNING_ERROR:
        _fail('Ya se está descargando.');
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _fail('Permite instalar aplicaciones desde Aura e inténtalo otra vez.');
      default:
        _fail('No se pudo descargar la versión.');
    }
  }

  void _fail(String message) {
    state = AppUpdateDownloadState(
      phase: AppUpdateDownloadPhase.failed,
      release: state.release,
      error: message,
    );
  }
}
