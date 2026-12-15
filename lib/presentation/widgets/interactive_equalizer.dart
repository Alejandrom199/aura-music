import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import 'juicy_equalizer.dart';
import 'juicy_pressable.dart';

/// Componente interactivo y desacoplado para barras de ecualizador animadas.
/// Al tocarse, SIEMPRE alterna reproducción / pausa de manera centralizada
/// y segura, evitando reinicios indeseados de canciones en cualquier pantalla.
class InteractiveEqualizer extends ConsumerWidget {
  final bool isPlaying;
  final double size;
  final Color? color;
  final VoidCallback? onTap;

  const InteractiveEqualizer({
    super.key,
    required this.isPlaying,
    this.size = 20,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final effectiveColor =
        color ?? (tokens.isDark ? tokens.primary : tokens.textPrimary);

    return JuicyPressable(
      enableHaptic: true,
      onTap:
          onTap ??
          () => ref.read(playerNotifierProvider.notifier).togglePlayPause(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: JuicyEqualizer(
          isPlaying: isPlaying,
          color: effectiveColor,
          size: size,
        ),
      ),
    );
  }
}
