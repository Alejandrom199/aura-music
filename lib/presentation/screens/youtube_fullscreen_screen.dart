import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:async';

import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../widgets/youtube_player_host.dart';

/// Video de YouTube en pantalla completa, horizontal y sin barras del sistema.
///
/// El video lo dibuja [YoutubePlayerHost] encima de todo, así que los botones
/// van en las franjas negras a los lados (si quedaran encima, el video los
/// taparía). Al salir se restauran la orientación y las barras.
class YoutubeFullscreenScreen extends ConsumerStatefulWidget {
  const YoutubeFullscreenScreen({super.key});

  /// Ancho mínimo de cada franja lateral, para que quepan los botones.
  static const double sideBarWidth = 64;

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const YoutubeFullscreenScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  ConsumerState<YoutubeFullscreenScreen> createState() =>
      _YoutubeFullscreenScreenState();
}

class _YoutubeFullscreenScreenState
    extends ConsumerState<YoutubeFullscreenScreen> {
  /// Espera después de quedar en horizontal antes de poner el video.
  static const Duration _settleDelay = Duration(milliseconds: 400);

  /// El video se pone recién cuando la pantalla terminó de girar. El
  /// reproductor de YouTube mide su tamaño al girar; si lo hace a mitad de
  /// giro (pasa en teléfonos lentos) se queda con un tamaño viejo y el video
  /// sale como un cuadrado chico con negro alrededor.
  bool _isRotationSettled = false;
  Timer? _settleTimer;

  void _watchRotation(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    if (!isLandscape) {
      // Volvió a vertical a mitad de camino: se espera de nuevo.
      _settleTimer?.cancel();
      _settleTimer = null;
      return;
    }
    if (_isRotationSettled || _settleTimer != null) return;
    _settleTimer = Timer(_settleDelay, () {
      if (mounted) setState(() => _isRotationSettled = true);
    });
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    // Las mismas orientaciones que permite main.dart.
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    // Mostrar las barras explícitamente: en Android, pasar de immersiveSticky
    // directo a edgeToEdge las deja escondidas.
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  void _close() {
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    // Si la canción deja de ser de YouTube o se pasa a "solo carátula",
    // no hay video que mostrar.
    final canShowVideo =
        ref.watch(
          playerNotifierProvider.select(
            (s) => s.currentSong?.isYoutube ?? false,
          ),
        ) &&
        !ref.watch(youtubeDataSaverProvider);
    if (!canShowVideo) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _close());
    }
    final isPlaying = ref.watch(
      playerNotifierProvider.select((s) => s.isPlaying),
    );
    final title = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong?.title ?? ''),
    );

    _watchRotation(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Cada franja suma el borde del sistema (muesca, barra de gestos):
          // si el SafeArea quedara dentro de 64 px, empujaría los botones
          // fuera de la franja y no recibirían los toques.
          final insets = MediaQuery.viewPaddingOf(context);
          final leftBarWidth =
              YoutubeFullscreenScreen.sideBarWidth + insets.left;
          final rightBarWidth =
              YoutubeFullscreenScreen.sideBarWidth + insets.right;
          // 16:9 lo más grande posible, dejando las franjas para los botones.
          final maxVideoWidth =
              constraints.maxWidth -
              2 * (leftBarWidth > rightBarWidth ? leftBarWidth : rightBarWidth);
          var videoWidth = constraints.maxHeight * 16 / 9;
          if (videoWidth > maxVideoWidth) videoWidth = maxVideoWidth;
          final videoHeight = videoWidth * 9 / 16;

          return Stack(
            children: [
              Center(
                child: SizedBox(
                  width: videoWidth,
                  height: videoHeight,
                  child: YoutubeVideoSlot(
                    hideVideo: !_isRotationSettled,
                    overlay: const _FullscreenVideoControls(),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: leftBarWidth,
                child: Padding(
                  padding: EdgeInsets.only(left: insets.left),
                  child: Column(
                    children: [
                      // Lejos del borde: en modo inmersivo Android usa la
                      // franja superior para sus gestos y se traga el toque.
                      SizedBox(
                        height:
                            MediaQuery.systemGestureInsetsOf(context).top + 8,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.fullscreen_exit_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                        tooltip: 'Salir de pantalla completa',
                        onPressed: _close,
                      ),
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Center(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: rightBarWidth,
                child: Padding(
                  padding: EdgeInsets.only(right: insets.right),
                  child: Center(
                    child: IconButton(
                      icon: Icon(
                        isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                        color: Colors.white,
                        size: 44,
                      ),
                      tooltip: isPlaying ? 'Pausar' : 'Reproducir',
                      onPressed: () => ref
                          .read(playerNotifierProvider.notifier)
                          .togglePlayPause(),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Barra de duración sobre el video: aparece al tocar el video y se
/// desvanece sola a los pocos segundos (no mientras se arrastra).
class _FullscreenVideoControls extends ConsumerStatefulWidget {
  const _FullscreenVideoControls();

  @override
  ConsumerState<_FullscreenVideoControls> createState() =>
      _FullscreenVideoControlsState();
}

class _FullscreenVideoControlsState
    extends ConsumerState<_FullscreenVideoControls> {
  /// Cuánto queda visible la barra después del último toque.
  static const Duration _visibleFor = Duration(seconds: 3);

  bool _isVisible = false;
  Timer? _hideTimer;

  /// Posición mientras se arrastra: se salta al soltar, no en cada
  /// movimiento (cada salto recarga el video).
  double? _dragMs;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _show() {
    setState(() => _isVisible = true);
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_visibleFor, () {
      if (mounted && _dragMs == null) setState(() => _isVisible = false);
    });
  }

  void _onTap() {
    if (_isVisible) {
      _hideTimer?.cancel();
      setState(() => _isVisible = false);
    } else {
      _show();
    }
  }

  @override
  Widget build(BuildContext context) {
    final position = ref.watch(
      playerNotifierProvider.select((s) => s.position),
    );
    final duration = ref.watch(
      playerNotifierProvider.select((s) => s.duration),
    );
    final songDuration = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong?.duration),
    );
    final total = duration > Duration.zero
        ? duration
        : (songDuration ?? Duration.zero);
    final maxMs = total.inMilliseconds > 0
        ? total.inMilliseconds.toDouble()
        : 1.0;
    final valueMs = (_dragMs ?? position.inMilliseconds.toDouble()).clamp(
      0.0,
      maxMs,
    );
    final shownPosition = Duration(milliseconds: valueMs.round());

    const timeStyle = TextStyle(
      color: Colors.white,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );

    // Opaco: el toque es de la app y no del reproductor de YouTube.
    // Material: esta capa se dibuja en el host, encima del Navigator, donde
    // no hay Scaffold y el Slider lo necesita.
    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTap,
        child: AnimatedOpacity(
          opacity: _isVisible ? 1 : 0,
          duration: const Duration(milliseconds: 250),
          child: IgnorePointer(
            ignoring: !_isVisible,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black87, Colors.transparent],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: Row(
                      children: [
                        Text(
                          DurationFormatter.format(shownPosition),
                          style: timeStyle,
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: Colors.white,
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                              trackHeight: 3,
                            ),
                            child: Slider(
                              value: valueMs,
                              max: maxMs,
                              onChangeStart: (value) {
                                _hideTimer?.cancel();
                                setState(() => _dragMs = value);
                              },
                              onChanged: (value) =>
                                  setState(() => _dragMs = value),
                              onChangeEnd: (value) {
                                ref
                                    .read(playerNotifierProvider.notifier)
                                    .seek(
                                      Duration(milliseconds: value.round()),
                                    );
                                setState(() => _dragMs = null);
                                _scheduleHide();
                              },
                            ),
                          ),
                        ),
                        Text(DurationFormatter.format(total), style: timeStyle),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
