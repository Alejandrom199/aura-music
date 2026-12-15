import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../domain/entities/song.dart';
import '../../domain/entities/youtube_channel.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/song_list_tile.dart';
import '../widgets/youtube_list_helpers.dart';

/// Videos de un canal de YouTube, del más nuevo al más viejo. Al bajar hasta
/// el final se traen más. Fuera de una party se reproducen en orden; en una
/// party, tocar uno lo agrega a la cola.
class YoutubeChannelScreen extends ConsumerStatefulWidget {
  final YoutubeChannel channel;

  const YoutubeChannelScreen({super.key, required this.channel});

  @override
  ConsumerState<YoutubeChannelScreen> createState() =>
      _YoutubeChannelScreenState();
}

class _YoutubeChannelScreenState extends ConsumerState<YoutubeChannelScreen> {
  /// A cuántos píxeles del final se piden más videos.
  static const double _loadMoreThreshold = 600;

  late YoutubeChannel _channel;
  List<Song> _songs = const [];
  bool _isLoading = true;
  bool _failed = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _channel = widget.channel;
    _load();
    _loadChannel();
  }

  /// La búsqueda trae la foto chica; el canal, la grande.
  Future<void> _loadChannel() async {
    try {
      final channel = await ref
          .read(youtubeRepositoryProvider)
          .channel(widget.channel.id);
      if (mounted) setState(() => _channel = channel);
    } catch (_) {
      // Se queda con los datos de la búsqueda.
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _failed = false;
    });
    try {
      final songs = await ref
          .read(youtubeRepositoryProvider)
          .channelSongs(widget.channel.id);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _hasMore = songs.isNotEmpty;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _isLoading || _isLoadingMore) return;
    setState(() => _isLoadingMore = true);
    try {
      final more = await ref.read(youtubeRepositoryProvider).channelSongsMore();
      if (!mounted) return;
      final seen = _songs.map((s) => s.youtubeId).toSet();
      setState(() {
        _songs = [..._songs, ...more.where((s) => seen.add(s.youtubeId))];
        _hasMore = more.isNotEmpty;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasMore = false;
        _isLoadingMore = false;
      });
    }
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
          _buildBody(tokens, isInParty, hasActiveMiniPlayer ? 104.0 : 24.0),
          if (hasActiveMiniPlayer) FloatingMiniPlayer(tokens: tokens),
        ],
      ),
    );
  }

  Widget _buildBody(
    ComicThemeTokens tokens,
    bool isInParty,
    double bottomPadding,
  ) {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: tokens.primary));
    }
    if (_failed || _songs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.account_circle_rounded,
                size: 56,
                color: tokens.textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                _failed
                    ? 'No se pudo abrir el canal. Revisa tu conexión.'
                    : 'Este canal no tiene videos para escuchar.',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.textSecondary, fontSize: 15),
              ),
              if (_failed)
                TextButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }

    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final footer = _isLoadingMore ? 1 : 0;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < _loadMoreThreshold) _loadMore();
        return false;
      },
      child: ListView.builder(
        padding: EdgeInsets.only(bottom: bottomPadding),
        itemCount: _songs.length + 1 + footer,
        itemBuilder: (context, index) {
          if (index == 0) return _buildHeader(tokens, isInParty);
          if (index > _songs.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(color: tokens.primary),
              ),
            );
          }
          final song = _songs[index - 1];
          return SongListTile(
            key: ValueKey('channel_${song.youtubeId}_$index'),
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
                : () => playerNotifier.playPlaylist(
                    _songs,
                    initialIndex: index - 1,
                  ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(ComicThemeTokens tokens, bool isInParty) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          ChannelAvatar(channel: _channel, tokens: tokens, size: 112),
          const SizedBox(height: 12),
          Text(
            _channel.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Canal de YouTube · lo más nuevo primero',
            style: TextStyle(color: tokens.textSecondary, fontSize: 13),
          ),
          if (!isInParty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.highlight,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(
                  'REPRODUCIR',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                onPressed: () => ref
                    .read(playerNotifierProvider.notifier)
                    .playPlaylist(_songs),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            PartyAddBanner(tokens: tokens),
          ],
        ],
      ),
    );
  }
}

/// Foto redonda del canal, con un ícono si no hay foto.
class ChannelAvatar extends StatelessWidget {
  final YoutubeChannel channel;
  final ComicThemeTokens tokens;
  final double size;

  const ChannelAvatar({
    super.key,
    required this.channel,
    required this.tokens,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: tokens.surfaceLight,
      child: Icon(
        Icons.person_rounded,
        color: tokens.textSecondary,
        size: size * 0.5,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: tokens.border, width: 2),
      ),
      child: ClipOval(
        child: channel.avatarUrl == null
            ? placeholder
            : Image.network(
                channel.avatarUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
