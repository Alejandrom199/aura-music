import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/playlist.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/comic_box.dart';
import '../widgets/create_playlist_dialog.dart';
import '../widgets/juicy_pressable.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_cover_picker_sheet.dart';
import '../widgets/song_list_tile.dart';
import '../widgets/alphabet_scrubber.dart';
import 'playlist_song_picker_screen.dart';

class PlaylistDetailScreen extends ConsumerStatefulWidget {
  final String playlistId;

  const PlaylistDetailScreen({super.key, required this.playlistId});

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playlistState = ref.watch(playlistNotifierProvider);
    final playlistNotifier = ref.read(playlistNotifierProvider.notifier);
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final tokens = ref.watch(themeTokensProvider);

    Playlist? foundPlaylist;
    for (final p in playlistState.playlists) {
      if (p.id == widget.playlistId) {
        foundPlaylist = p;
        break;
      }
    }
    final playlist =
        foundPlaylist ??
        Playlist(id: '', name: 'Lista eliminada', createdAt: DateTime.now());

    if (playlist.id.isEmpty) {
      return Scaffold(
        backgroundColor: tokens.background,
        appBar: AppBar(
          backgroundColor: tokens.background,
          iconTheme: IconThemeData(color: tokens.textPrimary),
        ),
        body: Center(
          child: Text(
            'Esta lista ya no existe',
            style: TextStyle(color: tokens.textSecondary),
          ),
        ),
      );
    }

