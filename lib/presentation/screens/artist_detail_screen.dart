import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/mini_player.dart';
import '../widgets/song_list_tile.dart';

class ArtistDetailScreen extends ConsumerWidget {
  final String artistName;
  final List<Song> songs;

  const ArtistDetailScreen({
    super.key,
    required this.artistName,
    required this.songs,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final ComicThemeTokens tokens = ref.watch(themeTokensProvider);

    final totalDurationMs = songs.fold<int>(0, (sum, s) => sum + s.durationMs);
    final hasActiveMiniPlayer = playerState.currentSong != null;

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        title: Text(
          'Artista',
          style: TextStyle(
            color: tokens.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
      ),
      body: Stack(
        children: [
          BarcelonaWatermark(bottomPadding: hasActiveMiniPlayer ? 80 : 0),
          ListView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: hasActiveMiniPlayer ? 104 : 24,
            ),
            children: [
              // Portada / Avatar de Cómic del Artista
              Center(
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: tokens.border, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: tokens.comicShadow,
                        blurRadius: 0,
                        offset: const Offset(4, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: songs.isNotEmpty
                        ? CachedArtworkWidget(
                            id: songs.first.id,
                            width: 140,
                            height: 140,
                            nullArtworkWidget: Container(
                              color: tokens.surfaceLight,
                              alignment: Alignment.center,
                              child: Text(
                                artistName.isNotEmpty
                                    ? artistName[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: tokens.isDark
                                      ? tokens.primary
                                      : tokens.textPrimary,
                                  fontSize: 56,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          )
                        : Container(
                            color: tokens.surfaceLight,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.person_rounded,
                              size: 64,
                              color: tokens.textSecondary,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Nombre del Artista
              Center(
                child: Text(
                  artistName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // Subtítulo con cantidad de canciones y duración
              Center(
                child: Text(
                  '${songs.length} ${songs.length == 1 ? 'canción' : 'canciones'} • ${DurationFormatter.formatFromMs(totalDurationMs)}',
                  style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                ),
              ),
              const SizedBox(height: 20),

              // Botones Cómic de acción: Reproducir y Aleatorio
              if (songs.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.primary,
                        foregroundColor: tokens.primaryButtonForeground,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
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
                          horizontal: 22,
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
                        final shuffled = List<Song>.from(songs)..shuffle();
                        playerNotifier.playPlaylist(shuffled, initialIndex: 0);
                      },
                    ),
                  ],
                ),
              const SizedBox(height: 24),

              // Título de la lista
              Text(
                'CANCIONES',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),

              // Lista de canciones del artista
              ...songs.asMap().entries.map((entry) {
                final idx = entry.key;
                final song = entry.value;
                final isCurrent = playerState.currentSong?.id == song.id;

                return SongListTile(
                  key: ValueKey('artist_song_${song.id}_$idx'),
                  song: song,
                  isSelected: isCurrent,
                  isPlaying: playerState.isPlaying,
                  onTap: () {
                    playerNotifier.playPlaylist(songs, initialIndex: idx);
                  },
                );
              }),
            ],
          ),

          // Mini reproductor flotante con desenfoque cómic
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
