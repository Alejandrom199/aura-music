import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../application/providers.dart';
import 'youtube_player_mask.dart';

/// Marca el lugar donde una pantalla quiere ver el video de YouTube
/// (p. ej. la portada en NowPlaying). [YoutubePlayerHost] se coloca encima
/// con la forma [borderRadius]. Si hay varios, gana el último montado; al
/// cerrarse, vuelve a ganar el anterior (p. ej. al salir de pantalla completa).
class YoutubeVideoSlot extends StatefulWidget {
  const YoutubeVideoSlot({
    super.key,
    this.borderRadius = BorderRadius.zero,
    this.overlay,
    this.hideVideo = false,
  });

  /// Este lugar está activo pero todavía no debe mostrar el video (p. ej.
  /// mientras la pantalla gira): el video se esconde en vez de irse a otro
  /// lugar de más abajo.
  final bool hideVideo;

  /// Esquinas del lugar, para que el video calce con el diseño.
  final BorderRadius borderRadius;

  /// Capa que se dibuja ENCIMA del video (p. ej. controles en pantalla
  /// completa). Tiene que ir aquí: el video está sobre todas las pantallas,
  /// así que lo que la pantalla ponga encima del lugar queda tapado. Recibe
  /// los toques antes que el reproductor de YouTube. Conviene que sea
  /// `const`, para no reconstruir el reproductor en cada cuadro.
  final Widget? overlay;

  /// Lugares montados, del más antiguo al más nuevo.
  static final List<_YoutubeVideoSlotState> _slots = [];

  /// Rectángulo en pantalla y forma del lugar activo, o null si no hay.
  static ({Rect rect, BorderRadius borderRadius, Widget? overlay})?
  currentShape() {
    final slot = _slots.isEmpty ? null : _slots.last;
    final renderObject = slot?._slotKey.currentContext?.findRenderObject();
    if (slot == null ||
        slot.widget.hideVideo ||
        renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    // Con la transformación completa: la portada se achica con AnimatedScale
    // en pausa y `size` no incluye esa escala.
    return (
      rect: MatrixUtils.transformRect(
        renderObject.getTransformTo(null),
        Offset.zero & renderObject.size,
      ),
      borderRadius: slot.widget.borderRadius,
      overlay: slot.widget.overlay,
    );
  }

  @override
  State<YoutubeVideoSlot> createState() => _YoutubeVideoSlotState();
}

class _YoutubeVideoSlotState extends State<YoutubeVideoSlot> {
  final _slotKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    YoutubeVideoSlot._slots.add(this);
  }

  @override
  void dispose() {
    YoutubeVideoSlot._slots.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ocupa todo el espacio disponible: sin hijo, un ColoredBox mide 0x0
    // con restricciones sueltas (p. ej. dentro de un AnimatedSwitcher).
    // Fondo negro mientras el video se acomoda encima.
    return SizedBox.expand(
      key: _slotKey,
      child: const ColoredBox(color: Colors.black),
    );
  }
}

/// Única vista del reproductor oficial de YouTube en toda la app.
///
/// Va en `MaterialApp.builder`, encima del Navigator, para que el video no
/// se reinicie al cambiar de pantalla. Una vez montada no se desmonta: el
/// controlador no soporta recargar la vista. Sin canción de YouTube, se
/// mueve fuera de la pantalla.
///
/// Dónde se dibuja:
/// - en el [YoutubeVideoSlot] activo (pantalla de reproducción), si mide
///   al menos [minPlayerSize] y no está el modo "solo carátula";
/// - en cualquier otro caso, diminuto y fuera de la pantalla: la app es un
///   reproductor de música, no se muestra una tarjeta de video flotante, y
///   con un reproductor así de chico YouTube baja la calidad del video.
class YoutubePlayerHost extends ConsumerStatefulWidget {
  const YoutubePlayerHost({super.key});

  /// Va en `MaterialApp.navigatorObservers`. La vista está encima del
  /// Navigator, así que taparía las hojas inferiores y los diálogos:
  /// mientras haya uno abierto, el video se corre fuera de la pantalla.
  static final NavigatorObserver navigatorObserver = _PopupRouteObserver();

  /// Mínimo exigido por las políticas de YouTube para reproductores incrustados.
  static const double minPlayerSize = 200;

  @override
  ConsumerState<YoutubePlayerHost> createState() => _YoutubePlayerHostState();
}

