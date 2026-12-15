import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Ecualizador de ritmo animado estilo cómic/pop:
/// Muestra barras dinámicas que oscilan al ritmo de la música cuando [isPlaying] es true,
/// y descansan en una altura mínima cuando está en pausa.
class JuicyEqualizer extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final double size;
  final int barCount;

  const JuicyEqualizer({
    super.key,
    required this.isPlaying,
    required this.color,
    this.size = 20,
    this.barCount = 4,
  });

  @override
  State<JuicyEqualizer> createState() => _JuicyEqualizerState();
}

class _JuicyEqualizerState extends State<JuicyEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant JuicyEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying != oldWidget.isPlaying) {
      if (widget.isPlaying) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.size;
    final height = widget.size;
    final barWidth = (width / (widget.barCount * 1.6)).clamp(2.5, 5.0);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SizedBox(
          width: width,
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(widget.barCount, (index) {
              double ratio;
              if (widget.isPlaying) {
                // Cálculo desfasado armónico para ritmo visual agradable
                final phase = (index * 0.28);
                final val = math.sin((_controller.value + phase) * 2 * math.pi);
                ratio = 0.25 + 0.75 * ((val + 1) / 2);
              } else {
                // Altura de reposo
                ratio = 0.25;
              }

              return AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: barWidth,
                height: (height * ratio).clamp(3.0, height),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(barWidth / 2),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
