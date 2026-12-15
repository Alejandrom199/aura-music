import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';

/// Marca de agua del escudo de Barcelona SC para mostrar sutilmente
/// en el fondo de todas las pantallas cuando la apariencia activa es Modo Barcelona.
class BarcelonaWatermark extends ConsumerWidget {
  final double bottomPadding;
  final double size;
  final double opacity;

  const BarcelonaWatermark({
    super.key,
    this.bottomPadding = 0,
    this.size = 290,
    this.opacity = 0.14,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    if (!tokens.isBarcelona) return const SizedBox.shrink();

    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomPadding),
            child: Opacity(
              opacity: opacity,
              child: Image.asset(
                'assets/images/barcelona-comic.png',
                width: size,
                height: size,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
