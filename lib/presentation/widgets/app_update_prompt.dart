import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ota_update/ota_update.dart';

import '../../application/providers.dart';
import '../../domain/entities/app_release.dart';

/// Aviso de versión nueva: se revisa una vez al abrir la app. Si el usuario
/// acepta, se baja el APK y se abre el instalador de Android (Android
/// siempre pide confirmar; la primera vez, además, permitir instalar
/// aplicaciones desde Aura).
class AppUpdatePrompt {
  static bool _checkedThisSession = false;

  static Future<void> checkOnce(BuildContext context, WidgetRef ref) async {
    if (_checkedThisSession) return;
    _checkedThisSession = true;
    final release = await ref.read(appUpdateCheckerProvider).availableUpdate();
    if (release == null || !context.mounted) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => _UpdateAvailableDialog(release: release),
    );
    if (accepted != true || !context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DownloadDialog(release: release),
    );
  }
}

class _UpdateAvailableDialog extends StatelessWidget {
  final AppRelease release;

  const _UpdateAvailableDialog({required this.release});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Versión ${release.version} disponible'),
      content: SingleChildScrollView(
        child: Text(
          release.notes.isEmpty
              ? 'Hay una versión nueva de Aura Music.'
              : release.notes,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Luego'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Actualizar'),
        ),
      ],
    );
  }
}

class _DownloadDialog extends StatefulWidget {
  final AppRelease release;

  const _DownloadDialog({required this.release});

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    setState(() {
      _progress = null;
      _error = null;
    });
    try {
      OtaUpdate()
          .execute(
            widget.release.apkUrl,
            destinationFilename: 'aura-music-${widget.release.version}.apk',
          )
          .listen(_onEvent, onError: (Object e) => _fail('$e'));
    } catch (e) {
      _fail('$e');
    }
  }

  void _onEvent(OtaEvent event) {
    if (!mounted) return;
    switch (event.status) {
      case OtaStatus.DOWNLOADING:
        final percent = double.tryParse(event.value ?? '');
        setState(() => _progress = percent == null ? null : percent / 100);
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
        // Ya está el instalador de Android en pantalla.
        Navigator.of(context).pop();
      case OtaStatus.ALREADY_RUNNING_ERROR:
        _fail('Ya se está descargando.');
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _fail('Permite instalar aplicaciones desde Aura e inténtalo otra vez.');
      default:
        _fail('No se pudo descargar la actualización.');
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AlertDialog(
      title: const Text('Actualizando'),
      content: error != null
          ? Text(error)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 12),
                Text(
                  _progress == null
                      ? 'Descargando...'
                      : 'Descargando ${(_progress! * 100).round()}%',
                ),
              ],
            ),
      actions: [
        if (error != null) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
          FilledButton(onPressed: _start, child: const Text('Reintentar')),
        ],
      ],
    );
  }
}
