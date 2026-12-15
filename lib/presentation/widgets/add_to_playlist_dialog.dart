import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../domain/entities/song.dart';
import 'create_playlist_dialog.dart';

class AddToPlaylistDialog extends ConsumerWidget {
  final Song song;

  const AddToPlaylistDialog({super.key, required this.song});

  static Future<void> show(BuildContext context, Song song) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => AddToPlaylistDialog(song: song),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistState = ref.watch(playlistNotifierProvider);
    final playlistNotifier = ref.read(playlistNotifierProvider.notifier);
    final playlists = playlistState.playlists;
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
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: tokens.textSecondary.withAlpha(100),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Añadir a lista de reproducción',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: tokens.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: tokens.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Botón Crear Nueva Lista
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tokens.isDark
                        ? tokens.primary.withAlpha(40)
                        : tokens.surfaceLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tokens.border, width: 1.5),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                    size: 24,
                  ),
                ),
                title: Text(
                  'Nueva lista de reproducción',
                  style: TextStyle(
                    color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                onTap: () async {
                  final result = await CreatePlaylistDialog.show(context);
                  if (result != null && context.mounted) {
                    final newPlaylist = await playlistNotifier.createPlaylist(
                      result.name,
                      coverPath: result.coverPath,
                    );
                    if (newPlaylist != null && context.mounted) {
                      await playlistNotifier.addSongToPlaylist(
                        newPlaylist.id,
                        song,
                      );
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Añadida a "${result.name}"'),
                            backgroundColor: tokens.surfaceLight,
                          ),
                        );
                      }
                    }
                  }
                },
              ),
              Divider(color: tokens.surfaceLight),
              // Listas existentes
              if (playlists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No tienes ninguna lista creada todavía',
                      style: TextStyle(color: tokens.textSecondary),
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.4,
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlists.length,
                    itemBuilder: (context, index) {
                      final playlist = playlists[index];
                      final alreadyIn = playlist.songs.any(
                        (s) => s.id == song.id,
                      );

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: tokens.surfaceLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: tokens.border, width: 1),
                          ),
                          child: Icon(
                            Icons.queue_music_rounded,
                            color: tokens.textSecondary,
                          ),
                        ),
                        title: Text(
                          playlist.name,
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${playlist.songCount} canciones',
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: alreadyIn
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: tokens.primary,
                                size: 20,
                              )
                            : null,
                        onTap: () async {
                          await playlistNotifier.addSongToPlaylist(
                            playlist.id,
                            song,
                          );
                          if (context.mounted) {
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  alreadyIn
                                      ? 'La canción ya estaba en "${playlist.name}"'
                                      : 'Añadida a "${playlist.name}"',
                                ),
                                backgroundColor: tokens.surfaceLight,
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
