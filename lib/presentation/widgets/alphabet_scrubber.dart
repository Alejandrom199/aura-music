import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';

/// Barra lateral vertical de navegación rápida por abecedario (A-Z #).
/// Permite tocar o deslizar el dedo verticalmente para saltar instantáneamente a la
/// primera canción que comience con dicha letra, mostrando un globo emergente cómic.
class AlphabetScrubber extends StatefulWidget {
  final List<Song>? songs;
  final List<String>? titles;
  final ScrollController scrollController;
  final double itemHeight;
  final ComicThemeTokens tokens;
  final double headerOffset;
  final int crossAxisCount;

  const AlphabetScrubber({
    super.key,
    this.songs,
    this.titles,
    required this.scrollController,
    this.itemHeight = 74.0,
    this.headerOffset = 0.0,
    this.crossAxisCount = 1,
    required this.tokens,
  }) : assert(
         songs != null || titles != null,
         'Must provide either songs or titles',
       );

  static const List<String> alphabet = [
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
    'K',
    'L',
    'M',
    'N',
    'O',
    'P',
    'Q',
    'R',
    'S',
    'T',
    'U',
    'V',
    'W',
    'X',
    'Y',
    'Z',
    '#',
  ];

  @override
  State<AlphabetScrubber> createState() => _AlphabetScrubberState();
}

class _AlphabetScrubberState extends State<AlphabetScrubber> {
  final GlobalKey _barKey = GlobalKey();
  String? _activeLetter;
  double _touchY = 0.0;
  bool _isDragging = false;
  Map<String, int> _letterIndexMap = {};

  List<String> get _resolvedTitles {
    if (widget.titles != null) return widget.titles!;
    if (widget.songs != null) return widget.songs!.map((s) => s.title).toList();
    return [];
  }

  @override
  void initState() {
    super.initState();
    _buildIndexMap();
  }

  @override
  void didUpdateWidget(covariant AlphabetScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.songs != oldWidget.songs || widget.titles != oldWidget.titles) {
      _buildIndexMap();
    }
  }

  void _buildIndexMap() {
    _letterIndexMap = {};
    final list = _resolvedTitles;
    for (int i = 0; i < list.length; i++) {
      final title = list[i].trim();
      if (title.isEmpty) continue;
      final norm = _normalizeChar(title[0]);
      if (RegExp(r'^[A-Z]$').hasMatch(norm)) {
        _letterIndexMap.putIfAbsent(norm, () => i);
      } else {
        _letterIndexMap.putIfAbsent('#', () => i);
      }
    }
  }

  String _normalizeChar(String char) {
    final upper = char.toUpperCase();
    switch (upper) {
      case 'Á':
      case 'À':
      case 'Â':
      case 'Ã':
      case 'Ä':
        return 'A';
      case 'É':
      case 'È':
      case 'Ê':
      case 'Ë':
        return 'E';
      case 'Í':
      case 'Ì':
      case 'Î':
      case 'Ï':
        return 'I';
      case 'Ó':
      case 'Ò':
      case 'Ô':
      case 'Õ':
      case 'Ö':
        return 'O';
      case 'Ú':
      case 'Ù':
      case 'Û':
      case 'Ü':
        return 'U';
      default:
        return upper;
    }
  }

  void _handleTouch(Offset localPosition, double totalHeight) {
    if (totalHeight <= 0) return;
    final singleLetterHeight = totalHeight / AlphabetScrubber.alphabet.length;
    final index = (localPosition.dy / singleLetterHeight).floor().clamp(
      0,
      AlphabetScrubber.alphabet.length - 1,
    );
    final letter = AlphabetScrubber.alphabet[index];

    setState(() {
      _touchY = localPosition.dy.clamp(20.0, totalHeight - 20.0);
      _isDragging = true;
    });

    if (_activeLetter != letter) {
      _activeLetter = letter;
      HapticFeedback.selectionClick();
      _scrollToLetter(letter);
    }
  }

  void _scrollToLetter(String letter) {
    if (!widget.scrollController.hasClients || _resolvedTitles.isEmpty) return;

    // Búsqueda instantánea O(1) con el mapa precomputado
    int? targetIndex = _letterIndexMap[letter];

    // Si la letra exacta no tiene canciones, buscar la más cercana hacia adelante
    if (targetIndex == null && letter != '#') {
      final letterCode = letter.codeUnitAt(0);
      for (int c = letterCode + 1; c <= 90; c++) {
        final nextLetter = String.fromCharCode(c);
        if (_letterIndexMap.containsKey(nextLetter)) {
          targetIndex = _letterIndexMap[nextLetter];
          break;
        }
      }
    }

    if (targetIndex != null) {
      final targetRow = targetIndex ~/ widget.crossAxisCount;
      final targetOffset = (widget.headerOffset + targetRow * widget.itemHeight)
          .clamp(0.0, widget.scrollController.position.maxScrollExtent);
      widget.scrollController.jumpTo(targetOffset);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalHeight = constraints.maxHeight;
        final isCompact = totalHeight < 360;
        final letterFontSize = isCompact ? 7.0 : 8.5;
        final verticalPadding = isCompact ? 2.0 : 6.0;

        return SizedBox(
          width: 60,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerRight,
            children: [
              // Tira vertical de letras
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragDown: (details) {
                  final box =
                      _barKey.currentContext?.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final local = box.globalToLocal(details.globalPosition);
                    _handleTouch(local, box.size.height);
                  }
                },
                onVerticalDragUpdate: (details) {
                  final box =
                      _barKey.currentContext?.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final local = box.globalToLocal(details.globalPosition);
                    _handleTouch(local, box.size.height);
                  }
                },
                onVerticalDragEnd: (_) {
                  setState(() {
                    _isDragging = false;
                    _activeLetter = null;
                  });
                },
                onVerticalDragCancel: () {
                  setState(() {
                    _isDragging = false;
                    _activeLetter = null;
                  });
                },
                onTapDown: (details) {
                  final box =
                      _barKey.currentContext?.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final local = box.globalToLocal(details.globalPosition);
                    _handleTouch(local, box.size.height);
                  }
                },
                onTapUp: (_) {
                  Future.delayed(const Duration(milliseconds: 300), () {
                    if (mounted) {
                      setState(() {
                        _isDragging = false;
                        _activeLetter = null;
                      });
                    }
                  });
                },
                child: Container(
                  key: _barKey,
                  width: 22,
                  padding: EdgeInsets.symmetric(vertical: verticalPadding),
                  decoration: BoxDecoration(
                    color: tokens.surface.withAlpha(200),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: tokens.border.withAlpha(80),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: AlphabetScrubber.alphabet.map((letter) {
                      final isSelected = _activeLetter == letter;
                      return Text(
                        letter,
                        style: TextStyle(
                          fontSize: letterFontSize,
                          fontWeight: isSelected
                              ? FontWeight.w900
                              : FontWeight.w700,
                          color: isSelected
                              ? tokens.primary
                              : tokens.textSecondary,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Globo flotante estilo cómic junto al dedo del usuario
              if (_isDragging && _activeLetter != null)
                Positioned(
                  right: 36,
                  top: _touchY - 24,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: tokens.comicShadow,
                          offset: const Offset(3, 3),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        _activeLetter!,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: tokens.primary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
