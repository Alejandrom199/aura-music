import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../domain/entities/song.dart';
import '../screens/album_detail_screen.dart';
import '../theme/comic_theme_tokens.dart';
import 'add_to_playlist_dialog.dart';
import 'cached_artwork_widget.dart';
import 'song_details_dialog.dart';

class SongOptionsBottomSheet extends ConsumerWidget {
  final Song song;
  final VoidCallback? onRemoveFromPlaylist;
  final VoidCallback? onSetAsPlaylistCover;

  const SongOptionsBottomSheet({
    super.key,
    required this.song,
    this.onRemoveFromPlaylist,
    this.onSetAsPlaylistCover,
  });

  static Future<void> show({
    required BuildContext context,
    required Song song,
    VoidCallback? onRemoveFromPlaylist,
    VoidCallback? onSetAsPlaylistCover,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SongOptionsBottomSheet(
        song: song,
        onRemoveFromPlaylist: onRemoveFromPlaylist,
        onSetAsPlaylistCover: onSetAsPlaylistCover,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: tokens.border, width: tokens.borderWidth),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            offset: const Offset(0, -3),
            blurRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: tokens.textSecondary.withAlpha(100),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header con carátula, título y artista
              Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 2.0),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedArtworkWidget(
                        id: song.id,
                        remoteUrl: song.artworkUrl,
                        width: 50,
                        height: 50,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: tokens.surfaceLight),

              // Opción 0: Me gusta / Favorito
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 2),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tokens.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tokens.border, width: 1.5),
                  ),
                  child:
                      ref.watch(
                        playlistNotifierProvider.select(
                          (s) => s.isFavorite(song.id),
                        ),
                      )
                      ? const Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(
                              Icons.favorite_rounded,
                              color: Colors.black,
                              size: 25,
                            ),
                            Icon(
                              Icons.favorite_rounded,
                              color: ComicThemeTokens.comicHeartRed,
                              size: 20,
                            ),
                          ],
                        )
                      : Icon(
                          Icons.favorite_border_rounded,
                          color: tokens.textPrimary,
                          size: 24,
                        ),
                ),
                title: Text(
                  ref.watch(
                        playlistNotifierProvider.select(
                          (s) => s.isFavorite(song.id),
                        ),
                      )
                      ? 'Eliminar de Música que te gustó'
                      : 'Añadir a Música que te gustó',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  ref
                      .read(playlistNotifierProvider.notifier)
                      .toggleFavorite(song);
                  Navigator.of(context).pop();
                },
              ),

              // Opción 1: Añadir a playlist
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 2),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tokens.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tokens.border, width: 1.5),
                  ),
                  child: Icon(
                    Icons.playlist_add_rounded,
                    color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                    size: 28,
                  ),
                ),
                title: Text(
                  'Añadir a playlist...',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  AddToPlaylistDialog.show(context, song);
                },
              ),

              // Opción 2: Reproducir a continuación (sin reinicios y sin SnackBar invasivo)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 2),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tokens.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tokens.border, width: 1.5),
                  ),
                  child: Icon(
                    Icons.playlist_play_rounded,
                    color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                    size: 28,
                  ),
                ),
                title: Text(
                  'Reproducir a continuación',
                  style: TextStyle(
                    color: tokens.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  ref
                      .read(playerNotifierProvider.notifier)
                      .insertNextInQueue(song);
                  Navigator.of(context).pop();
                },
              ),

              // Opción 3: Ir al álbum (las de YouTube no tienen álbum local)
              if (!song.isYoutube &&
                  song.album.isNotEmpty &&
                  song.album != '<unknown>' &&
                  song.album != 'Álbum desconocido')
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 2),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: Icon(
                      Icons.album_rounded,
                      color: tokens.isDark
                          ? tokens.primary
                          : tokens.textPrimary,
                      size: 26,
                    ),
                  ),
                  title: Text(
                    'Ir al álbum',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    song.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    final allSongs = ref.read(libraryNotifierProvider).allSongs;
                    final albumSongs = allSongs
                        .where(
                          (s) =>
                              s.album.trim().toLowerCase() ==
                              song.album.trim().toLowerCase(),
                        )
                        .toList();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AlbumDetailScreen(
                          albumName: song.album,
                          albumArtist: song.artist,
                          songs: albumSongs.isNotEmpty ? albumSongs : [song],
                        ),
                      ),
                    );
                  },
                ),

              // Opción 4: Detalles y metadatos (edita el archivo local)
              if (!song.isYoutube)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 2),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: tokens.isDark
                          ? tokens.primary
                          : tokens.textPrimary,
                      size: 26,
                    ),
                  ),
                  title: Text(
                    'Detalles y metadatos',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Editar título, artista, álbum y ver formato',
                    style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    SongDetailsDialog.show(context, song);
                  },
                ),

              // Opción opcional: Usar como portada de la lista
              if (onSetAsPlaylistCover != null)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 2),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: Icon(
                      Icons.image_outlined,
                      color: tokens.isDark
                          ? tokens.primary
                          : tokens.textPrimary,
                      size: 26,
                    ),
                  ),
                  title: Text(
                    'Usar como portada de la lista',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    onSetAsPlaylistCover!();
                  },
                ),

              // Opción opcional: Quitar de la playlist (si viene desde PlaylistDetailScreen)
              if (onRemoveFromPlaylist != null)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 2),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.redAccent,
                      size: 26,
                    ),
                  ),
                  title: const Text(
                    'Eliminar de esta lista',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    onRemoveFromPlaylist!();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