    final songs = playlist.songs;
    final totalDurationMs = playlist.totalDurationMs;
    final hasActiveMiniPlayer = playerState.currentSong != null;

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        actions: [
          if (playlist.id != 'favorites') ...[
            IconButton(
              icon: const Icon(Icons.playlist_add_rounded, size: 26),
              tooltip: 'Añadir canciones',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlaylistSongPickerScreen(
                      playlistId: playlist.id,
                      playlistName: playlist.name,
                    ),
                  ),
                );
              },
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: tokens.textPrimary),
              color: tokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: tokens.border, width: 1.5),
              ),
              onSelected: (val) async {
                if (val == 'rename') {
                  final result = await CreatePlaylistDialog.show(
                    context,
                    initialName: playlist.name,
                    initialCoverPath: playlist.coverPath,
                    title: 'Renombrar lista',
                    confirmLabel: 'Guardar',
                  );
                  if (result != null && context.mounted) {
                    if (result.name != playlist.name) {
                      await playlistNotifier.renamePlaylist(
                        playlist.id,
                        result.name,
                      );
                    }
                    if (result.coverPath != playlist.coverPath ||
                        result.clearCover) {
                      await playlistNotifier.updatePlaylistCover(
                        playlist.id,
                        result.clearCover ? null : result.coverPath,
                      );
                    }
                  }
                } else if (val == 'change_cover') {
                  final newCover = await PlaylistCoverPickerSheet.show(
                    context,
                    currentCoverPath: playlist.coverPath,
                    tokens: tokens,
                  );
                  if (newCover != null && context.mounted) {
                    await playlistNotifier.updatePlaylistCover(
                      playlist.id,
                      newCover == '__CLEAR__' ? null : newCover,
                    );
                  }
                } else if (val == 'delete') {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: tokens.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: tokens.border, width: 1.5),
                      ),
                      title: Text(
                        '¿Eliminar lista?',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      content: Text(
                        '¿Estás seguro de que deseas eliminar "${playlist.name}"?',
                        style: TextStyle(color: tokens.textSecondary),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: Text(
                            'Cancelar',
                            style: TextStyle(color: tokens.textSecondary),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text(
                            'Eliminar',
                            style: TextStyle(
                              color: ComicThemeTokens.comicHeartRed,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true && context.mounted) {
                    await playlistNotifier.deletePlaylist(playlist.id);
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  }
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'rename',
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_rounded,
                        color: tokens.textPrimary,
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Renombrar',
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'change_cover',
                  child: Row(
                    children: [
                      Icon(
                        Icons.camera_alt_rounded,
                        color: tokens.textPrimary,
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Cambiar portada',
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_rounded,
                        color: ComicThemeTokens.comicHeartRed,
                        size: 18,
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Eliminar lista',
                        style: TextStyle(color: ComicThemeTokens.comicHeartRed),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: Stack(
        children: [
          BarcelonaWatermark(bottomPadding: hasActiveMiniPlayer ? 80 : 0),
          ListView(
            controller: _scrollController,
            padding: EdgeInsets.only(
              left: 16,
              right: songs.length >= 8 ? 28 : 16,
              top: 8,
              bottom: hasActiveMiniPlayer ? 104 : 24,
            ),
            children: [
              // Portada grande de la lista
              if (playlist.id == 'favorites' ||
                  songs.isNotEmpty ||
                  playlist.coverPath != null)
                Center(
                  child: JuicyPressable(
                    onTap: playlist.id == 'favorites'
                        ? null
                        : () async {
                            final newCover =
                                await PlaylistCoverPickerSheet.show(
                                  context,
                                  currentCoverPath: playlist.coverPath,
                                  tokens: tokens,
                                );
                            if (newCover != null && context.mounted) {
                              await playlistNotifier.updatePlaylistCover(
                                playlist.id,
                                newCover == '__CLEAR__' ? null : newCover,
                              );
                            }
                          },
                    child: Stack(
                      children: [
                        Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: tokens.border, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: tokens.comicShadow,
                                blurRadius: 0,
                                offset: const Offset(4, 4),
                              ),
                            ],
                          ),
                          child: playlist.id == 'favorites'
                              ? Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: tokens.isBarcelona
                                          ? [
                                              const Color(0xFFFFDD00),
                                              const Color(0xFFD32F2F),
                                            ]
                                          : [
                                              ComicThemeTokens.comicHeartRed,
                                              const Color(0xFFC2185B),
                                            ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 70,
                                    color: tokens.isBarcelona
                                        ? Colors.black
                                        : Colors.white,
                                  ),
                                )
                              : (playlist.coverPath != null &&
                                        playlist.coverPath!.isNotEmpty
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child:
                                            playlist.coverPath!.startsWith(
                                              'assets/',
                                            )
                                            ? Image.asset(
                                                playlist.coverPath!,
                                                width: 140,
                                                height: 140,
                                                fit: BoxFit.contain,
                                              )
                                            : Image.file(
                                                File(playlist.coverPath!),
                                                width: 140,
                                                height: 140,
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) => CachedArtworkWidget(
                                                      id: songs.isNotEmpty
                                                          ? songs.first.id
                                                          : 0,
                                                      width: 140,
                                                      height: 140,
                                                    ),
                                              ),
                                      )
                                    : ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: Padding(
                                          padding: const EdgeInsets.all(18),
                                          child: Image.asset(
                                            tokens.isBarcelona
                                                ? 'assets/images/barcelona_header_logo.png'
                                                : 'assets/images/aura_header_logo.png',
                                            width: 104,
                                            height: 104,
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      )),
                        ),
                        if (playlist.id != 'favorites')
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: tokens.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: tokens.border,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: tokens.comicShadow,
                                    offset: const Offset(1, 1),
                                    blurRadius: 0,
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                size: 15,
                                color: tokens.primaryButtonForeground,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),

              // Título y meta
              Center(
                child: Text(
                  playlist.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  '${songs.length} canciones • ${DurationFormatter.formatFromMs(totalDurationMs)}',
                  style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                ),
              ),
              const SizedBox(height: 20),

              // Botones Cómic de acción (Reproducir, Aleatorio y Añadir)
              if (songs.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.primary,
                        foregroundColor: tokens.isDark && !tokens.isBarcelona
                            ? Colors.black
                            : (tokens.isBarcelona
                                  ? Colors.black
                                  : Colors.white),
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
                        playerNotifier.playPlaylist(songs, initialIndex: 0);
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
                      onPressed: () {
                        playerNotifier.setShuffle(true);
                        playerNotifier.playPlaylist(songs, initialIndex: 0);
                      },
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              Divider(color: tokens.surfaceLight),

              // Lista de canciones
              if (songs.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.music_off_rounded,
                          size: 48,
                          color: tokens.textSecondary.withAlpha(120),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Esta lista no tiene canciones aún',
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Añade canciones rápidamente con el selector cómic',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        if (playlist.id != 'favorites') ...[
                          const SizedBox(height: 20),
                          JuicyPressable(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PlaylistSongPickerScreen(
                                    playlistId: playlist.id,
                                    playlistName: playlist.name,
                                  ),
                                ),
                              );
                            },
                            child: ComicBox(
                              backgroundColor: tokens.primary,
                              borderColor: tokens.border,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    color: tokens.onPrimaryColor,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Añadir canciones',
                                    style: TextStyle(
                                      color: tokens.onPrimaryColor,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: songs.length,
                  onReorderItem: (oldIndex, newIndex) {
                    playlistNotifier.reorderPlaylist(
                      playlist.id,
                      oldIndex,
                      newIndex,
                    );
                  },
                  itemBuilder: (context, index) {
                    final song = songs[index];
                    final isCurrent = playerState.currentSong?.id == song.id;

                    return SongListTile(
                      key: ValueKey('pl_song_${song.id}_$index'),
                      song: song,
                      isSelected: isCurrent,
                      isPlaying: playerState.isPlaying,
                      showDuration: false,
                      onTap: () {
                        playerNotifier.playPlaylist(songs, initialIndex: index);
                      },
                      onRemoveFromPlaylist: () {
                        playlistNotifier.removeSongFromPlaylist(
                          playlist.id,
                          song.id,
                        );
                      },
                      onSetAsPlaylistCover: playlist.id == 'favorites'
                          ? null
                          : () async {
                              try {
                                final bytes =
                                    await CachedArtworkWidget.getArtworkBytes(
                                      song.id,
                                      size: 600,
                                      remoteUrl: song.artworkUrl,
                                    );
                                if (bytes != null && bytes.isNotEmpty) {
                                  final tempDir = await getTemporaryDirectory();
                                  final coverFile = File(
                                    '${tempDir.path}/playlist_${playlist.id}_cover_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                  );
                                  await coverFile.writeAsBytes(bytes);
                                  await playlistNotifier.updatePlaylistCover(
                                    playlist.id,
                                    coverFile.path,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: const Text(
                                          'Carátula actualizada con la portada de la canción',
                                        ),
                                        backgroundColor: tokens.primary,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                } else {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Esta canción no tiene carátula disponible',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Error al asignar portada: $e',
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              }
                            },
                      trailingHandle: ReorderableDragStartListener(
                        index: index,
                        child: JuicyPressable(
                          enableHaptic: true,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: tokens.textSecondary,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 80),
            ],
          ),
          if (songs.length >= 8)
            Positioned(
              top: 0,
              bottom: hasActiveMiniPlayer ? 80 : 0,
              right: 0,
              child: AlphabetScrubber(
                songs: songs,
                scrollController: _scrollController,
                itemHeight: 74.0,
                headerOffset: 320.0,
                tokens: tokens,
              ),
            ),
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
