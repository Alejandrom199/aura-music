import 'dart:convert';
import 'dart:io';

import '../../core/config/app_update_config.dart';
import '../../domain/entities/app_release.dart';

/// Lee la última release publicada en GitHub.
class AppUpdateRemoteDataSource {
  static const Duration _timeout = Duration(seconds: 10);

  /// La última release con APK, o null si no hay ninguna (o sin conexión:
  /// revisar actualizaciones nunca debe molestar al usuario con errores).
  Future<AppRelease?> latestRelease() async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(AppUpdateConfig.latestReleaseUri);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) return null;
      final body = await response.transform(utf8.decoder).join();
      return parseRelease(jsonDecode(body) as Map<String, dynamic>);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Convierte la respuesta de la API de GitHub. Público para las pruebas.
  static AppRelease? parseRelease(Map<String, dynamic> json) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tag = json['tag_name'] as String?;
    final assets = (json['assets'] as List?) ?? const [];
    final apk = assets.cast<Map<String, dynamic>>().where(
      (a) => (a['name'] as String? ?? '').toLowerCase().endsWith('.apk'),
    );
    if (tag == null || apk.isEmpty) return null;
    return AppRelease(
      version: tag.startsWith('v') ? tag.substring(1) : tag,
      apkUrl: apk.first['browser_download_url'] as String,
      notes: (json['body'] as String? ?? '').trim(),
    );
  }
}
