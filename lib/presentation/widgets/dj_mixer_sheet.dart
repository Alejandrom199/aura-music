import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import 'cached_artwork_widget.dart';
import 'juicy_pressable.dart';

/// Aura DJ Studio: Consola de Mezcla, Doble Reproductor Dual y Pad de Efectos.
/// Permite reproducción simultánea de Deck A y Deck B, crossfade físico en vivo,
/// controles de Cue/Play/Gain por plato, SFX (Airhorn, Freno de Vinilo, Scratch) y Loops de 4s.
class DjMixerSheet extends ConsumerStatefulWidget {
  const DjMixerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const DjMixerSheet(),
    );
  }

  @override
  ConsumerState<DjMixerSheet> createState() => _DjMixerSheetState();
}

class _DjMixerSheetState extends ConsumerState<DjMixerSheet>
    with TickerProviderStateMixin {
  late final AnimationController _vinylControllerA;
  late final AnimationController _vinylControllerB;

  @override
  void initState() {
    super.initState();
    _vinylControllerA = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _vinylControllerB = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void dispose() {
    _vinylControllerA.dispose();
    _vinylControllerB.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final playbackState = ref.watch(playerNotifierProvider);
    final playerNotifier = ref.read(playerNotifierProvider.notifier);

    // Deck A está activo si isDeckAPlaying es true o si master isPlaying y B no está sonando solo
    final isPlayingA =
        playbackState.isDeckAPlaying ||
        (playbackState.isPlaying && !playbackState.isDeckBPlaying);
    final isPlayingB = playbackState.isDeckBPlaying;

    if (isPlayingA) {
      if (!_vinylControllerA.isAnimating) _vinylControllerA.repeat();
    } else {
      if (_vinylControllerA.isAnimating) _vinylControllerA.stop();
    }

    if (isPlayingB) {
      if (!_vinylControllerB.isAnimating) _vinylControllerB.repeat();
    } else {
      if (_vinylControllerB.isAnimating) _vinylControllerB.stop();
    }

    final currentSong = playbackState.currentSong;
    final nextSong = playbackState.nextPreparedSong;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: tokens.border, width: 3.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(
            left: 18,
            right: 18,
            top: 14,
            bottom: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Píldora de arrastre superior
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: tokens.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Cabecera DJ Studio
              _buildHeader(tokens, playbackState, playerNotifier),
              const SizedBox(height: 16),

              // Dual Decks de Vinilo (Deck A y Deck B) con Play/Pause/Cue/Gain independientes
              _buildDualDecks(
                tokens,
                playbackState,
                playerNotifier,
                currentSong,
                nextSong,
                isPlayingA,
                isPlayingB,
              ),
              const SizedBox(height: 16),

              // Crossfader Físico Táctil (Deck A <---> Deck B)
              _buildCrossfaderSection(tokens, playbackState, playerNotifier),
              const SizedBox(height: 16),

              // Comic SFX Pad (Bocina DJ, Freno de Vinilo, Scratch, Loop 4s)
              _buildSfxPad(tokens, playbackState, playerNotifier),
              const SizedBox(height: 16),

              // Control de Tempo / BPM Pitch (0.8x a 1.5x)
              _buildPitchSection(tokens, playbackState, playerNotifier),
              const SizedBox(height: 16),

              // Configuración de Automix & Botón Mix Inmediato
              _buildAutomixSection(tokens, playbackState, playerNotifier),
              const SizedBox(height: 18),

              // Botón de Salir
              JuicyPressable(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    color: tokens.surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: tokens.border, width: 2.0),
                    boxShadow: [
                      BoxShadow(
                        color: tokens.comicShadow,
                        blurRadius: 0,
                        offset: const Offset(2, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      'CERRAR CONSOLA',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 1.2,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    ComicThemeTokens tokens,
    PlaybackState playbackState,
    dynamic playerNotifier,
  ) {
    final activeColor = tokens.isDark
        ? tokens.primary
        : ComicThemeTokens.auraPurpura;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: activeColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.border, width: 2.0),
            boxShadow: [
              BoxShadow(
                color: tokens.comicShadow,
                blurRadius: 0,
                offset: const Offset(2, 2),
              ),
            ],
          ),
          child: const Icon(
            Icons.headphones_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'AURA DJ STUDIO',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: playbackState.isMixerEnabled
                          ? activeColor
                          : tokens.surfaceLight,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: tokens.border, width: 1.2),
                    ),
                    child: Text(
                      playbackState.isMixerEnabled ? 'ON' : 'OFF',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: playbackState.isMixerEnabled
                            ? Colors.white
                            : tokens.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                'Doble reproductor dual, crossfader y efectos',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: playbackState.isMixerEnabled,
          activeThumbColor: activeColor,
          activeTrackColor: activeColor.withAlpha(120),
          onChanged: (val) {
            playerNotifier.setMixerEnabled(val);
          },
        ),
      ],
    );
  }

  Widget _buildDualDecks(
    ComicThemeTokens tokens,
    PlaybackState playbackState,
    dynamic playerNotifier,
    Song? currentSong,
    Song? nextSong,
    bool isPlayingA,
    bool isPlayingB,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // DECK A (Izquierda)
        Expanded(
          child: _buildDeckCard(
            tokens: tokens,
            label: 'DECK A',
            deckId: 'A',
            status: isPlayingA ? 'EN VIVO' : 'PAUSA',
            song: currentSong,
            isPlaying: isPlayingA,
            controller: _vinylControllerA,
            position: playbackState.position,
            duration: playbackState.duration,
            gain: playbackState.deckAGain,
            onTogglePlay: () => playerNotifier.toggleDeckPlayback('A'),
            onCue: () => playerNotifier.cueDeck('A'),
            onGainChanged: (v) => playerNotifier.setDeckGain('A', v),
            onSelectSong: null,
          ),
        ),
        const SizedBox(width: 10),
        // DECK B (Derecha)
        Expanded(
          child: _buildDeckCard(
            tokens: tokens,
            label: 'DECK B',
            deckId: 'B',
            status: isPlayingB
                ? 'EN VIVO'
                : (nextSong != null ? 'LISTA' : 'VACÍO'),
            song: nextSong,
            isPlaying: isPlayingB,
            controller: _vinylControllerB,
            position: playbackState.deckBPosition,
            duration: playbackState.deckBDuration,
            gain: playbackState.deckBGain,
            onTogglePlay: () => playerNotifier.toggleDeckPlayback('B'),
            onCue: () => playerNotifier.cueDeck('B'),
            onGainChanged: (v) => playerNotifier.setDeckGain('B', v),
            onSelectSong: () =>
                _showSongPicker(context, playbackState, playerNotifier, tokens),
          ),
        ),
      ],
    );
  }

  Widget _buildDeckCard({
    required ComicThemeTokens tokens,
    required String label,
    required String deckId,
    required String status,
    required Song? song,
    required bool isPlaying,
    required AnimationController controller,
    required Duration position,
    required Duration duration,
    required double gain,
    required VoidCallback onTogglePlay,
    required VoidCallback onCue,
    required ValueChanged<double> onGainChanged,
    required VoidCallback? onSelectSong,
  }) {
    final activeColor = tokens.isDark
        ? tokens.primary
        : ComicThemeTokens.auraPurpura;
    final isActiveDeck = isPlaying;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActiveDeck ? activeColor : tokens.border,
          width: isActiveDeck ? 2.5 : 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header del deck
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: isActiveDeck ? activeColor : tokens.textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: isActiveDeck
                      ? activeColor.withAlpha(40)
                      : tokens.surface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tokens.border, width: 1.0),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: isActiveDeck ? activeColor : tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Vinilo giratorio animado
          _buildVinylDisc(
            tokens: tokens,
            song: song,
            controller: controller,
            isSpinning: isPlaying,
            accentColor: activeColor,
          ),
          const SizedBox(height: 8),

          // Título y artista
          Text(
            song?.title ?? (deckId == 'B' ? 'Cargar canción...' : 'Sin pista'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          Text(
            song?.artist ?? '---',
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: tokens.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),

          // Contador de tiempo (mm:ss / mm:ss)
          Text(
            '${_formatDuration(position)} / ${_formatDuration(duration)}',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 8),

          // Fila de Controles DJ: [ PLAY/PAUSE ] y [ CUE ] (+ botón cargar si es Deck B)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Botón CUE
              JuicyPressable(
                onTap: onCue,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tokens.border, width: 1.5),
                  ),
                  child: Text(
                    'CUE',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Botón PLAY / PAUSE
              JuicyPressable(
                onTap: onTogglePlay,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: isPlaying ? activeColor : tokens.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: tokens.border, width: 1.8),
                  ),
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 16,
                    color: isPlaying ? Colors.white : tokens.textPrimary,
                  ),
                ),
              ),

              // Botón Cargar Pista (en Deck B)
              if (onSelectSong != null) ...[
                const SizedBox(width: 6),
                JuicyPressable(
                  onTap: onSelectSong,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: tokens.border, width: 1.5),
                    ),
                    child: Icon(
                      Icons.queue_music_rounded,
                      size: 14,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // Control de Ganancia / Gain Trim del Deck
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'GAIN',
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                '${(gain * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w900,
                  color: tokens.textPrimary,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: activeColor,
              inactiveTrackColor: tokens.border.withAlpha(50),
              thumbColor: activeColor,
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: gain,
              min: 0.0,
              max: 1.0,
              onChanged: onGainChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVinylDisc({
    required ComicThemeTokens tokens,
    required Song? song,
    required AnimationController controller,
    required bool isSpinning,
    required Color accentColor,
  }) {
    const size = 76.0;

    Widget disc = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF141416),
        border: Border.all(color: tokens.border, width: 2.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.76,
            height: size * 0.76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF2A2A2E), width: 1.2),
            ),
          ),
          Container(
            width: size * 0.54,
            height: size * 0.54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF35353A), width: 1.0),
            ),
          ),
          ClipOval(
            child: SizedBox(
              width: size * 0.36,
              height: size * 0.36,
              child: song != null
                  ? CachedArtworkWidget(
                      id: song.id,
                      albumName: song.album,
                      remoteUrl: song.artworkUrl,
                      fit: BoxFit.cover,
                      nullArtworkWidget: Container(
                        color: accentColor,
                        child: const Icon(
                          Icons.music_note,
                          color: Colors.white,
                          size: 13,
                        ),
                      ),
                    )
                  : Container(
                      color: tokens.surface,
                      child: Icon(
                        Icons.album_rounded,
                        color: tokens.textSecondary,
                        size: 13,
                      ),
                    ),
            ),
          ),
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (isSpinning) {
      return AnimatedBuilder(
        animation: controller,
        builder: (_, child) {
          return Transform.rotate(
            angle: controller.value * 2 * math.pi,
            child: child,
          );
        },
        child: disc,
      );
    }
    return disc;
  }

  Widget _buildCrossfaderSection(
    ComicThemeTokens tokens,
    PlaybackState playbackState,
    dynamic playerNotifier,
  ) {
    final pos = playbackState.crossfaderPosition;
    final percentA = ((1.0 - (pos > 0 ? pos : 0.0)) * 100).toInt();
    final percentB = (((pos < 0 ? (1.0 + pos) : 1.0)) * 100).toInt();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, size: 16, color: tokens.textPrimary),
                  const SizedBox(width: 6),
                  Text(
                    'CROSSFADER MANUAL',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      color: tokens.textPrimary,
                    ),
                  ),
                ],
              ),
              JuicyPressable(
                onTap: () => playerNotifier.setCrossfaderPosition(0.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tokens.border, width: 1.2),
                  ),
                  child: Text(
                    'Centrar (0.0)',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: tokens.isDark
                  ? tokens.primary
                  : ComicThemeTokens.auraPurpura,
              inactiveTrackColor: tokens.border.withAlpha(60),
              thumbColor: tokens.isDark
                  ? tokens.primary
                  : ComicThemeTokens.auraPurpura,
              trackHeight: 6,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              value: pos,
              min: -1.0,
              max: 1.0,
              divisions: 20,
              onChanged: (v) => playerNotifier.setCrossfaderPosition(v),
            ),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DECK A: $percentA%',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: pos < 0
                      ? (tokens.isDark
                            ? tokens.primary
                            : ComicThemeTokens.auraPurpura)
                      : tokens.textSecondary,
                ),
              ),
              Text(
                pos.abs() < 0.05
                    ? '⚖️ BALANCE PERFECTO'
                    : (pos < 0 ? '◀ FADE A' : 'FADE B ▶'),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: tokens.textSecondary,
                ),
              ),
              Text(
                'DECK B: $percentB%',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: pos > 0
                      ? (tokens.isDark
                            ? tokens.primary
                            : ComicThemeTokens.auraPurpura)
                      : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSfxPad(
    ComicThemeTokens tokens,
    PlaybackState playbackState,
    dynamic playerNotifier,
  ) {
    final isLoopActive = playbackState.isQuickLoopActive;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.grid_view_rounded,
                size: 16,
                color: tokens.textPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                'PAD DE EFECTOS SFX & LOOPS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: tokens.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Dispara efectos en vivo sobre la mezcla',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 12),

          // Botonera cómic 2x2
          Row(
            children: [
              // 📢 AIRHORN
              Expanded(
                child: _buildSfxButton(
                  tokens: tokens,
                  icon: Icons.campaign_rounded,
                  label: 'BOCINA DJ',
                  color: const Color(0xFFFFB300),
                  onTap: () {
                    playerNotifier.triggerDjSfx('airhorn');
                  },
                ),
              ),
              const SizedBox(width: 10),
              // 🛑 FRENO DE VINILO
              Expanded(
                child: _buildSfxButton(
                  tokens: tokens,
                  icon: Icons.motion_photos_pause_rounded,
                  label: 'FRENO VINILO',
                  color: const Color(0xFFE53935),
                  onTap: () {
                    playerNotifier.triggerVinylBrake();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // 💿 SCRATCH
              Expanded(
                child: _buildSfxButton(
                  tokens: tokens,
                  icon: Icons.album_rounded,
                  label: 'SCRATCH',
                  color: const Color(0xFF00ACC1),
                  onTap: () {
                    playerNotifier.triggerDjSfx('scratch');
                  },
                ),
              ),
              const SizedBox(width: 10),
              // 🔁 LOOP 4s
              Expanded(
                child: _buildSfxButton(
                  tokens: tokens,
                  icon: Icons.repeat_rounded,
                  label: isLoopActive ? 'LOOP [4s ACTIVO]' : 'LOOP 4s',
                  color: isLoopActive
                      ? const Color(0xFF43A047)
                      : (tokens.isDark
                            ? tokens.primary
                            : ComicThemeTokens.auraPurpura),
                  isActive: isLoopActive,
                  onTap: () {
                    playerNotifier.toggleQuickLoop(seconds: 4);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSfxButton({
    required ComicThemeTokens tokens,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return JuicyPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? Colors.white : tokens.border,
            width: isActive ? 2.8 : 2.0,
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPitchSection(
    ComicThemeTokens tokens,
    PlaybackState playbackState,
    dynamic playerNotifier,
  ) {
    final rate = playbackState.playbackRate;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.speed_rounded,
                    size: 16,
                    color: tokens.textPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'PITCH / TEMPO (BPM)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      color: tokens.textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tokens.border, width: 1.2),
                ),
                child: Text(
                  '${rate.toStringAsFixed(2)}x',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: tokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: tokens.isDark
                  ? tokens.primary
                  : ComicThemeTokens.auraPurpura,
              inactiveTrackColor: tokens.border.withAlpha(60),
              thumbColor: tokens.isDark
                  ? tokens.primary
                  : ComicThemeTokens.auraPurpura,
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            ),
            child: Slider(
              value: rate,
              min: 0.8,
              max: 1.5,
              divisions: 14,
              onChanged: (v) => playerNotifier.setPlaybackRate(v),
            ),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildRateChip(
                tokens,
                0.85,
                '0.85x (Slow)',
                rate,
                playerNotifier,
              ),
              _buildRateChip(
                tokens,
                1.0,
                '1.0x (Normal)',
                rate,
                playerNotifier,
              ),
              _buildRateChip(
                tokens,
                1.15,
                '1.15x (Fast)',
                rate,
                playerNotifier,
              ),
              _buildRateChip(tokens, 1.25, '1.25x (DJ)', rate, playerNotifier),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRateChip(
    ComicThemeTokens tokens,
    double targetRate,
    String label,
    double currentRate,
    dynamic playerNotifier,
  ) {
    final isSelected = (currentRate - targetRate).abs() < 0.04;
    final activeColor = tokens.isDark
        ? tokens.primary
        : ComicThemeTokens.auraPurpura;

    return JuicyPressable(
      onTap: () => playerNotifier.setPlaybackRate(targetRate),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : tokens.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor : tokens.border,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: isSelected ? Colors.white : tokens.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildAutomixSection(
    ComicThemeTokens tokens,
    PlaybackState playbackState,
    dynamic playerNotifier,
  ) {
    final duration = playbackState.crossfadeDurationSeconds;
    final durationOptions = [2, 4, 6, 8, 10, 12];
    final activeColor = tokens.isDark
        ? tokens.primary
        : ComicThemeTokens.auraPurpura;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            blurRadius: 0,
            offset: const Offset(3, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DURACIÓN DE CROSSFADE AUTOMIX',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Tiempo de fundido cruzado al terminar cada canción',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: durationOptions.map((sec) {
              final isSel = sec == duration;
              return JuicyPressable(
                onTap: () => playerNotifier.setCrossfadeDuration(sec),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isSel ? activeColor : tokens.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSel ? activeColor : tokens.border,
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    '${sec}s',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: isSel ? Colors.white : tokens.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // Botón MIX INMEDIATO (Quick Transition)
          JuicyPressable(
            onTap: () {
              playerNotifier.triggerQuickTransition();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: tokens.border,
                  content: const Text(
                    '⚡ Mezclando a la siguiente pista...',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  duration: const Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border, width: 2.0),
                boxShadow: [
                  BoxShadow(
                    color: tokens.comicShadow,
                    blurRadius: 0,
                    offset: const Offset(2.5, 2.5),
                  ),
                ],
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.bolt_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 6),
                  Text(
                    'MIX INMEDIATO (2s)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSongPicker(
    BuildContext context,
    PlaybackState playbackState,
    dynamic playerNotifier,
    ComicThemeTokens tokens,
  ) {
    final songs = playbackState.queue;
    if (songs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: tokens.border,
          content: const Text(
            'No hay pistas en la cola para cargar en Deck B',
            style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
          ),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.65,
          ),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: tokens.border, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: tokens.comicShadow,
                blurRadius: 0,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'SELECCIONAR PISTA PARA DECK B',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: tokens.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: songs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, index) {
                    final song = songs[index];
                    final isCurrent = song.id == playbackState.currentSong?.id;
                    final isNext =
                        song.id == playbackState.nextPreparedSong?.id;

                    return JuicyPressable(
                      onTap: () {
                        playerNotifier.loadDeckBSong(song);
                        Navigator.of(ctx).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isNext
                              ? tokens.primary.withAlpha(40)
                              : tokens.surfaceLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isNext ? tokens.primary : tokens.border,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                width: 36,
                                height: 36,
                                child: CachedArtworkWidget(
                                  id: song.id,
                                  albumName: song.album,
                                  remoteUrl: song.artworkUrl,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    song.title,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: tokens.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    song.artist,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (isCurrent)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: tokens.border,
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  'DECK A',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                            if (isNext)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'CARGADA',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
