import 'package:flutter_test/flutter_test.dart';
import 'package:music_player/data/datasources/app_update_remote_datasource.dart';
import 'package:music_player/domain/entities/app_release.dart';

void main() {
  AppRelease release(String version) =>
      AppRelease(version: version, apkUrl: 'x', notes: '');

  group('AppRelease.isNewerThan', () {
    test('Dado 1.2.0 publicada y 1.1.9 instalada, hay actualización', () {
      expect(release('1.2.0').isNewerThan('1.1.9'), isTrue);
    });
    test('compara números, no texto: 1.10.0 es más nueva que 1.9.0', () {
      expect(release('1.10.0').isNewerThan('1.9.0'), isTrue);
    });
    test('la misma versión no es actualización (ignora el +build)', () {
      expect(release('1.0.0').isNewerThan('1.0.0+7'), isFalse);
    });
    test('una versión más vieja no es actualización', () {
      expect(release('1.0.0').isNewerThan('1.0.1'), isFalse);
    });
    test('faltan números = 0: 1.1 es igual a 1.1.0', () {
      expect(AppRelease.compareVersions('1.1', '1.1.0'), 0);
    });
  });

  group('AppUpdateRemoteDataSource.parseRelease', () {
    test('toma la versión sin "v" y el enlace del APK', () {
      final result = AppUpdateRemoteDataSource.parseRelease({
        'tag_name': 'v1.3.0',
        'body': 'Arreglos',
        'assets': [
          {'name': 'notas.txt', 'browser_download_url': 'https://t'},
          {'name': 'aura-music-1.3.0.apk', 'browser_download_url': 'https://a'},
        ],
      });
      expect(result?.version, '1.3.0');
      expect(result?.apkUrl, 'https://a');
      expect(result?.notes, 'Arreglos');
    });
    test('sin APK o en borrador no hay nada que ofrecer', () {
      expect(
        AppUpdateRemoteDataSource.parseRelease({
          'tag_name': 'v1',
          'assets': [],
        }),
        isNull,
      );
      expect(
        AppUpdateRemoteDataSource.parseRelease({
          'tag_name': 'v2',
          'draft': true,
          'assets': [
            {'name': 'a.apk', 'browser_download_url': 'https://a'},
          ],
        }),
        isNull,
      );
    });
  });
}
