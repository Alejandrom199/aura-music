import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../application/state/app_update_download_notifier.dart';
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
    ref.read(appUpdateDownloadProvider.notifier).start(release);
    await showDownload(context);
  }

  /// Muestra cómo va la descarga. Se puede cerrar: la descarga sigue y al
  /// terminar se abre el instalador.
  static Future<void> showDownload(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (context) => const _DownloadDialog(),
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

class _DownloadDialog extends ConsumerWidget {
  const _DownloadDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final download = ref.watch(appUpdateDownloadProvider);
    final notifier = ref.read(appUpdateDownloadProvider.notifier);
    ref.listen(appUpdateDownloadProvider, (_, next) {
      // Ya está el instalador de Android en pantalla.
      if (next.phase == AppUpdateDownloadPhase.installing) {
        Navigator.of(context).maybePop();
      }
    });

    final error = download.error;
    final progress = download.progress;
    final version = download.release?.version;
    return AlertDialog(
      title: Text(version == null ? 'Actualizando' : 'Versión $version'),
      content: error != null
          ? Text(error)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 12),
                Text(
                  progress == null
                      ? 'Descargando...'
                      : 'Descargando ${(progress * 100).round()}%',
                ),
                const SizedBox(height: 8),
                const Text(
                  'Puedes cerrar esto y seguir usando la app; al terminar '
                  'se abre el instalador.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
      actions: [
        if (error != null) ...[
          TextButton(
            onPressed: () {
              notifier.dismissError();
              Navigator.of(context).pop();
            },
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: notifier.retry,
            child: const Text('Reintentar'),
          ),
        ] else
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Segundo plano'),
          ),
      ],
    );
  }
}

/// Barra fina arriba de la pantalla mientras se baja la versión nueva (o si
/// falló). Al tocarla se vuelve a ver el detalle.
class AppUpdateDownloadStrip extends ConsumerWidget {
  const AppUpdateDownloadStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final download = ref.watch(appUpdateDownloadProvider);
    final failed = download.phase == AppUpdateDownloadPhase.failed;
    if (download.phase != AppUpdateDownloadPhase.downloading && !failed) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final progress = download.progress;
    return Material(
      color: failed ? scheme.errorContainer : scheme.primaryContainer,
      child: InkWell(
        onTap: () => AppUpdatePrompt.showDownload(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                failed
                    ? 'No se pudo bajar la versión nueva · toca para reintentar'
                    : progress == null
                    ? 'Bajando la versión ${download.release?.version}...'
                    : 'Bajando la versión ${download.release?.version} · '
                          '${(progress * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: failed
                      ? scheme.onErrorContainer
                      : scheme.onPrimaryContainer,
                ),
              ),
              if (!failed) ...[
                const SizedBox(height: 4),
                LinearProgressIndicator(value: progress, minHeight: 3),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
