import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/alphabet_scrubber.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/comic_box.dart';
import '../widgets/juicy_pressable.dart';

/// Pantalla Cómic para seleccionar y enlazar canciones a un álbum propio.
class AlbumSongPickerScreen extends ConsumerStatefulWidget {
  final String? albumId;
  final String albumTitle;
  final List<int> initialSelectedSongIds;

  const AlbumSongPickerScreen({
    super.key,
    this.albumId,
    required this.albumTitle,
    this.initialSelectedSongIds = const [],
  });

  @override
  ConsumerState<AlbumSongPickerScreen> createState() =>
      _AlbumSongPickerScreenState();
}

class _AlbumSongPickerScreenState extends ConsumerState<AlbumSongPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<int> _selectedSongIds = <int>{};
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _selectedSongIds.addAll(widget.initialSelectedSongIds);
    _searchController.addListener(() {
      setState(() {
        _filterQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleSelection(int songId) {
    setState(() {
      if (_selectedSongIds.contains(songId)) {
        _selectedSongIds.remove(songId);
      } else {
        _selectedSongIds.add(songId);
      }
    });
  }

  void _toggleSelectAll(List<Song> visibleSongs) {
    setState(() {
      final allVisibleSelected = visibleSongs.every(
        (s) => _selectedSongIds.contains(s.id),
      );
      if (allVisibleSelected) {
        for (final s in visibleSongs) {
          _selectedSongIds.remove(s.id);
        }
      } else {
        for (final s in visibleSongs) {
          _selectedSongIds.add(s.id);
        }
      }
    });
  }

  Future<void> _handleConfirm() async {
    final resultIds = _selectedSongIds.toList();
    if (widget.albumId != null) {
      await ref
          .read(customAlbumNotifierProvider.notifier)
          .setSongsForAlbum(widget.albumId!, resultIds);
    }
    if (mounted) {
      Navigator.of(context).pop(resultIds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final allSongs = ref.watch(libraryNotifierProvider).allSongs;

    final visibleSongs = allSongs.where((song) {
      if (_filterQuery.isEmpty) return true;
      final title = song.title.toLowerCase();
      final artist = song.artist.toLowerCase();
      final album = song.album.toLowerCase();
      return title.contains(_filterQuery) ||
          artist.contains(_filterQuery) ||
          album.contains(_filterQuery);
    }).toList();

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enlazar Canciones',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            Text(
              widget.albumTitle,
              style: TextStyle(
                fontSize: 12,
                color: tokens.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          if (visibleSongs.isNotEmpty)
            TextButton(
              onPressed: () => _toggleSelectAll(visibleSongs),
              child: Text(
                visibleSongs.every((s) => _selectedSongIds.contains(s.id))
                    ? 'Desmarcar'
                    : 'Marcar todas',
                style: TextStyle(
                  color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          const BarcelonaWatermark(),
          Column(
            children: [
              // Barra de búsqueda cómic
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: ComicBox(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: tokens.textSecondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: TextStyle(color: tokens.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Buscar por canción o artista...',
                            hintStyle: TextStyle(
                              color: tokens.textSecondary.withAlpha(150),
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        GestureDetector(
                          onTap: () => _searchController.clear(),
                          child: Icon(
                            Icons.close_rounded,
                            color: tokens.textSecondary,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Contador de seleccionadas
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_selectedSongIds.length} de ${allSongs.length} seleccionadas',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tokens.textSecondary,
                      ),
                    ),
                    if (_selectedSongIds.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _selectedSongIds.clear()),
                        child: Text(
                          'Limpiar',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ComicThemeTokens.comicHeartRed,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Lista de canciones con Alphabet Scrubber
              Expanded(
                child: visibleSongs.isEmpty
                    ? Center(
                        child: Text(
                          'No se encontraron canciones',
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : Stack(
                        children: [
                          ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.only(
                              left: 14,
                              right: 36,
                              top: 6,
                              bottom: 90,
                            ),
                            itemCount: visibleSongs.length,
                            itemBuilder: (context, index) {
                              final song = visibleSongs[index];
                              final isSelected = _selectedSongIds.contains(
                                song.id,
                              );

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: JuicyPressable(
                                  onTap: () => _toggleSelection(song.id),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? (tokens.isDark
                                                ? tokens.surfaceLight
                                                : tokens.surface)
                                          : tokens.surface,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? tokens.primary
                                            : tokens.border,
                                        width: isSelected ? 2.2 : 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: isSelected
                                              ? (tokens.isDark
                                                    ? tokens.primary.withAlpha(
                                                        80,
                                                      )
                                                    : tokens.comicShadow)
                                              : tokens.comicShadow,
                                          offset: const Offset(2, 2),
                                          blurRadius: 0,
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        // Casilla de verificación Cómic [✓]
                                        Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? tokens.primary
                                                : tokens.surfaceLight,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: tokens.border,
                                              width: 1.8,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: isSelected
                                              ? Icon(
                                                  Icons.check_rounded,
                                                  size: 18,
                                                  color: tokens
                                                      .primaryButtonForeground,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 12),
                                        // Carátula
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: CachedArtworkWidget(
                                            id: song.id,
                                            albumName: song.album,
                                            width: 44,
                                            height: 44,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        // Título y artista
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                song.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: tokens.textPrimary,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${song.artist} • ${song.album}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: tokens.textSecondary,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          DurationFormatter.format(
                                            song.duration,
                                          ),
                                          style: TextStyle(
                                            color: tokens.textSecondary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          // Abecedario lateral
                          Positioned(
                            right: 2,
                            top: 0,
                            bottom: 90,
                            child: AlphabetScrubber(
                              songs: visibleSongs,
                              scrollController: _scrollController,
                              tokens: tokens,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),

          // Botón flotante inferior para guardar enlace
          Positioned(
            left: 20,
            right: 20,
            bottom: 18,
            child: JuicyPressable(
              onTap: _handleConfirm,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: tokens.primary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.border, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: tokens.comicShadow,
                      offset: const Offset(4, 4),
                      blurRadius: 0,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'Enlazar ${_selectedSongIds.length} ${_selectedSongIds.length == 1 ? 'canción' : 'canciones'} al Álbum',
                  style: TextStyle(
                    color: tokens.primaryButtonForeground,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
