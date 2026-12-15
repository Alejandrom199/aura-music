import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../application/state/player_notifier.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import '../widgets/party_skip_vote_button.dart';
import 'youtube_fullscreen_screen.dart';
import '../widgets/youtube_player_host.dart';
import '../widgets/barcelona_watermark.dart';
import '../widgets/cached_artwork_widget.dart';
import '../widgets/dj_mixer_sheet.dart';
import '../widgets/juicy_pressable.dart';
import '../widgets/lyrics_view.dart';
import '../widgets/queue_bottom_sheet.dart';
import '../widgets/repeat_count_dialog.dart';
import 'album_detail_screen.dart';

class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = ref.watch(playerNotifierProvider.select((s) => s.currentSong));
    final isPlaying = ref.watch(
      playerNotifierProvider.select((s) => s.isPlaying),
    );
    final isShuffle = ref.watch(
      playerNotifierProvider.select((s) => s.isShuffleEnabled),
    );
    final loopMode = ref.watch(
      playerNotifierProvider.select((s) => s.loopMode),
    );
    final remainingRepeats = ref.watch(
      playerNotifierProvider.select((s) => s.currentSongRemainingRepeats),
    );
    final isFavorite = ref.watch(
      playlistNotifierProvider.select((s) => s.isFavorite(song?.id ?? -1)),
    );
    final isMixerEnabled = ref.watch(
      playerNotifierProvider.select((s) => s.isMixerEnabled),
    );
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final tokens = ref.watch(themeTokensProvider);
    final lyricsState = ref.watch(lyricsNotifierProvider);

    if (song == null) {
      return Scaffold(
        backgroundColor: tokens.background,
        body: Center(
          child: Text(
            'No hay ninguna canción en reproducción',
            style: TextStyle(color: tokens.textSecondary),
          ),
        ),
      );
    }

    // Modo de Pantalla Completa para Letras sincronizadas
    if (lyricsState.isVisible && lyricsState.isFullScreen) {
      return _buildFullScreenLyrics(
        context: context,
        ref: ref,
        song: song,
        isPlaying: isPlaying,
        tokens: tokens,
        playerNotifier: playerNotifier,
      );
    }

    final artworkSize = MediaQuery.of(context).size.width * 0.78;

    return Scaffold(
      backgroundColor: tokens.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: kToolbarHeight,
            // Fila y no Stack: con el texto en una capa encima, en
            // pantallas angostas tapaba el ícono de letras.
            child: Row(
              children: [
                // 1. BOTÓN DE REGRESO A LA IZQUIERDA
                IconButton(
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 32,
                    color: tokens.textPrimary,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                // 2. ESTADO EN EL ESPACIO QUE SOBRA (se achica si no cabe)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (child, animation) =>
                            FadeTransition(opacity: animation, child: child),
                        child: Text(
                          isPlaying ? 'REPRODUCIENDO' : 'PAUSADO',
                          key: ValueKey(isPlaying),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.0,
                            color: isPlaying
                                ? tokens.textSecondary
                                : tokens.textSecondary.withAlpha(190),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 3. ACCIONES A LA DERECHA
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          lyricsState.isVisible
                              ? Icons.lyrics_rounded
                              : Icons.lyrics_outlined,
                          color: lyricsState.isVisible
                              ? (tokens.isBarcelona
                                    ? tokens.accent
                                    : (tokens.isDark
                                          ? ComicThemeTokens.auraPurpuraBright
                                          : ComicThemeTokens.auraPurpura))
                              : tokens.textPrimary,
                          size: 24,
                        ),
                        tooltip: lyricsState.isVisible
                            ? 'Ocultar letras'
                            : 'Ver letras sincronizadas',
                        onPressed: () {
                          ref
                              .read(lyricsNotifierProvider.notifier)
                              .toggleVisibility();
                        },
                      ),
                      // En YouTube el mezclador DJ no aplica: ese lugar es
                      // para alternar entre video y solo carátula.
                      if (song.isYoutube &&
                          !ref.watch(youtubeDataSaverProvider))
                        IconButton(
                          icon: Icon(
                            Icons.fullscreen_rounded,
                            color: tokens.textPrimary,
                            size: 26,
                          ),
                          tooltip: 'Pantalla completa',
                          onPressed: () =>
                              YoutubeFullscreenScreen.open(context),
                        ),
                      if (song.isYoutube)
                        const _YoutubeVideoToggleButton()
                      else
                        IconButton(
                          icon: Icon(
                            isMixerEnabled
                                ? Icons.headphones_rounded
                                : Icons.headphones_outlined,
                            color: isMixerEnabled
                                ? (tokens.isBarcelona
                                      ? tokens.accent
                                      : (tokens.isDark
                                            ? ComicThemeTokens.auraPurpuraBright
                                            : ComicThemeTokens.auraPurpura))
                                : tokens.textPrimary,
                            size: 24,
                          ),
                          tooltip: 'Aura DJ Studio & Mezclador',
                          onPressed: () => DjMixerSheet.show(context),
                        ),
                      IconButton(
                        icon: Icon(
                          Icons.queue_music_rounded,
                          color: tokens.textPrimary,
                          size: 26,
                        ),
                        tooltip: 'Ver cola de reproducción',
                        onPressed: () => QueueBottomSheet.show(context),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          const BarcelonaWatermark(size: 320, opacity: 0.09),
          OrientationBuilder(
            builder: (context, orientation) {
              final isLandscape = orientation == Orientation.landscape;
              final media = MediaQuery.of(context);
              final effectiveArtworkSize = isLandscape
                  ? (media.size.height - 110).clamp(160.0, 320.0)
                  : artworkSize;

              final artworkWidget = _buildArtworkContainer(
                size: effectiveArtworkSize,
                song: song,
                // En modo ahorro se muestra la miniatura en vez del video.
                showVideo:
                    song.isYoutube && !ref.watch(youtubeDataSaverProvider),
                isPlaying: isPlaying,
                lyricsState: lyricsState,
                tokens: tokens,
              );

              final infoWidget = _buildSongInfo(
                context: context,
                song: song,
                isFavorite: isFavorite,
                tokens: tokens,
                ref: ref,
              );

              final controlsWidget = _buildPlaybackControls(
                song: song,
                isPlaying: isPlaying,
                isShuffle: isShuffle,
                loopMode: loopMode,
                remainingRepeats: remainingRepeats,
                playerNotifier: playerNotifier,
                tokens: tokens,
                context: context,
                isLandscape: isLandscape,
                inParty: ref.watch(
                  partySessionNotifierProvider.select((s) => s.isInParty),
                ),
              );

              final volumeWidget = _buildVolumeControl(
                playerNotifier: playerNotifier,
                tokens: tokens,
              );

              if (isLandscape) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Columna Izquierda: Portada cuadrada al 100% o Letras
                        Expanded(flex: 5, child: Center(child: artworkWidget)),
                        const SizedBox(width: 20),
                        // Columna Derecha: Título, barra de progreso, controles y volumen
                        Expanded(
                          flex: 6,
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                infoWidget,
                                const SizedBox(height: 4),
                                const _NowPlayingProgressBar(),
                                const SizedBox(height: 6),
                                controlsWidget,
                                const SizedBox(height: 6),
                                volumeWidget,
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              // MODO VERTICAL (Portrait)
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Center(child: artworkWidget),
                      infoWidget,
                      const _NowPlayingProgressBar(),
                      controlsWidget,
                      volumeWidget,
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Mismo radio que el recorte de la portada: el video calza con el marco.
  static const double _artworkCornerRadius = 19;

  Widget _buildArtworkContainer({
    required double size,
    required Song song,
    required bool showVideo,
    required bool isPlaying,
    required dynamic lyricsState,
    required ComicThemeTokens tokens,
  }) {
    return AnimatedScale(
      scale: isPlaying ? 1.0 : 0.94,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: tokens.border, width: 5.0),
          boxShadow: [
            BoxShadow(
              color: tokens.comicShadow,
              blurRadius: 0,
              offset: const Offset(6, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_artworkCornerRadius),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: lyricsState.isVisible
                ? (showVideo
                      // El video debe seguir visible (mín. 200 px) junto a la letra.
                      ? Column(
                          key: const ValueKey('lyrics_with_video'),
                          children: [
                            // Margen sobre el mínimo: en pausa la portada se
                            // achica al 94 % y 200 px quedarían en 188.
                            const SizedBox(
                              height: YoutubePlayerHost.minPlayerSize * 1.1,
                              child: YoutubeVideoSlot(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(_artworkCornerRadius),
                                ),
                              ),
                            ),
                            Expanded(child: LyricsView(song: song)),
                          ],
                        )
                      : LyricsView(
                          key: const ValueKey('lyrics_view'),
                          song: song,
                        ))
                : showVideo
                ? YoutubeVideoSlot(
                    key: ValueKey('video_${song.id}'),
                    borderRadius: BorderRadius.circular(_artworkCornerRadius),
                  )
                : CachedArtworkWidget(
                    key: ValueKey('artwork_${song.id}'),
                    id: song.id,
                    albumName: song.album,
                    remoteUrl: song.artworkUrl,
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: BorderRadius.zero,
                    fit: BoxFit.cover,
                    size: 800,
                    quality: 100,
                    nullArtworkWidget: Container(
                      width: double.infinity,
                      height: double.infinity,
                      color: tokens.surface,
                      child: Icon(
                        Icons.music_note_rounded,
                        size: (size * 0.35).clamp(40.0, 100.0),
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _navigateToAlbum(BuildContext context, WidgetRef ref, Song song) {
    if (song.album.isEmpty ||
        song.album == '<unknown>' ||
        song.album == 'Álbum desconocido') {
      return;
    }
    final allSongs = ref.read(libraryNotifierProvider).allSongs;
    final albumSongs = allSongs
        .where(
          (s) =>
              s.album.trim().toLowerCase() == song.album.trim().toLowerCase(),
        )
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlbumDetailScreen(
          albumName: song.album,
          albumArtist: song.artist,
          songs: albumSongs.isNotEmpty ? albumSongs : [song],
        ),
      ),
    );
  }

  Widget _buildSongInfo({
    required BuildContext context,
    required Song song,
    required bool isFavorite,
    required ComicThemeTokens tokens,
    required WidgetRef ref,
  }) {
    // Las de YouTube no tienen álbum local al cual navegar.
    final hasValidAlbum =
        !song.isYoutube &&
        song.album.isNotEmpty &&
        song.album != '<unknown>' &&
        song.album != 'Álbum desconocido';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: tokens.textPrimary,
                  letterSpacing: -0.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                song.artist,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (hasValidAlbum) ...[
                const SizedBox(height: 6),
                JuicyPressable(
                  onTap: () => _navigateToAlbum(context, ref, song),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? tokens.primary.withAlpha(35)
                          : tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: tokens.isDark
                            ? tokens.primary.withAlpha(120)
                            : tokens.border,
                        width: 1.4,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.album_rounded,
                          size: 14,
                          color: tokens.isDark
                              ? tokens.primary
                              : tokens.textPrimary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            song.album,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: tokens.isDark
                                  ? tokens.primary
                                  : tokens.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 10,
                          color: tokens.isDark
                              ? tokens.primary
                              : tokens.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        // Botón Me Gusta estilo Cómic (Insignia circular con sombra sólida y corazón delineado)
        JuicyPressable(
          onTap: () =>
              ref.read(playlistNotifierProvider.notifier).toggleFavorite(song),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.surface,
              shape: BoxShape.circle,
              border: Border.all(color: tokens.border, width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: tokens.comicShadow,
                  offset: const Offset(3.0, 3.0),
                  blurRadius: 0,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: isFavorite
                  ? const Stack(
                      key: ValueKey('fav_active'),
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: Colors.black,
                          size: 29,
                        ),
                        Icon(
                          Icons.favorite_rounded,
                          color: ComicThemeTokens.comicHeartRed,
                          size: 23,
                        ),
                      ],
                    )
                  : Icon(
                      Icons.favorite_border_rounded,
                      key: const ValueKey('fav_inactive'),
                      color: tokens.textSecondary,
                      size: 26,
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaybackControls({
    required Song song,
    required bool isPlaying,
    required bool isShuffle,
    required LoopMode loopMode,
    required int remainingRepeats,
    required PlayerNotifier playerNotifier,
    required ComicThemeTokens tokens,
    required BuildContext context,
    bool isLandscape = false,
    // En party no hay anterior/siguiente: se vota para saltar (R7, R11).
    bool inParty = false,
  }) {
    final playBtnSize = isLandscape ? 66.0 : 76.0;
    final playIconSize = isLandscape ? 38.0 : 44.0;
    final skipIconSize = isLandscape ? 38.0 : 44.0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Shuffle
        JuicyPressable(
          onTap: () => playerNotifier.toggleShuffle(),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Icon(
              Icons.shuffle_rounded,
              color: isShuffle ? tokens.primary : tokens.textSecondary,
              size: 28,
            ),
          ),
        ),

        // Anterior Canción (no en party)
        if (!inParty)
          JuicyPressable(
            onTap: () => playerNotifier.skipToPrevious(),
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Icon(
                Icons.skip_previous_rounded,
                color: tokens.textPrimary,
                size: skipIconSize,
              ),
            ),
          ),

        // Play / Pause con Botón Cómic
        JuicyPressable(
          onTap: () => playerNotifier.togglePlayPause(),
          child: Container(
            width: playBtnSize,
            height: playBtnSize,
            decoration: BoxDecoration(
              color: tokens.playButtonColor,
              shape: BoxShape.circle,
              border: Border.all(color: tokens.playButtonBorder, width: 2.4),
              boxShadow: [
                BoxShadow(
                  color: tokens.playButtonShadow,
                  offset: const Offset(3.5, 3.5),
                  blurRadius: 0,
                ),
              ],
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: Icon(
                isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                key: ValueKey(isPlaying),
                color: tokens.playButtonForeground,
                size: playIconSize,
              ),
            ),
          ),
        ),

        // Siguiente Canción (en party: votar para saltar)
        if (inParty)
          PartySkipVoteButton(iconSize: skipIconSize, color: tokens.textPrimary)
        else
          JuicyPressable(
            onTap: () => playerNotifier.skipToNext(),
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Icon(
                Icons.skip_next_rounded,
                color: tokens.textPrimary,
                size: skipIconSize,
              ),
            ),
          ),

        // Botón de repetición con 3 estados o repetición programada N veces
        if (remainingRepeats > 0)
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () {
              RepeatCountBottomSheet.show(
                context: context,
                song: song,
                initialCount: remainingRepeats,
                onConfirm: (count) =>
                    playerNotifier.setSongRemainingRepeats(count),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topRight,
                children: [
                  Icon(
                    Icons.repeat_one_rounded,
                    color: tokens.primary,
                    size: 30,
                  ),
                  Positioned(
                    top: -4,
                    right: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.primary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tokens.border, width: 1),
                      ),
                      child: Text(
                        '$remainingRepeats',
                        style: TextStyle(
                          color: tokens.onPrimaryColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => playerNotifier.cycleLoopMode(),
              onLongPress: () {
                RepeatCountBottomSheet.show(
                  context: context,
                  song: song,
                  initialCount: 0,
                  onConfirm: (count) =>
                      playerNotifier.setSongRemainingRepeats(count),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Icon(
                  loopMode == LoopMode.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  color: loopMode != LoopMode.off
                      ? tokens.primary
                      : tokens.textSecondary,
                  size: 30,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildVolumeControl({
    required PlayerNotifier playerNotifier,
    required ComicThemeTokens tokens,
  }) {
    return Consumer(
      builder: (context, ref, _) {
        final volume = ref.watch(
          playerNotifierProvider.select((s) => s.volume),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              JuicyPressable(
                onTap: () => playerNotifier.toggleMute(),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    volume == 0
                        ? Icons.volume_off_rounded
                        : Icons.volume_down_rounded,
                    color: volume == 0
                        ? ComicThemeTokens.comicHeartRed
                        : tokens.textSecondary,
                    size: 28,
                  ),
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: tokens.primary,
                    inactiveTrackColor: tokens.surfaceLight,
                    thumbColor: tokens.primary,
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                  ),
                  child: Slider(
                    value: volume,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => playerNotifier.setVolume(v),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.volume_up_rounded,
                  color: tokens.textSecondary,
                  size: 28,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFullScreenLyrics({
    required BuildContext context,
    required WidgetRef ref,
    required Song song,
    required bool isPlaying,
    required ComicThemeTokens tokens,
    required PlayerNotifier playerNotifier,
  }) {
    final inParty = ref.watch(
      partySessionNotifierProvider.select((s) => s.isInParty),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          ref.read(lyricsNotifierProvider.notifier).setFullScreen(false);
        }
      },
      child: Scaffold(
        backgroundColor: tokens.background,
        body: Stack(
          children: [
            const BarcelonaWatermark(size: 320, opacity: 0.08),
            SafeArea(
              child: Column(
                children: [
                  // Barra superior de Modo Pantalla Completa
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        // Carátula pequeña cómic
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: tokens.border,
                              width: 2.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: tokens.comicShadow,
                                blurRadius: 0,
                                offset: const Offset(2, 2),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CachedArtworkWidget(
                            id: song.id,
                            albumName: song.album,
                            remoteUrl: song.artworkUrl,
                            width: 44,
                            height: 44,
                            borderRadius: BorderRadius.zero,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Título y artista
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              Text(
                                song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Botón esquinero derecho superior: Salir de Pantalla Completa
                        JuicyPressable(
                          onTap: () {
                            ref
                                .read(lyricsNotifierProvider.notifier)
                                .setFullScreen(false);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: tokens.border,
                                width: 2.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: tokens.comicShadow,
                                  blurRadius: 0,
                                  offset: const Offset(2.5, 2.5),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.fullscreen_exit_rounded,
                                  size: 20,
                                  color: tokens.textPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'SALIR',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Área central expandida con letras auto-centradas
                  Expanded(
                    child: LyricsView(
                      key: const ValueKey('lyrics_fullscreen'),
                      song: song,
                      isFullScreen: true,
                    ),
                  ),

                  // Controles inferiores compactos durante karaoke
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface.withAlpha(245),
                      border: Border(
                        top: BorderSide(color: tokens.border, width: 2.0),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _NowPlayingProgressBar(),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!inParty)
                              JuicyPressable(
                                onTap: () => playerNotifier.skipToPrevious(),
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Icon(
                                    Icons.skip_previous_rounded,
                                    color: tokens.textPrimary,
                                    size: 36,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 16),
                            JuicyPressable(
                              onTap: () => playerNotifier.togglePlayPause(),
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: tokens.playButtonColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: tokens.playButtonBorder,
                                    width: 2.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: tokens.playButtonShadow,
                                      offset: const Offset(3, 3),
                                      blurRadius: 0,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: tokens.playButtonForeground,
                                  size: 36,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            if (inParty)
                              PartySkipVoteButton(
                                iconSize: 36,
                                color: tokens.textPrimary,
                              )
                            else
                              JuicyPressable(
                                onTap: () => playerNotifier.skipToNext(),
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Icon(
                                    Icons.skip_next_rounded,
                                    color: tokens.textPrimary,
                                    size: 36,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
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
}

class _NowPlayingProgressBar extends ConsumerWidget {
  const _NowPlayingProgressBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final position = ref.watch(
      playerNotifierProvider.select((s) => s.position),
    );
    final duration = ref.watch(
      playerNotifierProvider.select((s) => s.duration),
    );
    final currentSong = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong),
    );
    final playerNotifier = ref.read(playerNotifierProvider.notifier);
    final tokens = ref.watch(themeTokensProvider);

    final totalDuration = duration > Duration.zero
        ? duration
        : (currentSong?.duration ?? Duration.zero);
    final currentPosition = position <= totalDuration
        ? position
        : totalDuration;

    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: tokens.primary,
            inactiveTrackColor: tokens.surfaceLight,
            thumbColor: tokens.isBarcelona
                ? tokens.primary
                : (tokens.isDark ? Colors.white : tokens.primary),
            trackHeight: 4,
          ),
          child: Slider(
            value: currentPosition.inMilliseconds.toDouble().clamp(
              0.0,
              totalDuration.inMilliseconds.toDouble(),
            ),
            min: 0.0,
            max: totalDuration.inMilliseconds > 0
                ? totalDuration.inMilliseconds.toDouble()
                : 1.0,
            onChanged: (value) {
              playerNotifier.seek(Duration(milliseconds: value.toInt()));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DurationFormatter.format(currentPosition),
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                DurationFormatter.format(totalDuration),
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Alterna entre ver el video de YouTube y ver solo la carátula
/// (modo ahorro de datos, el mismo interruptor de Ajustes).
class _YoutubeVideoToggleButton extends ConsumerWidget {
  const _YoutubeVideoToggleButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final isCoverOnly = ref.watch(youtubeDataSaverProvider);

    return IconButton(
      icon: Icon(
        isCoverOnly ? Icons.smart_display_rounded : Icons.image_rounded,
        color: tokens.textPrimary,
        size: 24,
      ),
      tooltip: isCoverOnly ? 'Ver video' : 'Solo carátula (ahorra datos)',
      onPressed: () =>
          ref.read(youtubeDataSaverProvider.notifier).setEnabled(!isCoverOnly),
    );
  }
}
