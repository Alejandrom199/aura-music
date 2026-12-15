import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../application/providers.dart';
import '../theme/comic_theme_tokens.dart';

/// Widget de carátula de álbum de alto rendimiento con caché en memoria.
/// Resuelve el parpadeo y la pantalla negra al consultar los bytes una sola vez
/// y almacenarlos en memoria para renderizado sincrónico e instantáneo.
class CachedArtworkWidget extends ConsumerStatefulWidget {
  final int id;
  final String? albumName;

  /// Portada remota (miniatura de YouTube). Si existe, tiene prioridad y no
  /// se consulta el MediaStore.
  final String? remoteUrl;
  final ArtworkType type;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final BoxFit fit;
  final Widget? nullArtworkWidget;
  final int size;
  final int quality;

  const CachedArtworkWidget({
    super.key,
    required this.id,
    this.albumName,
    this.remoteUrl,
    this.type = ArtworkType.AUDIO,
    this.width,
    this.height,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.nullArtworkWidget,
    this.size = 300,
    this.quality = 100,
  });

  /// Caché en memoria para evitar llamadas continuas al MediaStore
  static final Map<int, Uint8List?> _memoryCache = {};
  static final Set<int> _pendingRequests = {};
  static final OnAudioQuery _audioQuery = OnAudioQuery();

  /// Limpiar caché si es necesario (ej. cambio masivo de biblioteca)
  static void clearCache() {
    _memoryCache.clear();
    _pendingRequests.clear();
  }

  /// Obtener los bytes de la carátula para notificaciones nativas o widgets.
  /// Con [remoteUrl] (miniatura de YouTube) la descarga en vez de usar MediaStore.
  static Future<Uint8List?> getArtworkBytes(
    int id, {
    int size = 500,
    String? remoteUrl,
  }) async {
    if (_memoryCache.containsKey(id)) {
      return _memoryCache[id];
    }
    if (remoteUrl != null) {
      final bytes = await _downloadBytes(remoteUrl);
      if (bytes != null) _memoryCache[id] = bytes;
      return bytes;
    }
    try {
      final bytes = await _audioQuery.queryArtwork(
        id,
        ArtworkType.AUDIO,
        format: ArtworkFormat.JPEG,
        size: size,
        quality: 90,
      );
      _memoryCache[id] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// Sin red la notificación simplemente queda sin portada.
  static Future<Uint8List?> _downloadBytes(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final response = await (await client.getUrl(Uri.parse(url))).close();
      if (response.statusCode != HttpStatus.ok) return null;
      final builder = BytesBuilder(copy: false);
      await response.forEach(builder.add);
      return builder.takeBytes();
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  @override
  ConsumerState<CachedArtworkWidget> createState() =>
      _CachedArtworkWidgetState();
}

class _CachedArtworkWidgetState extends ConsumerState<CachedArtworkWidget> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _loadArtwork();
  }

  @override
  void didUpdateWidget(covariant CachedArtworkWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.remoteUrl != widget.remoteUrl) {
      _loadArtwork();
    }
  }

  void _loadArtwork() {
    if (widget.remoteUrl != null) return;

    if (CachedArtworkWidget._memoryCache.containsKey(widget.id)) {
      _bytes = CachedArtworkWidget._memoryCache[widget.id];
      return;
    }

    _bytes = null;

    if (!CachedArtworkWidget._pendingRequests.contains(widget.id)) {
      CachedArtworkWidget._pendingRequests.add(widget.id);

      CachedArtworkWidget._audioQuery
          .queryArtwork(
            widget.id,
            widget.type,
            format: ArtworkFormat.JPEG,
            size: widget.size,
            quality: widget.quality,
          )
          .then((bytes) {
            CachedArtworkWidget._memoryCache[widget.id] = bytes;
            CachedArtworkWidget._pendingRequests.remove(widget.id);
            if (mounted) {
              setState(() {
                _bytes = bytes;
              });
            }
          })
          .catchError((_) {
            CachedArtworkWidget._memoryCache[widget.id] = null;
            CachedArtworkWidget._pendingRequests.remove(widget.id);
            if (mounted) {
              setState(() {
                _bytes = null;
              });
            }
          });
    } else {
      // Ya hay una solicitud en curso, esperar brevemente
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted) {
          setState(() {
            _bytes = CachedArtworkWidget._memoryCache[widget.id];
          });
        }
      });
    }
  }

  Widget _buildFallback(ComicThemeTokens tokens) {
    if (tokens.isBarcelona) {
      return Container(
        width: widget.width,
        height: widget.height,
        color: const Color(0xFFFFDD00),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(
              (widget.width != null ? widget.width! * 0.12 : 5.0)
                  .clamp(3.0, 24.0)
                  .toDouble(),
            ),
            child: Image.asset(
              'assets/images/barcelona-comic.png',
              fit: BoxFit.contain,
            ),
          ),
        ),
      );
    }
    return widget.nullArtworkWidget ??
        Container(
          width: widget.width,
          height: widget.height,
          color: tokens.surfaceLight,
          child: Center(
            child: Icon(
              Icons.music_note_rounded,
              color: tokens.textSecondary,
              size: (widget.width != null ? widget.width! * 0.5 : 32.0)
                  .clamp(16.0, 48.0)
                  .toDouble(),
            ),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final radius = widget.borderRadius ?? BorderRadius.circular(8);

    final customCover = widget.albumName != null
        ? ref.watch(
            albumCoverNotifierProvider.select(
              (m) => m[widget.albumName!.trim().toLowerCase()],
            ),
          )
        : null;

    Widget imageContent;
    if (widget.remoteUrl != null) {
      imageContent = Image.network(
        widget.remoteUrl!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildFallback(tokens),
      );
    } else if (customCover != null &&
        customCover.isNotEmpty &&
        File(customCover).existsSync()) {
      imageContent = Image.file(
        File(customCover),
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildFallback(tokens),
      );
    } else if (_bytes != null && _bytes!.isNotEmpty) {
      imageContent = Image.memory(
        _bytes!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true, // Evita cualquier parpadeo al cambiar de pista
        errorBuilder: (context, error, stackTrace) => _buildFallback(tokens),
      );
    } else {
      imageContent = _buildFallback(tokens);
    }

    if (radius == BorderRadius.zero) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: imageContent,
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: imageContent,
      ),
    );
  }
}
