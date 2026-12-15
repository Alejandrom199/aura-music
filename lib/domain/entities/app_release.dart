import 'package:equatable/equatable.dart';

/// Una versión publicada de la app (una release de GitHub con su APK).
class AppRelease extends Equatable {
  /// Versión sin la "v": "1.2.0".
  final String version;
  final String apkUrl;

  /// Notas de la versión (lo que cambió), tal como están en GitHub.
  final String notes;

  const AppRelease({
    required this.version,
    required this.apkUrl,
    required this.notes,
  });

  /// Regla: hay actualización si la versión publicada es MAYOR que la
  /// instalada, comparando número por número (1.10.0 > 1.9.0). Lo que va
  /// después de "+" o "-" (número de compilación, "beta") no cuenta.
  bool isNewerThan(String installedVersion) =>
      compareVersions(version, installedVersion) > 0;

  /// Negativo si [a] < [b], 0 si son iguales, positivo si [a] > [b].
  static int compareVersions(String a, String b) {
    final partsA = _parts(a);
    final partsB = _parts(b);
    final length = partsA.length > partsB.length
        ? partsA.length
        : partsB.length;
    for (var i = 0; i < length; i++) {
      final x = i < partsA.length ? partsA[i] : 0;
      final y = i < partsB.length ? partsB[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  static List<int> _parts(String version) {
    var core = version.trim();
    if (core.startsWith('v') || core.startsWith('V')) core = core.substring(1);
    core = core.split(RegExp(r'[+-]')).first;
    return core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  @override
  List<Object?> get props => [version, apkUrl, notes];
}
