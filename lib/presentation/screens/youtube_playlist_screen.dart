import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/youtube_playlist.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/song_list_tile.dart';
import '../widgets/youtube_list_helpers.dart';

/// Canciones de una playlist de YouTube, con su portada y el botón para
/// guardarla. Fuera de una party se reproduce como lista; en una party se
/// agregan a la cola compartida.
class YoutubePlaylistScreen extends ConsumerStatefulWidget {
  final String playlistId;

  /// Null si se abrió desde un link: los datos se piden a YouTube.
  final YoutubePlaylist? playlist;

  YoutubePlaylistScreen({super.key, required YoutubePlaylist this.playlist})
    : playlistId = playlist.id;

  const YoutubePlaylistScreen.fromLink({super.key, required this.playlistId})
    : playlist = null;

  @override
  ConsumerState<YoutubePlaylistScreen> createState() =>
      _YoutubePlaylistScreenState();
}

class _YoutubePlaylistScreenState extends ConsumerState<YoutubePlaylistScreen> {
  /// Tope de canciones que se leen de la playlist.
  static const int maxSongs = 100;

  late Future<List<Song>> _songs;
  bool _addingAll = false;
  YoutubePlaylist? _info;

  @override
  void initState() {
    super.initState();
    _info = widget.playlist;
    _load();
    // Siempre: trae la portada original (la búsqueda solo da la del primer
    // video) y el nombre si se abrió desde un link.
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    try {
      final info = await ref
          .read(youtubeRepositoryProvider)
          .playlist(widget.playlistId);
      if (!mounted) return;
      setState(() => _info = info);
      // Si está guardada, se actualiza con la portada original.
      ref.read(savedYoutubePlaylistsProvider.notifier).refresh(info);
    } catch (_) {
      // Sin datos se muestra "Playlist"; las canciones cargan aparte.
    }
  }

  void _load() {
    _songs = ref
        .read(youtubeRepositoryProvider)
        .playlistSongs(widget.playlistId, limit: maxSongs);
  }

  /// Portada: la de YouTube o, si no hay, la de la primera canción.
  String? _coverUrl(List<Song> songs) =>
      _info?.thumbnailUrl ?? (songs.isEmpty ? null : songs.first.artworkUrl);

  Future<void> _toggleSaved(List<Song> songs) async {
    // Las que realmente se pueden escuchar (YouTube cuenta también las
    // borradas o privadas).
    final playlist = YoutubePlaylist(
      id: widget.playlistId,
      title: _info?.title ?? 'Playlist',
      videoCount: songs.length,
      thumbnailUrl: _coverUrl(songs),
    );
    final saved = await ref
        .read(savedYoutubePlaylistsProvider.notifier)
        .toggle(playlist);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Guardada en tu biblioteca (pestaña Playlists)'
                : 'Quitada de tu biblioteca',
          ),
        ),
      );
  }

  Future<void> _addAllToParty(List<Song> songs) async {
    setState(() => _addingAll = true);
    final notifier = ref.read(partySessionNotifierProvider.notifier);
    var added = 0;
    // En orden, para que la cola quede igual que la playlist.
    for (final song in songs) {
      if (!mounted) return;
      if (await notifier.addToQueue(song)) added++;
    }
    if (!mounted) return;
    setState(() => _addingAll = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Agregadas a la party: $added de ${songs.length}'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final isInParty = ref.watch(
      partySessionNotifierProvider.select((s) => s.isInParty),
    );
    final hasActiveMiniPlayer = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong != null),
    );

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
      ),
      body: Stack(
        children: [
          FutureBuilder<List<Song>>(
            future: _songs,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Center(
                  child: CircularProgressIndicator(color: tokens.primary),
                );
              }
              final songs = snapshot.data ?? const <Song>[];
              if (snapshot.hasError || songs.isEmpty) {
                return _buildError(tokens, snapshot.hasError);
              }
              return _buildList(
                songs,
                tokens,
                isInParty,
                hasActiveMiniPlayer ? 104.0 : 24.0,
              );
            },
          ),
          if (hasActiveMiniPlayer) FloatingMiniPlayer(tokens: tokens),
        ],
      ),
    );
  }

  Widget _buildError(ComicThemeTokens tokens, bool failed) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.queue_music_rounded,
              size: 56,
              color: tokens.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              failed
                  ? 'No se pudo abrir la playlist. Revisa tu conexión.'
                  : 'Esta playlist no tiene canciones disponibles.',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 15),
            ),
            if (failed)
              TextButton(
                onPressed: () => setState(_load),
                child: const Text('Reintentar'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    List<Song> songs,
    ComicThemeTokens tokens,
    bool isInParty,
  ) {
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final isSaved = ref.watch(
      savedYoutubePlaylistsProvider.select(
        (saved) => saved.any((p) => p.id == widget.playlistId),
      ),
    );
    final cover = _coverUrl(songs);
    final placeholder = ColoredBox(
      color: tokens.surfaceLight,
      child: Icon(
        Icons.queue_music_rounded,
        size: 64,
        color: tokens.textSecondary,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Portada: cuadrada si es la personalizada de la playlist, 16:9 si
          // es la miniatura de un video.
          Container(
            decoration: tokens.comicDecoration(
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: YoutubePlaylist.isCustomCover(cover) ? 1 : 16 / 9,
                child: cover == null
                    ? placeholder
                    : Image.network(
                        cover,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => placeholder,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _info?.title ?? 'Playlist',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${songs.length} canciones · YouTube',
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.highlight,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: _addingAll
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isInParty
                              ? Icons.playlist_add_rounded
                              : Icons.play_arrow_rounded,
                        ),
                  label: Text(
                    isInParty ? 'AGREGAR TODO A LA PARTY' : 'REPRODUCIR TODO',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  onPressed: _addingAll
                      ? null
                      : isInParty
                      ? () => _addAllToParty(songs)
                      : () => playerNotifier.playPlaylist(songs),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.outlined(
                style: IconButton.styleFrom(
                  side: BorderSide(color: tokens.border, width: 1.8),
                  padding: const EdgeInsets.all(12),
                ),
                icon: Icon(
                  isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_add_outlined,
                  color: isSaved ? tokens.highlight : tokens.textPrimary,
                ),
                tooltip: isSaved
                    ? 'Quitar de tu biblioteca'
                    : 'Guardar playlist',
                onPressed: () => _toggleSaved(songs),
              ),
            ],
          ),
          if (isInParty) ...[
            const SizedBox(height: 8),
            PartyAddBanner(tokens: tokens),
          ],
        ],
      ),
    );
  }

  Widget _buildList(
    List<Song> songs,
    ComicThemeTokens tokens,
    bool isInParty,
    double bottomPadding,
  ) {
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);

    return ListView.builder(
      padding: EdgeInsets.only(bottom: bottomPadding),
      itemCount: songs.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return _buildHeader(songs, tokens, isInParty);
        final song = songs[index - 1];
        return SongListTile(
          key: ValueKey('playlist_${song.youtubeId}_$index'),
          song: song,
          isSelected: !isInParty && playerState.currentSong?.id == song.id,
          isPlaying: playerState.isPlaying,
          leadingTrailing: isInParty
              ? Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.playlist_add_rounded,
                    color: tokens.textSecondary,
                    size: 22,
                  ),
                )
              : null,
          onTap: isInParty
              ? () => addSongToParty(context, ref, song)
              : () =>
                    playerNotifier.playPlaylist(songs, initialIndex: index - 1),
        );
      },
    );
  }
}
