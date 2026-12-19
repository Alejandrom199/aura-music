import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/config/env.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/playlist.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import 'party_screen.dart';
import 'youtube_search_screen.dart';
import '../widgets/home_tab.dart';
import '../widgets/app_update_prompt.dart';
import '../widgets/alphabet_scrubber.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/comic_box.dart';
import '../widgets/create_playlist_dialog.dart';
import '../widgets/juicy_pressable.dart';
import '../widgets/mini_player.dart';
import '../widgets/saved_youtube_playlists_tab.dart';
import '../widgets/song_list_tile.dart';
import '../widgets/settings_bottom_sheet.dart';
import '../widgets/theme_selector_bottom_sheet.dart';
import 'album_detail_screen.dart';
import 'artist_detail_screen.dart';
import 'playlist_detail_screen.dart';
import 'playlist_song_picker_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _songsScrollController = ScrollController();
  final ScrollController _albumsScrollController = ScrollController();
  final ScrollController _artistsScrollController = ScrollController();
  final ScrollController _playlistsScrollController = ScrollController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    // Al abrir la app: ¿hay una versión nueva en GitHub?
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppUpdatePrompt.checkOnce(context, ref),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _songsScrollController.dispose();
    _albumsScrollController.dispose();
    _artistsScrollController.dispose();
    _playlistsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final libraryState = ref.watch(libraryNotifierProvider);
    final libraryNotifier = ref.read(libraryNotifierProvider.notifier);
    final playerState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final tokens = ref.watch(themeTokensProvider);

    final uniqueArtistsCount = libraryState.allSongs
        .map((s) {
          final a = s.artist.trim();
          return (a.isEmpty || a == '<unknown>') ? 'Artista desconocido' : a;
        })
        .toSet()
        .length;

    final uniqueAlbumsCount = libraryState.allSongs
        .map((s) {
          final a = s.album.trim();
          return (a.isEmpty || a == '<unknown>') ? 'Álbum desconocido' : a;
        })
        .toSet()
        .length;

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        backgroundColor: tokens.background,
        appBar: AppBar(
          backgroundColor: tokens.background,
          elevation: 0,
          title: _isSearching
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  style: TextStyle(color: tokens.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Buscar canción, artista o álbum...',
                    hintStyle: TextStyle(color: tokens.textSecondary),
                    border: InputBorder.none,
                  ),
                  onChanged: (val) => libraryNotifier.filter(val),
                )
              // Se achica si no cabe junto a las 5 acciones (según la
              // fuente y el tamaño de texto del teléfono).
              // Solo el ícono de Aura (tocarlo abre los temas).
              : Align(
                  alignment: Alignment.centerLeft,
                  child: Tooltip(
                    message: AppEnv.appName,
                    child: JuicyPressable(
                      onTap: () => ThemeSelectorBottomSheet.show(context),
                      child: Image.asset(
                        tokens.isBarcelona
                            ? 'assets/images/barcelona_header_logo.png'
                            : 'assets/images/aura_header_logo.png',
                        width: 34,
                        height: 34,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
          actions: [
            IconButton(
              icon: Icon(
                _isSearching ? Icons.close_rounded : Icons.search_rounded,
                color: tokens.textPrimary,
              ),
              tooltip: 'Buscar',
              onPressed: () {
                setState(() {
                  if (_isSearching) {
                    _searchController.clear();
                    libraryNotifier.filter('');
                  }
                  _isSearching = !_isSearching;
                });
              },
            ),
            _PartyButton(tokens: tokens),
            IconButton(
              icon: Icon(
                Icons.smart_display_rounded,
                color: tokens.textPrimary,
              ),
              tooltip: 'Buscar en YouTube',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const YoutubeSearchScreen()),
              ),
            ),
            IconButton(
              icon: Icon(Icons.refresh_rounded, color: tokens.textPrimary),
              tooltip: 'Volver a escanear memoria',
              onPressed: () => libraryNotifier.refreshLibrary(),
            ),
            IconButton(
              icon: Icon(Icons.settings_rounded, color: tokens.textPrimary),
              tooltip: 'Ajustes',
              onPressed: () => SettingsBottomSheet.show(context),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: tokens.isDark ? tokens.primary : tokens.textPrimary,
            indicatorWeight: 3,
            labelColor: tokens.isDark ? tokens.primary : tokens.textPrimary,
            unselectedLabelColor: tokens.textSecondary,
            tabs: [
              const Tab(
                child: Text(
                  'Inicio',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Canciones',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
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
                        '${libraryState.filteredSongs.length}',
                        style: TextStyle(
                          color: tokens.isDark
                              ? tokens.primary
                              : tokens.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Tab(
                child: Text(
                  'Biblioteca',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Artistas',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (uniqueArtistsCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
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
                          '$uniqueArtistsCount',
                          style: TextStyle(
                            color: tokens.isDark
                                ? tokens.primary
                                : tokens.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Álbumes',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (uniqueAlbumsCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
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
                          '$uniqueAlbumsCount',
                          style: TextStyle(
                            color: tokens.isDark
                                ? tokens.primary
                                : tokens.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SavedYoutubePlaylistsTabLabel(),
            ],
          ),
        ),
        body: Column(
          children: [
            const AppUpdateDownloadStrip(),
            Expanded(
              child: Stack(
                children: [
                  BarcelonaWatermark(
                    bottomPadding: playerState.currentSong != null ? 80 : 0,
                  ),
                  TabBarView(
                    children: [
                      HomeTab(
                        hasActiveMiniPlayer: playerState.currentSong != null,
                      ),
                      _buildSongsTab(
                        libraryState,
                        libraryNotifier,
                        playerState,
                        playerNotifier,
                        tokens,
                      ),
                      _buildLibraryTab(
                        context,
                        ref,
                        playerState.currentSong != null,
                        tokens,
                      ),
                      _buildArtistsTab(
                        context,
                        libraryState,
                        playerState,
                        playerNotifier,
                        tokens,
                      ),
                      _buildAlbumsTab(
                        context,
                        ref,
                        libraryState,
                        playerState,
                        playerNotifier,
                        tokens,
                      ),
                      SavedYoutubePlaylistsTab(
                        hasActiveMiniPlayer: playerState.currentSong != null,
                      ),
                    ],
                  ),
                  if (playerState.currentSong != null)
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
                            child: const SafeArea(
                              top: false,
                              child: MiniPlayer(),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongsTab(
    dynamic libraryState,
    dynamic libraryNotifier,
    dynamic playerState,
    dynamic playerNotifier,
    ComicThemeTokens tokens,
  ) {
    // 1. Estado de carga inicial
    if (libraryState.isLoading && libraryState.allSongs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: tokens.primary),
            const SizedBox(height: 16),
            Text(
              'Escaneando tu almacenamiento local...',
              style: TextStyle(color: tokens.textSecondary),
            ),
          ],
        ),
      );
    }

    // 2. Estado sin permisos concedidos
    if (!libraryState.hasPermission) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.folder_off_rounded,
                size: 72,
                color: tokens.textSecondary,
              ),
              const SizedBox(height: 16),
              Text(
                'Permiso Requerido',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Para reproducir tu música, necesitamos acceso a los archivos de audio de tu dispositivo.',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.textSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.primary,
                  foregroundColor: tokens.onPrimaryColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: tokens.border, width: 1.5),
                  ),
                ),
                icon: const Icon(Icons.security_rounded),
                label: const Text(
                  'Conceder Permiso',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () => libraryNotifier.checkAndLoad(),
              ),
            ],
          ),
        ),
      );
    }

    // 3. Estado sin canciones encontradas
    if (libraryState.filteredSongs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.music_off_rounded,
                size: 64,
                color: tokens.textSecondary,
              ),
              const SizedBox(height: 16),
              Text(
                libraryState.searchQuery.isNotEmpty
                    ? 'No se encontraron resultados para "${libraryState.searchQuery}"'
                    : 'No se encontraron archivos de música en tu memoria.',
                textAlign: TextAlign.center,
                style: TextStyle(color: tokens.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    // 4. Lista virtualizada de canciones
    final songs = libraryState.filteredSongs;
    final hasActiveMiniPlayer = playerState.currentSong != null;

    return Stack(
      children: [
        RefreshIndicator(
          color: tokens.primary,
          backgroundColor: tokens.surface,
          onRefresh: () async => await libraryNotifier.refreshLibrary(),
          child: ListView.builder(
            controller: _songsScrollController,
            itemExtent: 74.0,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(
              top: 8,
              right:
                  24, // Margen derecho para no tapar contenido con la barra A-Z
              bottom: hasActiveMiniPlayer ? 104 : 16,
            ),
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final song = songs[index];
              final isSelected = playerState.currentSong?.id == song.id;

              return SongListTile(
                song: song,
                isSelected: isSelected,
                isPlaying: isSelected && playerState.isPlaying,
                onTap: () {
                  playerNotifier.playPlaylist(songs, initialIndex: index);
                },
              );
            },
          ),
        ),
        // Barra lateral interactiva A-Z con popup cómic (con tope físico sobre la consola)
        Positioned(
          top: 8,
          right: 2,
          bottom: hasActiveMiniPlayer ? 104 : 20,
          child: AlphabetScrubber(
            songs: songs,
            scrollController: _songsScrollController,
            itemHeight: 74.0,
            tokens: tokens,
          ),
        ),
      ],
    );
  }

  Widget _buildLibraryTab(
    BuildContext context,
    WidgetRef ref,
    bool hasActiveMiniPlayer,
    ComicThemeTokens tokens,
  ) {
    final playlistState = ref.watch(playlistNotifierProvider);
    final playlistNotifier = ref.read(playlistNotifierProvider.notifier);
    final favorites = playlistState.favoritesPlaylist;
    final customPlaylists = playlistState.customPlaylists;
    final sortedPlaylists = List<Playlist>.from(customPlaylists)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final showScrubber = sortedPlaylists.length >= 4;

    return Stack(
      children: [
        ListView(
          controller: _playlistsScrollController,
          padding: EdgeInsets.only(
            left: 16,
            right: showScrubber ? 28 : 16,
            top: 16,
            bottom: hasActiveMiniPlayer ? 85 : 16,
          ),
          children: [
            // Tarjeta destacada Cómic: Música que te gustó
            ComicBox(
              borderColor: tokens.isBarcelona
                  ? const Color(0xFFFFDD00)
                  : (tokens.isDark
                        ? ComicThemeTokens.comicHeartRed.withAlpha(180)
                        : tokens.border),
              padding: const EdgeInsets.all(14),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PlaylistDetailScreen(playlistId: favorites.id),
                  ),
                );
              },
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: tokens.isBarcelona
                            ? [const Color(0xFFFFDD00), const Color(0xFFD32F2F)]
                            : [
                                ComicThemeTokens.comicHeartRed,
                                const Color(0xFFC2185B),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: tokens.comicShadow,
                          blurRadius: 0,
                          offset: const Offset(2, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.favorite_rounded,
                      color: tokens.isBarcelona ? Colors.black : Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Música que te gustó',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${favorites.songCount} ${favorites.songCount == 1 ? 'canción' : 'canciones'}${favorites.songCount > 0 ? ' • ${DurationFormatter.formatFromMs(favorites.totalDurationMs)}' : ''}',
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: tokens.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Botón destacado Cómic: Crear nueva lista
            ComicBox(
              borderColor: tokens.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              onTap: () async {
                final result = await CreatePlaylistDialog.show(context);
                if (result != null &&
                    result.name.trim().isNotEmpty &&
                    context.mounted) {
                  final created = await playlistNotifier.createPlaylist(
                    result.name.trim(),
                    coverPath: result.coverPath,
                  );
                  if (created != null && context.mounted) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PlaylistSongPickerScreen(
                          playlistId: created.id,
                          playlistName: created.name,
                        ),
                      ),
                    );
                  }
                }
              },
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: tokens.primary,
                    foregroundColor: tokens.primaryButtonForeground,
                    radius: 20,
                    child: const Icon(Icons.add_rounded, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Crear nueva lista',
                          style: TextStyle(
                            color: tokens.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Organiza tus canciones favoritas',
                          style: TextStyle(
                            color: tokens.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            if (sortedPlaylists.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.queue_music_rounded,
                        size: 52,
                        color: tokens.textSecondary.withAlpha(100),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Aún no tienes listas personalizadas',
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Crea una y añade canciones desde el menú ⋮',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: tokens.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${sortedPlaylists.length} ${sortedPlaylists.length == 1 ? 'LISTA CREADA' : 'LISTAS CREADAS'}',
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              ...sortedPlaylists.map((playlist) {
                return ComicBox(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PlaylistDetailScreen(playlistId: playlist.id),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      _buildPlaylistThumbnail(playlist, tokens),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              playlist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${playlist.songCount} canciones • ${DurationFormatter.formatFromMs(playlist.totalDurationMs)}',
                              style: TextStyle(
                                color: tokens.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: tokens.textSecondary,
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
        if (showScrubber)
          Positioned(
            top: 0,
            bottom: hasActiveMiniPlayer ? 80 : 0,
            right: 0,
            child: AlphabetScrubber(
              titles: sortedPlaylists.map((p) => p.name).toList(),
              scrollController: _playlistsScrollController,
              itemHeight: 74.0,
              headerOffset: 200.0,
              tokens: tokens,
            ),
          ),
      ],
    );
  }

  Widget _buildPlaylistThumbnail(Playlist playlist, ComicThemeTokens tokens) {
    final hasSongs = playlist.songs.isNotEmpty;

    if (playlist.coverPath != null && playlist.coverPath!.isNotEmpty) {
      final isAsset = playlist.coverPath!.startsWith('assets/');
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tokens.border, width: 2.0),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: isAsset
              ? Image.asset(
                  playlist.coverPath!,
                  width: 48,
                  height: 48,
                  fit: BoxFit.contain,
                )
              : Image.file(
                  File(playlist.coverPath!),
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => hasSongs
                      ? CachedArtworkWidget(
                          id: playlist.songs.first.id,
                          width: 48,
                          height: 48,
                        )
                      : Container(
                          width: 48,
                          height: 48,
                          color: tokens.surfaceLight,
                          child: Icon(
                            Icons.queue_music_rounded,
                            color: tokens.textSecondary,
                          ),
                        ),
                ),
        ),
      );
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border, width: 2.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Image.asset(
            tokens.isBarcelona
                ? 'assets/images/barcelona_header_logo.png'
                : 'assets/images/aura_header_logo.png',
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Widget _buildArtistsTab(
    BuildContext context,
    dynamic libraryState,
    dynamic playerState,
    dynamic playerNotifier,
    ComicThemeTokens tokens,
  ) {
    if (libraryState.isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: tokens.isDark ? tokens.primary : tokens.textPrimary,
        ),
      );
    }

    final Map<String, List<Song>> artistMap = {};
    for (final song in libraryState.allSongs) {
      final rawArtist = song.artist.trim();
      final artistName = (rawArtist.isEmpty || rawArtist == '<unknown>')
          ? 'Artista desconocido'
          : rawArtist;
      artistMap.putIfAbsent(artistName, () => []).add(song);
    }

    var sortedArtistNames = artistMap.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    if (_isSearching && _searchController.text.trim().isNotEmpty) {
      final q = _searchController.text.trim().toLowerCase();
      sortedArtistNames = sortedArtistNames
          .where((name) => name.toLowerCase().contains(q))
          .toList();
    }

    if (sortedArtistNames.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.person_search_rounded,
              size: 64,
              color: tokens.textSecondary.withAlpha(100),
            ),
            const SizedBox(height: 12),
            Text(
              _isSearching
                  ? 'No se encontraron artistas para "${_searchController.text}"'
                  : 'No se encontraron artistas',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    final hasMiniPlayer = playerState.currentSong != null;
    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final crossAxisCount = isLandscape ? (media.size.width > 900 ? 3 : 2) : 1;

    Widget buildArtistItem(int index) {
      final artistName = sortedArtistNames[index];
      final artistSongs = artistMap[artistName] ?? [];

      return ComicBox(
        margin: EdgeInsets.only(bottom: isLandscape ? 0 : 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ArtistDetailScreen(
                artistName: artistName,
                songs: artistSongs,
              ),
            ),
          );
        },
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.surfaceLight,
                border: Border.all(color: tokens.border, width: 2.0),
              ),
              child: ClipOval(
                child: artistSongs.isNotEmpty
                    ? CachedArtworkWidget(
                        id: artistSongs.first.id,
                        width: 50,
                        height: 50,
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
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      )
                    : Icon(Icons.person_rounded, color: tokens.textSecondary),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    artistName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${artistSongs.length} ${artistSongs.length == 1 ? 'canción' : 'canciones'}',
                    style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: tokens.textSecondary),
          ],
        ),
      );
    }

    final showScrubber = sortedArtistNames.length >= 4;

    return Stack(
      children: [
        isLandscape
            ? GridView.builder(
                controller: _artistsScrollController,
                padding: EdgeInsets.only(
                  left: 14,
                  right: showScrubber ? 32 : 14,
                  top: 12,
                  bottom: hasMiniPlayer ? 104 : 24,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: 74.0,
                ),
                itemCount: sortedArtistNames.length,
                itemBuilder: (context, index) => buildArtistItem(index),
              )
            : ListView.builder(
                controller: _artistsScrollController,
                itemExtent: 82.0,
                padding: EdgeInsets.only(
                  left: 14,
                  right: showScrubber ? 28 : 14,
                  top: 12,
                  bottom: hasMiniPlayer ? 104 : 24,
                ),
                itemCount: sortedArtistNames.length,
                itemBuilder: (context, index) => buildArtistItem(index),
              ),
        if (showScrubber)
          Positioned(
            top: 8,
            right: 2,
            bottom: hasMiniPlayer ? 104 : 20,
            child: AlphabetScrubber(
              titles: sortedArtistNames,
              scrollController: _artistsScrollController,
              itemHeight: isLandscape ? 84.0 : 82.0,
              crossAxisCount: crossAxisCount,
              tokens: tokens,
            ),
          ),
      ],
    );
  }

  Widget _buildAlbumsTab(
    BuildContext context,
    WidgetRef ref,
    dynamic libraryState,
    dynamic playerState,
    dynamic playerNotifier,
    ComicThemeTokens tokens,
  ) {
    if (libraryState.isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: tokens.isDark ? tokens.primary : tokens.textPrimary,
        ),
      );
    }

    final allSongs = (libraryState.allSongs as List<dynamic>)
        .whereType<Song>()
        .toList();

    // Agrupación automática de canciones por álbum basada en metadatos
    final Map<String, List<Song>> albumMap = {};
    for (final song in allSongs) {
      final rawAlbum = song.album.trim();
      final albumName = (rawAlbum.isEmpty || rawAlbum == '<unknown>')
          ? 'Álbum desconocido'
          : rawAlbum;
      albumMap.putIfAbsent(albumName, () => []).add(song);
    }

    final query = _isSearching
        ? _searchController.text.trim().toLowerCase()
        : '';
    var sortedAlbumNames = albumMap.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    if (query.isNotEmpty) {
      sortedAlbumNames = sortedAlbumNames.where((name) {
        final songs = albumMap[name] ?? [];
        final artist = songs.isNotEmpty ? songs.first.artist : '';
        return name.toLowerCase().contains(query) ||
            artist.toLowerCase().contains(query);
      }).toList();
    }

    final hasMiniPlayer = playerState.currentSong != null;

    if (sortedAlbumNames.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.album_outlined,
                size: 64,
                color: tokens.textSecondary.withAlpha(100),
              ),
              const SizedBox(height: 12),
              Text(
                _isSearching
                    ? 'No se encontraron álbumes para "${_searchController.text}"'
                    : 'No se encontraron álbumes en tu biblioteca',
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final media = MediaQuery.of(context);
    final isLandscape = media.orientation == Orientation.landscape;
    final crossAxisCount = isLandscape ? (media.size.width > 900 ? 3 : 2) : 1;

    Widget buildAlbumItem(int index) {
      final albumName = sortedAlbumNames[index];
      final albumSongs = albumMap[albumName] ?? [];
      final artistName = albumSongs.isNotEmpty
          ? albumSongs.first.artist
          : 'Desconocido';

      return ComicBox(
        margin: EdgeInsets.only(bottom: isLandscape ? 0 : 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AlbumDetailScreen(
                albumName: albumName,
                albumArtist: artistName,
                songs: albumSongs,
              ),
            ),
          );
        },
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: tokens.surfaceLight,
                border: Border.all(color: tokens.border, width: 2.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: albumSongs.isNotEmpty
                    ? CachedArtworkWidget(
                        id: albumSongs.first.id,
                        albumName: albumName,
                        width: 52,
                        height: 52,
                        nullArtworkWidget: Container(
                          color: tokens.surfaceLight,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.album_rounded,
                            color: tokens.textSecondary,
                            size: 28,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.album_rounded,
                        color: tokens.textSecondary,
                        size: 28,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    albumName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$artistName • ${albumSongs.length} ${albumSongs.length == 1 ? 'canción' : 'canciones'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: tokens.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: tokens.textSecondary),
          ],
        ),
      );
    }

    return Stack(
      children: [
        isLandscape
            ? GridView.builder(
                controller: _albumsScrollController,
                padding: EdgeInsets.only(
                  left: 14,
                  right: 32,
                  top: 12,
                  bottom: hasMiniPlayer ? 104 : 24,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: 74.0,
                ),
                itemCount: sortedAlbumNames.length,
                itemBuilder: (context, index) => buildAlbumItem(index),
              )
            : ListView.builder(
                controller: _albumsScrollController,
                itemExtent: 82.0,
                padding: EdgeInsets.only(
                  left: 14,
                  right: 28,
                  top: 12,
                  bottom: hasMiniPlayer ? 104 : 24,
                ),
                itemCount: sortedAlbumNames.length,
                itemBuilder: (context, index) => buildAlbumItem(index),
              ),
        Positioned(
          top: 8,
          right: 2,
          bottom: hasMiniPlayer ? 104 : 20,
          child: AlphabetScrubber(
            titles: sortedAlbumNames,
            scrollController: _albumsScrollController,
            itemHeight: isLandscape ? 84.0 : 82.0,
            crossAxisCount: crossAxisCount,
            tokens: tokens,
          ),
        ),
      ],
    );
  }
}

/// Entrada a la party. Se resalta mientras estás en una.
class _PartyButton extends ConsumerWidget {
  final ComicThemeTokens tokens;

  const _PartyButton({required this.tokens});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isInParty = ref.watch(
      partySessionNotifierProvider.select((s) => s.isInParty),
    );
    return IconButton(
      icon: Icon(
        isInParty ? Icons.groups_rounded : Icons.groups_outlined,
        color: isInParty
            ? (tokens.isDark ? tokens.primary : ComicThemeTokens.auraPurpura)
            : tokens.textPrimary,
      ),
      tooltip: 'Party',
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const PartyScreen())),
    );
  }
}
