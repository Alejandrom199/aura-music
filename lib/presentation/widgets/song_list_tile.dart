import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import 'cached_artwork_widget.dart';
import 'interactive_equalizer.dart';
import 'juicy_pressable.dart';
import 'song_options_bottom_sheet.dart';

/// Componente modular y escalable para representar canciones en listas de toda la app.
/// Centraliza la experiencia cómic y asegura que pulsar una canción en reproducción
/// o su ecualizador SIEMPRE alterne reproducir/pausar sin reiniciar la pista.
class SongListTile extends ConsumerWidget {
  final Song song;
  final bool isSelected;
  final bool isPlaying;
  final VoidCallback onTap;

  // Acciones opcionales para el menú de opciones
  final VoidCallback? onRemoveFromPlaylist;
  final VoidCallback? onSetAsPlaylistCover;

  // Elementos opcionales para trailing (badges de repetición, agarraderas de arrastre)
  final Widget? leadingTrailing;
  final Widget? trailingHandle;
  final bool showDuration;
  final bool showMoreOptions;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? contentPadding;

  const SongListTile({
    super.key,
    required this.song,
    required this.isSelected,
    required this.isPlaying,
    required this.onTap,
    this.onRemoveFromPlaylist,
    this.onSetAsPlaylistCover,
    this.leadingTrailing,
    this.trailingHandle,
    this.showDuration = true,
    this.showMoreOptions = true,
    this.margin,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);

    // Si ya está seleccionada / reproduciéndose, conmuta pausa/reanudación de manera centralizada
    final effectiveTap = isSelected
        ? () => ref.read(playerNotifierProvider.notifier).togglePlayPause()
        : onTap;

    return JuicyPressable(
      onTap: effectiveTap,
      pressScale: 0.98,
      child: Container(
        margin:
            margin ?? const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
        decoration: isSelected
            ? tokens.comicDecoration(
                color: tokens.isDark
                    ? tokens.primary.withAlpha(35)
                    : tokens.surfaceLight,
                borderColor: tokens.primary,
                borderRadius: BorderRadius.circular(14),
                customBorderWidth: 2.0,
                customShadowOffset: const Offset(2.0, 2.0),
              )
            : tokens.comicDecoration(
                color: tokens.surface,
                borderColor: tokens.border,
                borderRadius: BorderRadius.circular(14),
                customBorderWidth: 1.8,
                customShadowOffset: const Offset(1.8, 1.8),
              ),
        // Material propio: el fondo de la tarjeta taparía el efecto de toque.
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            onTap: effectiveTap,
            dense: true,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            contentPadding:
                contentPadding ??
                const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            leading: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? tokens.primary : tokens.border,
                  width: 2.0,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedArtworkWidget(
                  id: song.id,
                  albumName: song.album,
                  remoteUrl: song.artworkUrl,
                  width: 46,
                  height: 46,
                  nullArtworkWidget: Container(
                    width: 46,
                    height: 46,
                    color: tokens.surfaceLight,
                    child: Icon(
                      Icons.music_note_rounded,
                      color: tokens.textSecondary,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected
                    ? (tokens.isDark ? tokens.primary : tokens.textPrimary)
                    : tokens.textPrimary,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                fontSize: 14,
              ),
            ),
            subtitle: Text(
              song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tokens.textSecondary, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?leadingTrailing,
                if (isSelected)
                  InteractiveEqualizer(
                    isPlaying: isPlaying,
                    size: 20,
                    color: tokens.primary,
                  )
                else if (showDuration)
                  Text(
                    DurationFormatter.formatFromMs(song.durationMs),
                    style: TextStyle(
                      color: tokens.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (showMoreOptions) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: tokens.textSecondary,
                      size: 20,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      SongOptionsBottomSheet.show(
                        context: context,
                        song: song,
                        onRemoveFromPlaylist: onRemoveFromPlaylist,
                        onSetAsPlaylistCover: onSetAsPlaylistCover,
                      );
                    },
                  ),
                ],
                if (trailingHandle != null) ...[
                  const SizedBox(width: 4),
                  trailingHandle!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
