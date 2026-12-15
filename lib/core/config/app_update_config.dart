/// Dónde se publican las versiones nuevas de la app.
class AppUpdateConfig {
  /// Repo público de GitHub ("dueño/nombre") con las releases. El APK de
  /// cada release lo sube el workflow `.github/workflows/release.yml`.
  static const String githubRepo = 'Alejandrom199/aura-music';

  static Uri get latestReleaseUri =>
      Uri.https('api.github.com', '/repos/$githubRepo/releases/latest');
}