class _YoutubePlayerHostState extends ConsumerState<YoutubePlayerHost>
    with SingleTickerProviderStateMixin {
  // Sigue al lugar marcado en cada frame, incluso durante las animaciones
  // de navegación (que mueven el lugar sin reconstruir esta vista).
  late final Ticker _slotTracker = createTicker((_) => _syncSlotShape());
  ({Rect rect, BorderRadius borderRadius, Widget? overlay})? _slotShape;
  bool _hasMountedPlayer = false;

  late final YoutubePlayerController _controller;
  StreamSubscription<YoutubePlayerValue>? _playerStateSubscription;
  PlayerState? _lastPlayerState;
  String? _appliedMaskCss;
  ({Size size, BorderRadius borderRadius})? _currentMask;

  @override
  void initState() {
    super.initState();
    _PopupRouteObserver.openPopups.addListener(_onPopupsChanged);
    _controller = ref.read(youtubePlayerControllerProvider);
    // Al cargar la página (o un video nuevo) la máscara se vuelve a aplicar.
    _playerStateSubscription = _controller.stream.listen((value) {
      if (value.playerState == _lastPlayerState) return;
      _lastPlayerState = value.playerState;
      _appliedMaskCss = null;
      _applyMask();
    });
  }

  void _syncSlotShape() {
    final shape = YoutubeVideoSlot.currentShape();
    // Durante animaciones el lugar puede medir 0 (proporción inválida) o
    // menos del mínimo de YouTube: en ese caso queda escondido.
    final usableShape =
        shape != null &&
            shape.rect.width >= YoutubePlayerHost.minPlayerSize &&
            shape.rect.height >= YoutubePlayerHost.minPlayerSize
        ? shape
        : null;
    if (usableShape != _slotShape) setState(() => _slotShape = usableShape);
  }

  void _setTracking(bool enabled) {
    if (enabled && !_slotTracker.isActive) {
      _slotTracker.start();
    } else if (!enabled && _slotTracker.isActive) {
      _slotTracker.stop();
      _slotShape = null;
    }
  }

  void _applyMask() {
    final mask = _currentMask;
    if (mask == null) return;
    final css = youtubePlayerMaskCss(mask.size, mask.borderRadius);
    if (css == _appliedMaskCss) return;
    _appliedMaskCss = css;
    _controller.webViewController
        .runJavaScript(applyPlayerMaskScript(css))
        // La página aún no carga: se reintenta en el próximo cambio de estado.
        .catchError((Object _) => _appliedMaskCss = null);
  }

  void _onPopupsChanged() => setState(() {});

  @override
  void dispose() {
    _PopupRouteObserver.openPopups.removeListener(_onPopupsChanged);
    _playerStateSubscription?.cancel();
    _slotTracker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isYoutubeActive = ref.watch(
      playerNotifierProvider.select((s) => s.currentSong?.isYoutube ?? false),
    );
    final isDataSaverOn = ref.watch(youtubeDataSaverProvider);
    if (isYoutubeActive) _hasMountedPlayer = true;
    if (!_hasMountedPlayer) return const SizedBox.shrink();

    final showVideo = isYoutubeActive && !isDataSaverOn;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _setTracking(showVideo);
      _applyMask();
    });

    final slot = _slotShape;
    final popupOpen = _PopupRouteObserver.openPopups.value > 0;
    final Rect rect;
    final BorderRadius borderRadius;
    Widget? overlay;
    if (!isYoutubeActive) {
      rect = _offscreenRect;
      borderRadius = BorderRadius.zero;
    } else if (showVideo && slot != null && !popupOpen) {
      rect = slot.rect;
      borderRadius = slot.borderRadius;
      overlay = slot.overlay;
    } else {
      // Fuera de la pantalla de reproducción (o en modo "solo carátula"):
      // escondido y diminuto.
      rect = _hiddenRect;
      borderRadius = BorderRadius.zero;
    }
    _currentMask = (size: rect.size, borderRadius: borderRadius);

    return Positioned.fromRect(
      rect: rect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: borderRadius,
        ),
        child: YoutubePlayer(
          controller: _controller,
          aspectRatio: rect.width / rect.height,
          // Transparente: la máscara deja ver la app en las esquinas.
          backgroundColor: Colors.transparent,
          enableFullScreenOnVerticalDrag: false,
          autoFullScreen: false,
          // El paquete dibuja la vista web en una capa aparte, encima de
          // todo: la capa del lugar solo queda encima si va por aquí.
          controlsBuilder: overlay == null ? null : (_, _) => overlay!,
        ),
      ),
    );
  }

  static const Rect _offscreenRect = Rect.fromLTWH(
    -YoutubePlayerHost.minPlayerSize * 2,
    0,
    YoutubePlayerHost.minPlayerSize,
    YoutubePlayerHost.minPlayerSize,
  );

  /// Diminuto y fuera de pantalla: con un reproductor así de chico YouTube
  /// baja a la calidad mínima de video.
  static const Rect _hiddenRect = Rect.fromLTWH(-1000, 0, 16, 9);
}

/// Cuenta las hojas inferiores y diálogos ([PopupRoute]) abiertos.
class _PopupRouteObserver extends NavigatorObserver {
  static final ValueNotifier<int> openPopups = ValueNotifier(0);

  void _update(Route<dynamic>? added, Route<dynamic>? removed) {
    var count = openPopups.value;
    if (added is PopupRoute) count++;
    if (removed is PopupRoute) count--;
    openPopups.value = count < 0 ? 0 : count;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _update(route, null);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _update(null, route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _update(null, route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _update(newRoute, oldRoute);
}
