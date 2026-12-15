import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/create_album_dialog.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_cover_picker_sheet.dart';
import '../widgets/song_list_tile.dart';
import 'album_song_picker_screen.dart';

class AlbumDetailScreen extends ConsumerWidget {
  final String albumName;
  final String? albumArtist;
  final List<Song> songs;
  final String? customAlbumId;

  const AlbumDetailScreen({
    super.key,
    required this.albumName,
    this.albumArtist,
    required this.songs,
    this.customAlbumId,
  });

  Future<void> _pickAlbumCover(
    BuildContext context,
    WidgetRef ref,
    String effectiveName,
  ) async {
    final currentCover = ref
        .read(albumCoverNotifierProvider.notifier)
        .getCoverForAlbum(effectiveName);
    final newCover = await PlaylistCoverPickerSheet.show(
      context,
      currentCoverPath: currentCover,
      tokens: ref.read(themeTokensProvider),
    );
    if (newCover != null && context.mounted) {
      final finalCover = newCover == '__CLEAR__' ? null : newCover;
      if (customAlbumId != null) {
        await ref
            .read(customAlbumNotifierProvider.notifier)
            .setAlbumCover(customAlbumId!, finalCover);
      }
      await ref
          .read(albumCoverNotifierProvider.notifier)
          .setCoverForAlbum(effectiveName, finalCover);
    }
  }

