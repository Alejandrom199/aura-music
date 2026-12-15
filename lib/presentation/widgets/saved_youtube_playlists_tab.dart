import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../application/state/youtube_search_state.dart';
import '../../domain/entities/youtube_playlist.dart';
import '../screens/youtube_playlist_screen.dart';
import '../screens/youtube_search_screen.dart';
import '../theme/comic_theme_tokens.dart';

/// Etiqueta de la pestaña: "Playlists" y cuántas hay guardadas.
class SavedYoutubePlaylistsTabLabel extends ConsumerWidget {
  const SavedYoutubePlaylistsTabLabel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final count = ref.watch(savedYoutubePlaylistsProvider).length;
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Playlists',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          if (count > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.border, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: tokens.comicShadow,
                    offset: const Offset(1.2, 1.2),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Playlists de YouTube que el usuario guardó para escuchar luego.
class SavedYoutubePlaylistsTab extends ConsumerWidget {
  final bool hasActiveMiniPlayer;

  const SavedYoutubePlaylistsTab({
    super.key,
    required this.hasActiveMiniPlayer,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final playlists = ref.watch(savedYoutubePlaylistsProvider);

    if (playlists.isEmpty) return _EmptyState(tokens: tokens);

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(12, 12, 12, hasActiveMiniPlayer ? 85 : 16),
      itemCount: playlists.length,
      itemBuilder: (context, index) => _SavedPlaylistCard(
        key: ValueKey(playlists[index].id),
        playlist: playlists[index],
        tokens: tokens,
      ),
    );
  }
}

class _SavedPlaylistCard extends ConsumerWidget {
  final YoutubePlaylist playlist;
  final ComicThemeTokens tokens;

  const _SavedPlaylistCard({
    super.key,
    required this.playlist,
    required this.tokens,
  });

  void _remove(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(savedYoutubePlaylistsProvider.notifier);
    notifier.toggle(playlist);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Quitada: ${playlist.title}'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => notifier.toggle(playlist),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeholder = Container(
      color: tokens.surfaceLight,
      child: Icon(Icons.queue_music_rounded, color: tokens.textSecondary),
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: tokens.comicDecoration(
        borderRadius: BorderRadius.circular(16),
        customBorderWidth: 1.8,
        customShadowOffset: const Offset(2, 2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => YoutubePlaylistScreen(playlist: playlist),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    // Portada personalizada: cuadrada; miniatura de video: 16:9.
                    width: YoutubePlaylist.isCustomCover(playlist.thumbnailUrl)
                        ? 54
                        : 96,
                    height: 54,
                    child: playlist.thumbnailUrl == null
                        ? placeholder
                        : Image.network(
                            playlist.thumbnailUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => placeholder,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        playlist.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${playlist.videoCount} canciones · YouTube',
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.bookmark_rounded, color: tokens.highlight),
                  tooltip: 'Quitar de tu biblioteca',
                  onPressed: () => _remove(context, ref),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final ComicThemeTokens tokens;

  const _EmptyState({required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bookmarks_outlined,
              size: 56,
              color: tokens.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              'Aún no guardas playlists de YouTube.\n'
              'Abre una y toca el marcador para tenerla aquí.',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 15),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: tokens.highlight,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.search_rounded),
              label: const Text(
                'BUSCAR PLAYLISTS',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const YoutubeSearchScreen(
                    initialMode: YoutubeSearchMode.playlists,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
