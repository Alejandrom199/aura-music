import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../widgets/alphabet_scrubber.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/comic_box.dart';
import '../widgets/juicy_pressable.dart';

/// Pantalla Cómic para seleccionar canciones masivamente para una playlist.
/// Cuenta con:
/// - Buscador en tiempo real
/// - Casillas de verificación estilo cómic con visto [✓]
/// - Barra vertical lateral de abecedario instantánea O(1)
/// - Botón flotante inferior para añadir las canciones seleccionadas
class PlaylistSongPickerScreen extends ConsumerStatefulWidget {
  final String playlistId;
  final String playlistName;

  const PlaylistSongPickerScreen({
    super.key,
    required this.playlistId,
    required this.playlistName,
  });

  @override
  ConsumerState<PlaylistSongPickerScreen> createState() =>
      _PlaylistSongPickerScreenState();
}

class _PlaylistSongPickerScreenState
    extends ConsumerState<PlaylistSongPickerScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<int> _selectedSongIds = <int>{};
  final Set<int> _alreadyInPlaylistIds = <int>{};
  bool _initialized = false;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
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

  void _initAlreadyInPlaylist() {
    if (_initialized) return;
    final playlistState = ref.read(playlistNotifierProvider);
    final playlist = playlistState.playlists.firstWhere(
      (p) => p.id == widget.playlistId,
      orElse: () => playlistState.favoritesPlaylist,
    );
    for (final song in playlist.songs) {
      _alreadyInPlaylistIds.add(song.id);
      _selectedSongIds.add(song.id);
    }
    _initialized = true;
  }

  void _toggleSong(int songId) {
    setState(() {
      if (_selectedSongIds.contains(songId)) {
        _selectedSongIds.remove(songId);
      } else {
        _selectedSongIds.add(songId);
      }
    });
  }

  void _selectAll(List<Song> songs) {
    setState(() {
      final allFilteredIds = songs.map((s) => s.id).toSet();
      if (_selectedSongIds.containsAll(allFilteredIds)) {
        _selectedSongIds.removeAll(allFilteredIds);
      } else {
        _selectedSongIds.addAll(allFilteredIds);
      }
    });
  }

  Future<void> _submitSelection(List<Song> allSongs) async {
    final playlistNotifier = ref.read(playlistNotifierProvider.notifier);

    // Identificar canciones nuevas que aún no estaban en la playlist
    final songsToAdd = allSongs
        .where(
          (s) =>
              _selectedSongIds.contains(s.id) &&
              !_alreadyInPlaylistIds.contains(s.id),
        )
        .toList();

    if (songsToAdd.isNotEmpty) {
      await playlistNotifier.addSongsToPlaylist(widget.playlistId, songsToAdd);
    }

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final libraryState = ref.watch(libraryNotifierProvider);
    final allSongs = libraryState.allSongs;

    _initAlreadyInPlaylist();

    // Filtrar canciones según búsqueda
    final filteredSongs = _filterQuery.isEmpty
        ? allSongs
        : allSongs.where((song) {
            final title = song.title.toLowerCase();
            final artist = song.artist.toLowerCase();
            return title.contains(_filterQuery) ||
                artist.contains(_filterQuery);
          }).toList();

    final newSelectedCount = _selectedSongIds
        .where((id) => !_alreadyInPlaylistIds.contains(id))
        .length;

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        backgroundColor: tokens.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: tokens.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Añadir a lista',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: tokens.textPrimary,
              ),
            ),
            Text(
              widget.playlistName,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tokens.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _selectAll(filteredSongs),
            child: Text(
              _selectedSongIds.containsAll(
                    filteredSongs.map((s) => s.id).toSet(),
                  )
                  ? 'Desmarcar'
                  : 'Todos',
              style: TextStyle(
                color: tokens.isDark ? tokens.primary : tokens.textPrimary,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          const BarcelonaWatermark(bottomPadding: 90),
          Column(
            children: [
              // Barra de búsqueda Cómic
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Container(
                  height: 46,
                  decoration: tokens.comicDecoration(
                    color: tokens.surface,
                    borderColor: tokens.border,
                    borderRadius: BorderRadius.circular(14),
                    customBorderWidth: 1.5,
                    customShadowOffset: const Offset(2, 2),
                  ),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Buscar en tus canciones...',
                      hintStyle: TextStyle(
                        color: tokens.textSecondary.withAlpha(160),
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: tokens.textSecondary,
                        size: 20,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Icons.clear_rounded,
                                color: tokens.textSecondary,
                                size: 18,
                              ),
                              onPressed: () => _searchController.clear(),
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ),

              // Contador de canciones seleccionadas
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Text(
                      '${filteredSongs.length} CANCIONES DISPONIBLES',
                      style: TextStyle(
                        color: tokens.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const Spacer(),
                    if (newSelectedCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.primary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: tokens.border, width: 1.2),
                        ),
                        child: Text(
                          '+$newSelectedCount nuevas',
                          style: TextStyle(
                            color: tokens.onPrimaryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Lista de canciones con casillas [✓]
              Expanded(
                child: filteredSongs.isEmpty
                    ? Center(
                        child: Text(
                          'No se encontraron canciones',
                          style: TextStyle(color: tokens.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        itemExtent: 74.0,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(
                          top: 4,
                          left: 10,
                          right: 28, // Espacio para el AlphabetScrubber
                          bottom:
                              100, // Espacio para la barra de acción flotante
                        ),
                        itemCount: filteredSongs.length,
                        itemBuilder: (context, index) {
                          final song = filteredSongs[index];
                          final isSelected = _selectedSongIds.contains(song.id);
                          final isAlreadyIn = _alreadyInPlaylistIds.contains(
                            song.id,
                          );

                          return Container(
                            height: 74.0,
                            alignment: Alignment.center,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => _toggleSong(song.id),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: isSelected
                                      ? BoxDecoration(
                                          color: tokens.primary.withAlpha(20),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: tokens.primary.withAlpha(
                                              120,
                                            ),
                                            width: 1,
                                          ),
                                        )
                                      : null,
                                  child: Row(
                                    children: [
                                      // Casilla de verificación Cómic [✓]
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 150,
                                        ),
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? tokens.primary
                                              : tokens.surface,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? tokens.border
                                                : tokens.border.withAlpha(160),
                                            width: 2,
                                          ),
                                          boxShadow: isSelected
                                              ? [
                                                  BoxShadow(
                                                    color: tokens.comicShadow,
                                                    offset: const Offset(
                                                      1.5,
                                                      1.5,
                                                    ),
                                                    blurRadius: 0,
                                                  ),
                                                ]
                                              : null,
                                        ),
                                        child: isSelected
                                            ? Icon(
                                                Icons.check_rounded,
                                                size: 18,
                                                color: tokens.onPrimaryColor,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 12),

                                      // Carátula
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: tokens.border,
                                            width: 2.0,
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          child: CachedArtworkWidget(
                                            id: song.id,
                                            width: 44,
                                            height: 44,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),

                                      // Título y artista
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              song.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: tokens.textPrimary,
                                                fontWeight: isSelected
                                                    ? FontWeight.w900
                                                    : FontWeight.w600,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${song.artist} • ${DurationFormatter.formatFromMs(song.durationMs)}',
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

                                      if (isAlreadyIn)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: tokens.surfaceLight,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: tokens.border.withAlpha(
                                                80,
                                              ),
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            'Agregada',
                                            style: TextStyle(
                                              color: tokens.textSecondary,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),

          // Barra lateral vertical interactiva de abecedario (A-Z #)
          Positioned(
            top: 60,
            right: 2,
            bottom: 90, // Tope superior a la barra de acción flotante
            child: AlphabetScrubber(
              songs: filteredSongs,
              scrollController: _scrollController,
              itemHeight: 74.0,
              tokens: tokens,
            ),
          ),

          // Barra inferior flotante de confirmación Cómic
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: JuicyPressable(
                onTap: newSelectedCount > 0
                    ? () => _submitSelection(allSongs)
                    : null,
                pressScale: 0.97,
                child: ComicBox(
                  backgroundColor: newSelectedCount > 0
                      ? tokens.primary
                      : tokens.surfaceLight,
                  borderColor: tokens.border,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.playlist_add_check_rounded,
                        color: newSelectedCount > 0
                            ? tokens.onPrimaryColor
                            : tokens.textSecondary,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        newSelectedCount > 0
                            ? 'Añadir $newSelectedCount ${newSelectedCount == 1 ? 'canción' : 'canciones'}'
                            : 'Selecciona canciones para añadir',
                        style: TextStyle(
                          color: newSelectedCount > 0
                              ? tokens.onPrimaryColor
                              : tokens.textSecondary,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ],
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
