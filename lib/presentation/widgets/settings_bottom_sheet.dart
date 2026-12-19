import '../../core/config/env.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../application/providers.dart';
import '../theme/comic_theme_tokens.dart';
import 'dj_mixer_sheet.dart';
import 'juicy_pressable.dart';

/// Modal de Configuración Cómic (Tuerca ⚙️).
/// Permite configurar filtros de la biblioteca y mezcla de audio (Automix / Crossfade).
class SettingsBottomSheet extends ConsumerWidget {
  const SettingsBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const SettingsBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final libraryState = ref.watch(libraryNotifierProvider);
    final libraryNotifier = ref.read(libraryNotifierProvider.notifier);
    final playbackState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);

    return Container(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 16, bottom: 28),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: tokens.border, width: 3.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Píldora de arrastre
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: tokens.border,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Título del modal
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: tokens.isDark ? tokens.primary : tokens.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.border, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: tokens.comicShadow,
                      blurRadius: 0,
                      offset: const Offset(2, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.settings_rounded,
                  color: tokens.isDark ? Colors.white : tokens.textPrimary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AJUSTES DE AURA',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                        color: tokens.textPrimary,
                      ),
                    ),
                    Text(
                      'Personaliza el escaneo de tu dispositivo',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.info_outline_rounded,
                  color: tokens.textPrimary,
                ),
                tooltip: 'Acerca de',
                onPressed: () => _showAbout(context, tokens),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Tarjeta Cómic: Ignorar audios menores a 30s
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: tokens.surfaceLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tokens.border, width: 2.0),
              boxShadow: [
                BoxShadow(
                  color: tokens.comicShadow,
                  blurRadius: 0,
                  offset: const Offset(3, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tokens.border, width: 1.5),
                  ),
                  child: Icon(
                    Icons.timer_outlined,
                    color: tokens.textPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ocultar audios < 30s',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Ignora notas de voz de WhatsApp, tonos y alertas',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: libraryState.ignoreShortAudios,
                  activeThumbColor: tokens.isDark
                      ? tokens.primary
                      : ComicThemeTokens.auraPurpura,
                  activeTrackColor:
                      (tokens.isDark
                              ? tokens.primary
                              : ComicThemeTokens.auraPurpura)
                          .withAlpha(120),
                  onChanged: (val) {
                    libraryNotifier.setIgnoreShortAudios(val);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          const _YoutubeDataSaverCard(),
          const SizedBox(height: 14),

          // Tarjeta Cómic: Mezclador & Automix Crossfade
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: tokens.surfaceLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tokens.border, width: 2.0),
              boxShadow: [
                BoxShadow(
                  color: tokens.comicShadow,
                  blurRadius: 0,
                  offset: const Offset(3, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tokens.border, width: 1.5),
                      ),
                      child: Icon(
                        Icons.headphones_rounded,
                        color: tokens.textPrimary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Automix & Crossfade',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Fundido suave y sin silencios entre canciones',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: playbackState.isMixerEnabled,
                      activeThumbColor: tokens.isDark
                          ? tokens.primary
                          : ComicThemeTokens.auraPurpura,
                      activeTrackColor:
                          (tokens.isDark
                                  ? tokens.primary
                                  : ComicThemeTokens.auraPurpura)
                              .withAlpha(120),
                      onChanged: (val) {
                        playerNotifier.setMixerEnabled(val);
                      },
                    ),
                  ],
                ),
                if (playbackState.isMixerEnabled) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Duración del fundido:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.textPrimary,
                        ),
                      ),
                      Text(
                        '${playbackState.crossfadeDurationSeconds} segundos',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: tokens.isDark
                              ? tokens.primary
                              : ComicThemeTokens.auraPurpura,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [2, 4, 6, 8, 10, 12].map((sec) {
                      final isSel =
                          sec == playbackState.crossfadeDurationSeconds;
                      final activeColor = tokens.isDark
                          ? tokens.primary
                          : ComicThemeTokens.auraPurpura;
                      return JuicyPressable(
                        onTap: () => playerNotifier.setCrossfadeDuration(sec),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSel ? activeColor : tokens.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSel ? activeColor : tokens.border,
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            '${sec}s',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: isSel ? Colors.white : tokens.textPrimary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                JuicyPressable(
                  onTap: () {
                    Navigator.of(context).pop();
                    DjMixerSheet.show(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: tokens.isDark
                              ? tokens.primary
                              : ComicThemeTokens.auraPurpura,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'ABRIR AURA DJ STUDIO',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: tokens.isDark
                                ? tokens.primary
                                : ComicThemeTokens.auraPurpura,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Botón Cerrar
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: tokens.surfaceLight,
                foregroundColor: tokens.textPrimary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: tokens.border, width: 2.0),
                ),
                elevation: 0,
              ),
              child: Text(
                'LISTO',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 1.0,
                  color: tokens.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interruptor del modo ahorro de datos de YouTube (solo portada).
class _YoutubeDataSaverCard extends ConsumerWidget {
  const _YoutubeDataSaverCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final isEnabled = ref.watch(youtubeDataSaverProvider);
    final accent = tokens.isDark
        ? tokens.primary
        : ComicThemeTokens.auraPurpura;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.border, width: 1.5),
            ),
            child: Icon(
              Icons.data_saver_on_rounded,
              color: tokens.textPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YouTube: solo imagen',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Muestra la portada y baja el video a la calidad mínima para gastar menos datos',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: isEnabled,
            activeThumbColor: accent,
            activeTrackColor: accent.withAlpha(120),
            onChanged: (value) =>
                ref.read(youtubeDataSaverProvider.notifier).setEnabled(value),
          ),
        ],
      ),
    );
  }
}

/// Créditos de la app.
void _showAbout(BuildContext context, ComicThemeTokens tokens) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: tokens.border, width: 2),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            tokens.isBarcelona
                ? 'assets/images/barcelona_header_logo.png'
                : 'assets/images/aura_header_logo.png',
            width: 64,
            height: 64,
          ),
          const SizedBox(height: 12),
          Text(
            AppEnv.appName,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final info = snapshot.data;
              return Text(
                info == null ? ' ' : 'Versión ${info.version}',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Creado por Saúl Maldonado',
            textAlign: TextAlign.center,
            style: TextStyle(color: tokens.textSecondary, fontSize: 14),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('CERRAR', style: TextStyle(color: tokens.highlight)),
        ),
      ],
    ),
  );
}
