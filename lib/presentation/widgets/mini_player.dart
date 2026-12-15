import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../screens/now_playing_screen.dart';
import '../theme/comic_theme_tokens.dart';
import 'cached_artwork_widget.dart';
import 'juicy_pressable.dart';
import 'party_skip_vote_button.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(playerNotifierProvider.select((s) => s.currentSong));
    final isPlaying = ref.watch(
      playerNotifierProvider.select((s) => s.isPlaying),
    );
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    // En party no hay anterior/siguiente: se vota para saltar (R7, R11).
    final inParty = ref.watch(
      partySessionNotifierProvider.select((s) => s.isInParty),
    );
    final tokens = ref.watch(themeTokensProvider);

    if (song == null) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (context, anim1, anim2) => const NowPlayingScreen(),
            transitionsBuilder: (context, anim1, anim2, child) {
              return SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0, 1),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: anim1,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              );
            },
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: tokens.comicDecoration(
          color: tokens.surface,
          borderColor: tokens.border,
          shadowColor: tokens.comicShadow,
          borderRadius: BorderRadius.circular(16),
          customBorderWidth: tokens.borderWidth,
          customShadowOffset: tokens.shadowOffset,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra de progreso aislada con estilo cómic
              const _MiniPlayerProgressBar(),

              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    // Miniatura del álbum con borde de cómic
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.border, width: 2.0),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: CachedArtworkWidget(
                          id: song.id,
                          albumName: song.album,
                          remoteUrl: song.artworkUrl,
                          width: 52,
                          height: 52,
                          nullArtworkWidget: Container(
                            width: 52,
                            height: 52,
                            color: tokens.surfaceLight,
                            child: Icon(
                              Icons.music_note_rounded,
                              color: tokens.textSecondary,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Título y Artista
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Botón Canción Anterior Juicy (no en party)
                    if (!inParty)
                      JuicyPressable(
                        onTap: () => playerNotifier.skipToPrevious(),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.skip_previous_rounded,
                            color: tokens.textSecondary,
                            size: 28,
                          ),
                        ),
                      ),
                    if (!inParty) const SizedBox(width: 4),

                    // Botón Play / Pause Cómic Juicy (Morado Aura en claro, Amarillo en oscuro, Rojo en BSC)
                    JuicyPressable(
                      onTap: () => playerNotifier.togglePlayPause(),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tokens.playButtonColor,
                          border: Border.all(
                            color: tokens.playButtonBorder,
                            width: 2.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: tokens.playButtonShadow,
                              offset: const Offset(2, 2),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(9),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            key: ValueKey(isPlaying),
                            color: tokens.playButtonForeground,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    // Botón Siguiente Juicy (en party: votar para saltar)
                    if (inParty)
                      const PartySkipVoteButton()
                    else
                      JuicyPressable(
                        onTap: () => playerNotifier.skipToNext(),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.skip_next_rounded,
                            color: tokens.textSecondary,
                            size: 28,
                          ),
                        ),
                      ),
                    const SizedBox(width: 2),

                    // Botón de Volumen en Consola Cómic
                    JuicyPressable(
                      onTap: () => playerNotifier.toggleMute(),
                      onLongPress: () =>
                          _showCompactVolumeSheet(context, ref, tokens),
                      child: Tooltip(
                        message:
                            'Tocar: Silenciar/Restaurar | Mantener: Ajustar',
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            ref.watch(
                                      playerNotifierProvider.select(
                                        (s) => s.volume,
                                      ),
                                    ) ==
                                    0
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            color:
                                ref.watch(
                                      playerNotifierProvider.select(
                                        (s) => s.volume,
                                      ),
                                    ) ==
                                    0
                                ? ComicThemeTokens.comicHeartRed
                                : tokens.textSecondary,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniPlayerProgressBar extends ConsumerWidget {
  const _MiniPlayerProgressBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(
      playerNotifierProvider.select((s) => s.position),
    );
    final duration = ref.watch(
      playerNotifierProvider.select((s) => s.duration),
    );
    final currentSong = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong),
    );
    final tokens = ref.watch(themeTokensProvider);

    final totalDurationMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds
        : (currentSong?.durationMs ?? 0);

    final progress = totalDurationMs > 0
        ? (position.inMilliseconds / totalDurationMs).clamp(0.0, 1.0)
        : 0.0;

    return LinearProgressIndicator(
      value: progress,
      minHeight: 3,
      backgroundColor: tokens.surfaceLight,
      valueColor: AlwaysStoppedAnimation<Color>(tokens.primary),
    );
  }
}

void _showCompactVolumeSheet(
  BuildContext context,
  WidgetRef ref,
  ComicThemeTokens tokens,
) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Consumer(
      builder: (context, ref, _) {
        final volume = ref.watch(
          playerNotifierProvider.select((s) => s.volume),
        );
        final playerNotifier = ref.read(playerNotifierProvider.notifier);

        return SafeArea(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: tokens.comicDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(20),
              customBorderWidth: 2.0,
              customShadowOffset: const Offset(2.5, 2.5),
            ),
            child: Row(
              children: [
                JuicyPressable(
                  onTap: () => playerNotifier.toggleMute(),
                  child: Icon(
                    volume == 0
                        ? Icons.volume_off_rounded
                        : (volume < 0.5
                              ? Icons.volume_down_rounded
                              : Icons.volume_up_rounded),
                    color: volume == 0
                        ? ComicThemeTokens.comicHeartRed
                        : tokens.textPrimary,
                    size: 24,
                  ),
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: tokens.primary,
                      thumbColor: tokens.primary,
                      inactiveTrackColor: tokens.surfaceLight,
                      trackHeight: 6,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8,
                      ),
                    ),
                    child: Slider(
                      value: volume,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (v) => playerNotifier.setVolume(v),
                    ),
                  ),
                ),
                Container(
                  constraints: const BoxConstraints(minWidth: 42),
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${(volume * 100).toInt()}%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
