import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../application/state/youtube_search_state.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/youtube_channel.dart';
import '../../domain/entities/youtube_playlist.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/song_list_tile.dart';
import '../widgets/youtube_list_helpers.dart';
import 'youtube_channel_screen.dart';
import 'youtube_playlist_screen.dart';

/// Busca canciones y playlists en YouTube. Sin búsqueda muestra
/// recomendaciones. Se busca al enviar (no en cada tecla) para no saturar
/// a YouTube, y al bajar hasta el final se traen más resultados.
class YoutubeSearchScreen extends ConsumerStatefulWidget {
  /// Modo con el que abre (p. ej. playlists desde la biblioteca).
  final YoutubeSearchMode? initialMode;

  const YoutubeSearchScreen({super.key, this.initialMode});

  @override
  ConsumerState<YoutubeSearchScreen> createState() =>
      _YoutubeSearchScreenState();
}

class _YoutubeSearchScreenState extends ConsumerState<YoutubeSearchScreen> {
  /// A cuántos píxeles del final se piden más resultados.
  static const double _loadMoreThreshold = 600;

  late final TextEditingController _queryController;

  @override
  void initState() {
    super.initState();
    // Al volver a la pantalla se conserva la última búsqueda.
    _queryController = TextEditingController(
      text: ref.read(youtubeSearchNotifierProvider).query,
    );
    Future.microtask(() {
      final mode = widget.initialMode;
      if (mode != null) {
        ref.read(youtubeSearchNotifierProvider.notifier).setMode(mode);
      }
      _loadRecommendations();
    });
  }

  /// Relacionadas con la última canción de YouTube que sonó, o populares.
  void _loadRecommendations() {
    final current = ref.read(playerNotifierProvider).currentSong;
    final seed = (current?.isYoutube ?? false) ? current!.youtubeId : null;
    ref
        .read(youtubeSearchNotifierProvider.notifier)
        .loadRecommendations(seedVideoId: seed);
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final playlistId = YoutubePlaylist.idFromLink(_queryController.text);
    if (playlistId != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              YoutubePlaylistScreen.fromLink(playlistId: playlistId),
        ),
      );
      return;
    }
    ref
        .read(youtubeSearchNotifierProvider.notifier)
        .search(_queryController.text);
  }

  void _clear() {
    _queryController.clear();
    ref.read(youtubeSearchNotifierProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final searchState = ref.watch(youtubeSearchNotifierProvider);
    final hasActiveMiniPlayer = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong != null),
    );
    final isInParty = ref.watch(
      partySessionNotifierProvider.select((s) => s.isInParty),
    );

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        titleSpacing: 0,
        title: TextField(
          controller: _queryController,
          autofocus: false,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _submit(),
          style: TextStyle(color: tokens.textPrimary),
          decoration: InputDecoration(
            hintText: 'Buscar o pegar link de playlist...',
            hintStyle: TextStyle(color: tokens.textSecondary),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (searchState.hasSearched)
            IconButton(
              icon: Icon(Icons.close_rounded, color: tokens.textPrimary),
              tooltip: 'Limpiar',
              onPressed: _clear,
            ),
          IconButton(
            icon: Icon(Icons.search_rounded, color: tokens.textPrimary),
            tooltip: 'Buscar',
            onPressed: _submit,
          ),
        ],
      ),
      body: Stack(
        children: [
          BarcelonaWatermark(bottomPadding: hasActiveMiniPlayer ? 80 : 0),
          Column(
            children: [
              _ModeSelector(mode: searchState.mode, tokens: tokens),
              if (isInParty) PartyAddBanner(tokens: tokens),
              Expanded(
                child: _buildBody(
                  searchState,
                  tokens,
                  hasActiveMiniPlayer,
                  isInParty,
                ),
              ),
            ],
          ),
          if (hasActiveMiniPlayer) FloatingMiniPlayer(tokens: tokens),
        ],
      ),
    );
  }

  Widget _buildBody(
    YoutubeSearchState searchState,
    ComicThemeTokens tokens,
    bool hasActiveMiniPlayer,
    bool isInParty,
  ) {
    final bottomPadding = hasActiveMiniPlayer ? 104.0 : 24.0;

    if (searchState.isLoading) {
      return Center(child: CircularProgressIndicator(color: tokens.primary));
    }

    if (searchState.errorMessage != null) {
      return _buildMessage(
        tokens,
        icon: Icons.wifi_off_rounded,
        text: searchState.errorMessage!,
        action: TextButton(onPressed: _submit, child: const Text('Reintentar')),
      );
    }

    if (!searchState.hasSearched) {
      return _buildRecommendations(
        searchState,
        tokens,
        bottomPadding,
        isInParty,
      );
    }

    if (searchState.mode == YoutubeSearchMode.channels) {
      if (searchState.channels.isEmpty) {
        return _buildMessage(
          tokens,
          icon: Icons.search_off_rounded,
          text: 'Sin canales para "${searchState.query}".',
        );
      }
      return ListView.builder(
        padding: EdgeInsets.only(top: 8, bottom: bottomPadding),
        itemCount: searchState.channels.length,
        itemBuilder: (context, index) =>
            _ChannelTile(channel: searchState.channels[index], tokens: tokens),
      );
    }

    if (searchState.mode == YoutubeSearchMode.playlists) {
      if (searchState.playlists.isEmpty) {
        return _buildMessage(
          tokens,
          icon: Icons.search_off_rounded,
          text: 'Sin playlists para "${searchState.query}".',
        );
      }
      return ListView.builder(
        padding: EdgeInsets.only(top: 8, bottom: bottomPadding),
        itemCount: searchState.playlists.length,
        itemBuilder: (context, index) => _PlaylistTile(
          playlist: searchState.playlists[index],
          tokens: tokens,
        ),
      );
    }

    if (searchState.results.isEmpty) {
      return _buildMessage(
        tokens,
        icon: Icons.search_off_rounded,
        text: 'Sin resultados para "${searchState.query}".',
      );
    }

    // Al acercarse al final se piden más resultados.
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < _loadMoreThreshold) {
          ref.read(youtubeSearchNotifierProvider.notifier).loadMore();
        }
        return false;
      },
      child: _buildSongList(
        searchState.results,
        tokens,
        bottomPadding,
        isInParty,
        footer: searchState.isLoadingMore
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: tokens.primary),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildRecommendations(
    YoutubeSearchState searchState,
    ComicThemeTokens tokens,
    double bottomPadding,
    bool isInParty,
  ) {
    if (searchState.isLoadingRecommendations &&
        searchState.recommendations.isEmpty) {
      return Center(child: CircularProgressIndicator(color: tokens.primary));
    }
    if (searchState.recommendations.isEmpty) {
      return _buildMessage(
        tokens,
        icon: Icons.smart_display_rounded,
        text:
            'Busca una canción, artista o playlist para escucharla desde YouTube.',
      );
    }
    return _buildSongList(
      searchState.recommendations,
      tokens,
      bottomPadding,
      isInParty,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          searchState.recommendationsSeed != null
              ? 'RECOMENDADO PARA TI'
              : 'POPULARES AHORA',
          style: TextStyle(
            color: tokens.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _buildSongList(
    List<Song> songs,
    ComicThemeTokens tokens,
    double bottomPadding,
    bool isInParty, {
    Widget? header,
    Widget? footer,
  }) {
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final extra = (header == null ? 0 : 1) + (footer == null ? 0 : 1);

    return ListView.builder(
      padding: EdgeInsets.only(top: 8, bottom: bottomPadding),
      itemCount: songs.length + extra,
      itemBuilder: (context, index) {
        if (header != null && index == 0) return header;
        final songIndex = header != null ? index - 1 : index;
        if (songIndex >= songs.length) return footer!;
        final song = songs[songIndex];
        return SongListTile(
          key: ValueKey('youtube_${song.youtubeId}_$songIndex'),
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
          // Fuera de una party, solo esa canción: los demás resultados no son
          // una lista que el usuario haya elegido escuchar seguida.
          onTap: isInParty
              ? () => addSongToParty(context, ref, song)
              : () => playerNotifier.playSong(song),
        );
      },
    );
  }

  Widget _buildMessage(
    ComicThemeTokens tokens, {
    required IconData icon,
    required String text,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: tokens.textSecondary),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 15),
            ),
            if (action != null) ...[const SizedBox(height: 8), action],
          ],
        ),
      ),
    );
  }
}