  Future<void> _editCustomAlbum(
    BuildContext context,
    WidgetRef ref,
    String currentTitle,
    String currentArtist,
    String? currentYear,
    String? currentCover,
  ) async {
    final result = await CreateAlbumDialog.show(
      context,
      initialTitle: currentTitle,
      initialArtist: currentArtist,
      initialYear: currentYear,
      initialCoverPath: currentCover,
      dialogTitle: 'Editar Álbum',
      confirmLabel: 'Guardar',
    );

    if (result != null && context.mounted && customAlbumId != null) {
      final customState = ref.read(customAlbumNotifierProvider);
      final current = customState.albums.firstWhere(
        (a) => a.id == customAlbumId,
      );
      final updated = current.copyWith(
        title: result.title,
        artist: result.artist,
        year: result.year,
        coverPath: result.coverPath,
        clearCover: result.clearCover,
      );
      await ref.read(customAlbumNotifierProvider.notifier).updateAlbum(updated);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final ComicThemeTokens tokens = ref.watch(themeTokensProvider);
    final allSongs = ref.watch(libraryNotifierProvider).allSongs;

    // Si es un álbum personalizado, leerlo reactivamente para reflejar cambios de pistas, nombre y portada
    String effectiveTitle = albumName;
    String effectiveArtist =
        albumArtist ?? (songs.isNotEmpty ? songs.first.artist : 'Desconocido');
    String? effectiveYear;
    String? effectiveCover;
    List<Song> effectiveSongs = songs;

    if (customAlbumId != null) {
      final customState = ref.watch(customAlbumNotifierProvider);
      final customAlbum = customState.albums
          .where((a) => a.id == customAlbumId)
          .firstOrNull;
      if (customAlbum != null) {
        effectiveTitle = customAlbum.title;
        effectiveArtist = customAlbum.artist;
        effectiveYear = customAlbum.year;
        effectiveCover = customAlbum.coverPath;
        // Mapear IDs de canciones ordenados
        effectiveSongs = customAlbum.songIds
            .map((id) => allSongs.where((s) => s.id == id).firstOrNull)
            .whereType<Song>()
            .toList();
      }
    }

    final totalDurationMs = effectiveSongs.fold<int>(
      0,
      (sum, s) => sum + s.durationMs,
    );
    final hasActiveMiniPlayer = playerState.currentSong != null;

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        title: Text(
          customAlbumId != null ? 'Álbum Propio' : 'Álbum',
          style: TextStyle(
            color: tokens.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
        actions: [
          if (customAlbumId != null)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: tokens.textPrimary),
              color: tokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: tokens.border, width: 2.0),
              ),
              onSelected: (value) {
                if (value == 'link_songs') {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AlbumSongPickerScreen(
                        albumId: customAlbumId,
                        albumTitle: effectiveTitle,
                        initialSelectedSongIds: effectiveSongs
                            .map((s) => s.id)
                            .toList(),
                      ),
                    ),
                  );
                } else if (value == 'edit_album') {
                  _editCustomAlbum(
                    context,
                    ref,
                    effectiveTitle,
                    effectiveArtist,
                    effectiveYear,
                    effectiveCover,
                  );
                }
              },
              itemBuilder: (context) => [
                if (customAlbumId != null) ...[
                  PopupMenuItem(
                    value: 'link_songs',
                    child: Row(
                      children: [
                        Icon(
                          Icons.playlist_add_rounded,
                          size: 20,
                          color: tokens.textPrimary,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Enlazar canciones',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'edit_album',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_rounded,
                          size: 20,
                          color: tokens.textPrimary,
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'Editar información',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
      body: Stack(
        children: [
          BarcelonaWatermark(bottomPadding: hasActiveMiniPlayer ? 80 : 0),
          ListView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: hasActiveMiniPlayer
                  ? (120.0 + MediaQuery.of(context).padding.bottom)
                  : 36.0,
            ),
            children: [
              // Portada Cómic del Álbum con botón de cámara ÚNICAMENTE sobre la imagen
              Center(
                child: GestureDetector(
                  onTap: () => _pickAlbumCover(context, ref, effectiveTitle),
                  child: Stack(
                    children: [
                      Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          color: tokens.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: tokens.border, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: tokens.comicShadow,
                              blurRadius: 0,
                              offset: const Offset(4, 4),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: effectiveSongs.isNotEmpty
                              ? CachedArtworkWidget(
                                  id: effectiveSongs.first.id,
                                  albumName: effectiveTitle,
                                  width: 150,
                                  height: 150,
                                  nullArtworkWidget: Container(
                                    color: tokens.surfaceLight,
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.album_rounded,
                                      size: 64,
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                )
                              : Container(
                                  color: tokens.surfaceLight,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.album_rounded,
                                    size: 64,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                        ),
                      ),
                      // Botón de cámara exclusivo sobre la imagen
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: tokens.border,
                              width: 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: tokens.comicShadow,
                                blurRadius: 0,
                                offset: const Offset(2, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.camera_alt_rounded,
                            size: 16,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Chip "Álbum Propio" si fue creado por el usuario
              if (customAlbumId != null)
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? tokens.primary.withAlpha(50)
                          : tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: tokens.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'ÁLBUM PROPIO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: tokens.isDark
                                ? tokens.primary
                                : tokens.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Nombre del Álbum
              Center(
                child: Text(
                  effectiveTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),

              // Artista del Álbum y Año opcional
              Center(
                child: Text(
                  effectiveYear != null && effectiveYear.isNotEmpty
                      ? '$effectiveArtist • $effectiveYear'
                      : effectiveArtist,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // Subtítulo con cantidad de canciones y duración
              Center(
                child: Text(
                  '${effectiveSongs.length} ${effectiveSongs.length == 1 ? 'canción' : 'canciones'} • ${DurationFormatter.formatFromMs(totalDurationMs)}',
                  style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                ),
              ),
              const SizedBox(height: 20),

              // Botones Cómic de acción: Reproducir, Aleatorio y Enlazar Pistas
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (effectiveSongs.isNotEmpty) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.primary,
                        foregroundColor: tokens.primaryButtonForeground,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                          side: BorderSide(color: tokens.border, width: 1.5),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: const Text(
                        'Reproducir',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () {
                        playerNotifier.playPlaylist(
                          effectiveSongs,
                          initialIndex: 0,
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tokens.textPrimary,
                        backgroundColor: tokens.surface,
                        side: BorderSide(color: tokens.border, width: 1.5),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: const Icon(Icons.shuffle_rounded, size: 20),
                      label: const Text(
                        'Aleatorio',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        final currentSong = playerState.currentSong;
                        if (currentSong != null &&
                            effectiveSongs.any((s) => s.id == currentSong.id)) {
                          await playerNotifier.shuffleAndReorder();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  'Cola reordenada aleatoriamente',
                                ),
                                backgroundColor: tokens.border,
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          }
                        } else {
                          await playerNotifier.setShuffle(true);
                          await playerNotifier.playPlaylist(
                            effectiveSongs,
                            initialIndex: 0,
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 24),

              // Título de la lista
              Text(
                'PISTAS DEL ÁLBUM',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),

              // Lista de canciones del álbum
              if (effectiveSongs.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  alignment: Alignment.center,
                  child: Column(
                    children: [
                      Icon(
                        Icons.music_off_rounded,
                        size: 44,
                        color: tokens.textSecondary.withAlpha(120),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Este álbum aún no tiene canciones enlazadas',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (customAlbumId != null)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: tokens.primary,
                            foregroundColor: tokens.primaryButtonForeground,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: tokens.border,
                                width: 1.8,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Enlazar canciones ahora'),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AlbumSongPickerScreen(
                                  albumId: customAlbumId,
                                  albumTitle: effectiveTitle,
                                  initialSelectedSongIds: const [],
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                )
              else
                ...effectiveSongs.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final song = entry.value;
                  final isCurrent = playerState.currentSong?.id == song.id;

                  return SongListTile(
                    key: ValueKey('album_song_${song.id}_$idx'),
                    song: song,
                    isSelected: isCurrent,
                    isPlaying: playerState.isPlaying,
                    onTap: () {
                      if (isCurrent) {
                        playerNotifier.togglePlayPause();
                      } else {
                        playerNotifier.playPlaylist(
                          effectiveSongs,
                          initialIndex: idx,
                        );
                      }
                    },
                  );
                }),
            ],
          ),

          // Mini Player flotante con efecto blur
          if (hasActiveMiniPlayer)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: tokens.background.withAlpha(
                        tokens.isDark ? 180 : 215,
                      ),
                      border: Border(
                        top: BorderSide(
                          color: tokens.border.withAlpha(
                            tokens.isDark ? 50 : 35,
                          ),
                          width: 1,
                        ),
                      ),
                    ),
                    child: const SafeArea(top: false, child: MiniPlayer()),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
