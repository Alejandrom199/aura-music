import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../domain/entities/listening_history.dart';
import '../../domain/entities/song.dart';
import '../screens/youtube_search_screen.dart';
import '../theme/comic_theme_tokens.dart';
import 'cached_artwork_widget.dart';
import 'song_list_tile.dart';
import 'youtube_list_helpers.dart';

/// Inicio personalizado, armado con lo que el usuario escucha en este
/// teléfono: lo reciente, lo que más oye, sus artistas y "Para ti"
/// (relacionadas en YouTube con lo que más le gusta).
class HomeTab extends ConsumerWidget {
  final bool hasActiveMiniPlayer;

  const HomeTab({super.key, required this.hasActiveMiniPlayer});

  /// Canciones de "Lo que más escuchas" que se muestran.
  static const int _frequentShown = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final history = ref.watch(listeningHistoryProvider);
    if (history.isEmpty) return _EmptyHome(tokens: tokens);

    final recent = history.recent();
    final frequent = history.frequent(limit: _frequentShown);
    final artists = history.topArtists();
    final seed = history.recommendationSeed();

    return ListView(
      padding: EdgeInsets.only(top: 8, bottom: hasActiveMiniPlayer ? 96 : 24),
      children: [
        _SectionTitle('ESCUCHADO RECIENTEMENTE', tokens: tokens),
        _SongCarousel(songs: recent, tokens: tokens),
        if (seed != null) _ForYouSection(seed: seed, tokens: tokens),
        if (frequent.isNotEmpty) ...[
          _SectionTitle('LO QUE MÁS ESCUCHAS', tokens: tokens),
          for (var i = 0; i < frequent.length; i++)
            _FrequentTile(
              record: frequent[i],
              onTap: () => playFromHome(
                context,
                ref,
                frequent.map((r) => r.song).toList(),
                i,
              ),
              tokens: tokens,
            ),
        ],
        if (artists.isNotEmpty) ...[
          _SectionTitle('TUS ARTISTAS', tokens: tokens),
          _ArtistCarousel(artists: artists, tokens: tokens),
        ],
      ],
    );
  }
}

/// Fuera de una party, reproduce [songs] desde [index]; en una party, agrega
/// esa canción a la cola compartida.
void playFromHome(
  BuildContext context,
  WidgetRef ref,
  List<Song> songs,
  int index,
) {
  final isInParty = ref.read(partySessionNotifierProvider).isInParty;
  if (isInParty) {
    addSongToParty(context, ref, songs[index]);
  } else {
    ref
        .read(playerNotifierProvider.notifier)
        .playPlaylist(songs, initialIndex: index);
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final ComicThemeTokens tokens;

  const _SectionTitle(this.text, {required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style: TextStyle(
          color: tokens.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Fila horizontal de portadas grandes.
class _SongCarousel extends ConsumerWidget {
  final List<Song> songs;
  final ComicThemeTokens tokens;

  const _SongCarousel({required this.songs, required this.tokens});

  static const double _cardSize = 132;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: _cardSize + 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: songs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final song = songs[index];
          return GestureDetector(
            onTap: () => playFromHome(context, ref, songs, index),
            child: SizedBox(
              width: _cardSize,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: tokens.comicDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(14),
                      customBorderWidth: 1.8,
                      customShadowOffset: const Offset(2, 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _Artwork(
                        song: song,
                        size: _cardSize,
                        tokens: tokens,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Para ti": relacionadas en YouTube con la canción semilla, sin las que
/// ya escuchó. Si YouTube no responde, la sección no aparece.
class _ForYouSection extends ConsumerWidget {
  final Song seed;
  final ComicThemeTokens tokens;

  const _ForYouSection({required this.seed, required this.tokens});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(forYouProvider(seed));
    final history = ref.watch(listeningHistoryProvider);
    return related.when(
      loading: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionTitle('PARA TI', tokens: tokens),
          SizedBox(
            height: 80,
            child: Center(
              child: CircularProgressIndicator(color: tokens.primary),
            ),
          ),
        ],
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (songs) {
        final fresh = songs.where((s) => !history.contains(s)).toList();
        if (fresh.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(
              'PARA TI · PORQUE ESCUCHAS ${seed.artist.toUpperCase()}',
              tokens: tokens,
            ),
            _SongCarousel(songs: fresh, tokens: tokens),
          ],
        );
      },
    );
  }
}

class _FrequentTile extends StatelessWidget {
  final PlayRecord record;
  final VoidCallback onTap;
  final ComicThemeTokens tokens;

  const _FrequentTile({
    required this.record,
    required this.onTap,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return SongListTile(
      song: record.song,
      isSelected: false,
      isPlaying: false,
      leadingTrailing: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Text(
          '${record.playCount}×',
          style: TextStyle(
            color: tokens.highlight,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ),
      onTap: onTap,
    );
  }
}

/// Fila de artistas en círculo; al tocar uno suenan sus canciones.
class _ArtistCarousel extends ConsumerWidget {
  final List<TopArtist> artists;
  final ComicThemeTokens tokens;

  const _ArtistCarousel({required this.artists, required this.tokens});

  static const double _avatarSize = 88;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: _avatarSize + 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: artists.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final artist = artists[index];
          return GestureDetector(
            onTap: () => playFromHome(context, ref, artist.songs, 0),
            child: SizedBox(
              width: _avatarSize,
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.border, width: 2),
                    ),
                    child: ClipOval(
                      child: _Artwork(
                        song: artist.topSong,
                        size: _avatarSize,
                        tokens: tokens,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    artist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    artist.playCount == 1
                        ? '1 escucha'
                        : '${artist.playCount} escuchas',
                    style: TextStyle(color: tokens.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Portada de la canción (miniatura de YouTube o carátula local).
class _Artwork extends StatelessWidget {
  final Song song;
  final double size;
  final ComicThemeTokens tokens;

  const _Artwork({
    required this.song,
    required this.size,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return CachedArtworkWidget(
      id: song.id,
      albumName: song.album,
      remoteUrl: song.artworkUrl,
      width: size,
      height: size,
      nullArtworkWidget: Container(
        width: size,
        height: size,
        color: tokens.surfaceLight,
        child: Icon(
          Icons.music_note_rounded,
          color: tokens.textSecondary,
          size: size * 0.4,
        ),
      ),
    );
  }
}

class _EmptyHome extends StatelessWidget {
  final ComicThemeTokens tokens;

  const _EmptyHome({required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 56,
              color: tokens.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              'Escucha algo y aquí aparecerá lo que más te gusta: '
              'lo reciente, tus favoritas y recomendaciones para ti.',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textSecondary, fontSize: 15),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: tokens.highlight,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.smart_display_rounded),
              label: const Text(
                'BUSCAR EN YOUTUBE',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const YoutubeSearchScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