/// Canciones | Playlists.
class _ModeSelector extends ConsumerWidget {
  final YoutubeSearchMode mode;
  final ComicThemeTokens tokens;

  const _ModeSelector({required this.mode, required this.tokens});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = tokens.highlight;
    Widget chip(String label, IconData icon, YoutubeSearchMode value) {
      final selected = mode == value;
      return ChoiceChip(
        avatar: Icon(
          icon,
          size: 18,
          color: selected ? Colors.white : tokens.textPrimary,
        ),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: accent,
        backgroundColor: tokens.surface,
        labelStyle: TextStyle(
          color: selected ? Colors.white : tokens.textPrimary,
          fontWeight: FontWeight.w800,
        ),
        side: BorderSide(color: tokens.border, width: 1.5),
        onSelected: (_) =>
            ref.read(youtubeSearchNotifierProvider.notifier).setMode(value),
      );
    }

    // Desplazable: en pantallas angostas no caben los tres.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          chip('Canciones', Icons.music_note_rounded, YoutubeSearchMode.songs),
          const SizedBox(width: 8),
          chip(
            'Playlists',
            Icons.queue_music_rounded,
            YoutubeSearchMode.playlists,
          ),
          const SizedBox(width: 8),
          chip(
            'Canales',
            Icons.account_circle_rounded,
            YoutubeSearchMode.channels,
          ),
        ],
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  final YoutubePlaylist playlist;
  final ComicThemeTokens tokens;

  const _PlaylistTile({required this.playlist, required this.tokens});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 64,
      height: 48,
      color: tokens.surfaceLight,
      child: Icon(Icons.queue_music_rounded, color: tokens.textSecondary),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: tokens.comicDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14),
        customBorderWidth: 1.8,
        customShadowOffset: const Offset(1.8, 1.8),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: playlist.thumbnailUrl == null
                ? placeholder
                : Image.network(
                    playlist.thumbnailUrl!,
                    width: 64,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
          ),
          title: Text(
            playlist.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          subtitle: Text(
            '${playlist.videoCount} canciones',
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: tokens.textSecondary,
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => YoutubePlaylistScreen(playlist: playlist),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChannelTile extends StatelessWidget {
  final YoutubeChannel channel;
  final ComicThemeTokens tokens;

  const _ChannelTile({required this.channel, required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: tokens.comicDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(14),
        customBorderWidth: 1.8,
        customShadowOffset: const Offset(1.8, 1.8),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: ChannelAvatar(channel: channel, tokens: tokens, size: 48),
          title: Text(
            channel.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            'Canal de YouTube',
            style: TextStyle(color: tokens.textSecondary, fontSize: 12),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: tokens.textSecondary,
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => YoutubeChannelScreen(channel: channel),
            ),
          ),
        ),
      ),
    );
  }
}
