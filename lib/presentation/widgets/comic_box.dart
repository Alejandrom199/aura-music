import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';

class ComicBox extends ConsumerWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? shadowColor;
  final BorderRadius? borderRadius;
  final double? borderWidth;
  final Offset? shadowOffset;
  final VoidCallback? onTap;

  const ComicBox({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderColor,
    this.shadowColor,
    this.borderRadius,
    this.borderWidth,
    this.shadowOffset,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = ref.watch(themeTokensProvider);
    final radius = borderRadius ?? BorderRadius.circular(16);

    final boxDecoration = tokens.comicDecoration(
      color: backgroundColor ?? tokens.surface,
      borderColor: borderColor ?? tokens.border,
      shadowColor: shadowColor ?? tokens.comicShadow,
      borderRadius: radius,
      customBorderWidth: borderWidth ?? tokens.borderWidth,
      customShadowOffset: shadowOffset ?? tokens.shadowOffset,
    );

    Widget content = Container(
      margin: margin,
      decoration: boxDecoration,
      child: ClipRRect(
        borderRadius: radius,
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: radius, onTap: onTap, child: content),
      );
    }

    return content;
  }
}
