import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../domain/entities/lyric_line.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import 'juicy_pressable.dart';

/// Vista de Letras estilo Cómic / Karaoke sincronizado.
/// Conecta automáticamente con LRCLIB y caché local offline.
/// Resalta el verso activo en Púrpura Aura (#C026D3 / #851980) y lo mantiene
/// SIEMPRE CENTRADO verticalmente de forma suave e interactiva.
/// Incluye botón esquinero superior derecho para expandir a pantalla completa.
class LyricsView extends ConsumerStatefulWidget {
  final Song song;
  final bool isFullScreen;
  final VoidCallback? onToggleFullScreen;

  const LyricsView({
    super.key,
    required this.song,
    this.isFullScreen = false,
    this.onToggleFullScreen,
  });

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  bool _userIsScrolling = false;
  Timer? _userScrollDebounce;
  int _lastActiveIndex = -1;
  List<GlobalKey> _lineKeys = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(lyricsNotifierProvider.notifier).loadLyricsForSong(widget.song);
    });
  }

  @override
  void didUpdateWidget(covariant LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      _lastActiveIndex = -1;
      _lineKeys = [];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(lyricsNotifierProvider.notifier)
            .loadLyricsForSong(widget.song);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _userScrollDebounce?.cancel();
    super.dispose();
  }

  int _findActiveIndex(List<LyricLine> lines, Duration position) {
    int active = 0;
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= position) {
        active = i;
      } else {
        break;
      }
    }
    return active;
  }

  void _scrollToActiveIndex(int index) {
    if (!_scrollController.hasClients || _userIsScrolling) return;
    if (index < 0 || index >= _lineKeys.length) return;

    final context = _lineKeys[index].currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.5, // CENTRADO EXACTO vertical en el viewport
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  Widget _buildTopRightFullscreenButton(ComicThemeTokens tokens) {
    if (widget.isFullScreen) return const SizedBox.shrink();

    return Positioned(
      top: 8,
      right: 8,
      child: JuicyPressable(
        onTap:
            widget.onToggleFullScreen ??
            () => ref.read(lyricsNotifierProvider.notifier).toggleFullScreen(),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: tokens.surface.withAlpha(235),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.border, width: 1.8),
            boxShadow: [
              BoxShadow(
                color: tokens.comicShadow,
                blurRadius: 0,
                offset: const Offset(2, 2),
              ),
            ],
          ),
          child: Icon(
            Icons.fullscreen_rounded,
            color: tokens.textPrimary,
            size: 20,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final lyricsState = ref.watch(lyricsNotifierProvider);
    final position = ref.watch(
      playerNotifierProvider.select((s) => s.position),
    );

    final Color activeColor = tokens.isBarcelona
        ? tokens.accent
        : (tokens.isDark
              ? ComicThemeTokens.auraPurpuraBright
              : ComicThemeTokens.auraPurpura);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double viewportHeight = constraints.maxHeight;

        // 1. Estado de Carga
        if (lyricsState.isLoading) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.5,
                    valueColor: AlwaysStoppedAnimation<Color>(activeColor),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'BUSCANDO LETRA...',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    letterSpacing: 1.5,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Consultando LRCLIB & Caché',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }

        // 2. Estado de Error o Sin Letra
        final lyrics = lyricsState.currentLyrics;
        if (lyricsState.errorMessage != null ||
            lyrics == null ||
            lyrics.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lyrics_outlined,
                    size: 46,
                    color: tokens.textSecondary.withAlpha(160),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'LETRA NO DISPONIBLE',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      letterSpacing: 1.2,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'No encontramos los versos para esta pista.\nSi no tienes conexión a internet (WiFi apagado), conéctate una vez para guardarla permanentemente en el teléfono.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: tokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () {
                      ref
                          .read(lyricsNotifierProvider.notifier)
                          .loadLyricsForSong(widget.song, forceRefresh: true);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.surfaceLight,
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.refresh_rounded,
                            size: 16,
                            color: tokens.textPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'REINTENTAR',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                              letterSpacing: 1.0,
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
          );
        }

        // 3. Letras no sincronizadas (texto estático)
        if (!lyrics.isSynced || lyrics.lines.isEmpty) {
          return Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: tokens.border, width: 1.5),
                        ),
                        child: Text(
                          'LETRA ESTÁTICA (NO SINCRONIZADA)',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        lyrics.plainLyrics ?? '',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: widget.isFullScreen ? 18 : 15,
                          fontWeight: FontWeight.w600,
                          height: 1.8,
                          color: tokens.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildTopRightFullscreenButton(tokens),
            ],
          );
        }

        // 4. Letras Sincronizadas (Karaoke Interactivo SIEMPRE CENTRADO)
        final lines = lyrics.lines;
        final activeIndex = _findActiveIndex(lines, position);

        // Inicializar claves para cálculo preciso de offsets si cambió la cantidad
        if (_lineKeys.length != lines.length) {
          _lineKeys = List.generate(lines.length, (_) => GlobalKey());
        }

        // Auto-scroll centrado suave si cambió de verso
        if (activeIndex != _lastActiveIndex) {
          _lastActiveIndex = activeIndex;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToActiveIndex(activeIndex);
          });
        }

        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollStartNotification &&
                    notification.dragDetails != null) {
                  _userIsScrolling = true;
                  _userScrollDebounce?.cancel();
                } else if (notification is ScrollEndNotification) {
                  _userScrollDebounce?.cancel();
                  _userScrollDebounce = Timer(
                    const Duration(milliseconds: 2200),
                    () {
                      if (mounted) {
                        setState(() {
                          _userIsScrolling = false;
                        });
                        _scrollToActiveIndex(activeIndex);
                      }
                    },
                  );
                }
                return false;
              },
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  vertical: viewportHeight * 0.45,
                  horizontal: widget.isFullScreen ? 24 : 14,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < lines.length; i++)
                      Builder(
                        builder: (ctx) {
                          final line = lines[i];
                          final isActive = i == activeIndex;

                          return GestureDetector(
                            key: _lineKeys[i],
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _userIsScrolling = false;
                              ref
                                  .read(playerNotifierProvider.notifier)
                                  .seek(line.timestamp);
                              _scrollToActiveIndex(i);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                              margin: EdgeInsets.symmetric(
                                vertical: widget.isFullScreen ? 6 : 4,
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: widget.isFullScreen ? 16 : 12,
                                vertical: isActive
                                    ? (widget.isFullScreen ? 12 : 8)
                                    : (widget.isFullScreen ? 6 : 4),
                              ),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? activeColor.withAlpha(
                                        tokens.isDark ? 38 : 28,
                                      )
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isActive
                                      ? activeColor.withAlpha(160)
                                      : Colors.transparent,
                                  width: 1.8,
                                ),
                              ),
                              child: Text(
                                line.text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: isActive
                                      ? (widget.isFullScreen ? 22 : 17)
                                      : (widget.isFullScreen ? 16.5 : 14.5),
                                  fontWeight: isActive
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                  height: 1.35,
                                  letterSpacing: isActive ? 0.3 : 0.1,
                                  color: isActive
                                      ? activeColor
                                      : tokens.textSecondary.withAlpha(
                                          tokens.isDark ? 160 : 180,
                                        ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
            _buildTopRightFullscreenButton(tokens),
          ],
        );
      },
    );
  }
}
