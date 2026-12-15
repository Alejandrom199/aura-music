import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum AppThemeMode { system, comicDark, comicLight, barcelona }

class ComicThemeTokens {
  final AppThemeMode mode;
  final String displayName;
  final Color background;
  final Color surface;
  final Color surfaceLight;
  final Color border;
  final Color comicShadow;
  final Color primary;
  final Color accent;
  final Color textPrimary;
  final Color textSecondary;
  final double borderWidth;
  final Offset shadowOffset;
  final bool isDark;
  final bool isBarcelona;

  const ComicThemeTokens({
    required this.mode,
    required this.displayName,
    required this.background,
    required this.surface,
    required this.surfaceLight,
    required this.border,
    required this.comicShadow,
    required this.primary,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    this.borderWidth = 1.8,
    this.shadowOffset = const Offset(2.5, 2.5),
    this.isDark = true,
    this.isBarcelona = false,
  });

  static const Color comicHeartRed = Color(0xFFFF1744);
  static const Color auraPurpura = Color(
    0xFF851980,
  ); // Púrpura exacto del logo Aura (#851980)
  static const Color auraPurpuraBright = Color(
    0xFFC026D3,
  ); // Púrpura luminoso para fondo oscuro

  /// Color de resaltado del tema (elemento actual, botones de acción):
  /// rojo en Barcelona, púrpura Aura en los demás.
  Color get highlight {
    if (isBarcelona) return primary;
    return isDark ? auraPurpuraBright : auraPurpura;
  }

  Color get onPrimaryColor {
    if (isBarcelona) return Colors.white;
    if (isDark) return Colors.white; // Blanco sobre Púrpura en modo oscuro
    return Colors.white;
  }

  BoxDecoration comicDecoration({
    Color? color,
    BorderRadius? borderRadius,
    Color? borderColor,
    Color? shadowColor,
    double? customBorderWidth,
    Offset? customShadowOffset,
  }) {
    return BoxDecoration(
      color: color ?? surface,
      borderRadius: borderRadius ?? BorderRadius.circular(16),
      border: Border.all(
        color: borderColor ?? border,
        width: customBorderWidth ?? borderWidth,
      ),
      boxShadow: [
        BoxShadow(
          color: shadowColor ?? comicShadow,
          offset: customShadowOffset ?? shadowOffset,
          blurRadius: 0,
        ),
      ],
    );
  }

  Color get primaryButtonForeground {
    if (isBarcelona) return Colors.white;
    if (isDark) return Colors.white; // Blanco sobre Púrpura en botones oscuros
    return Colors.white;
  }

  Color get playButtonColor {
    if (isBarcelona) return const Color(0xFFD32F2F);
    if (isDark) return auraPurpura; // Púrpura del logo Aura en modo oscuro
    return auraPurpura; // Púrpura del logo Aura en modo claro
  }

  Color get playButtonForeground {
    if (isBarcelona) return Colors.white;
    if (isDark) return Colors.white;
    return Colors.white;
  }

  Color get playButtonBorder {
    if (isBarcelona) return const Color(0xFF121214);
    if (isDark) return const Color(0xFF161617);
    return const Color(0xFF18181B); // Borde negro tinta para modo claro
  }

  Color get playButtonShadow {
    if (isBarcelona) return const Color(0xFFD32F2F);
    if (isDark) return const Color(0xFF000000);
    return const Color(0xFF18181B); // Sombra cómic negra dura pop
  }

  // Predefined themes
  static const ComicThemeTokens comicDark = ComicThemeTokens(
    mode: AppThemeMode.comicDark,
    displayName: 'Modo Oscuro',
    background: Color(0xFF161617), // Exacto solicitado por el usuario
    surface: Color(0xFF222225),
    surfaceLight: Color(0xFF2D2D32),
    border: Color(
      0xFF000000,
    ), // Trazo de tinta negra cómic pura de alto contraste
    comicShadow: Color(0xFF000000),
    primary: Color(
      0xFFC026D3,
    ), // Púrpura Aura luminoso: cero amarillo en modo oscuro
    accent: Color(0xFFE879F9), // Púrpura suave
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFFA1A1AA),
    borderWidth: 2.0,
    shadowOffset: Offset(2.5, 2.5),
    isDark: true,
    isBarcelona: false,
  );

  static const ComicThemeTokens comicLight = ComicThemeTokens(
    mode: AppThemeMode.comicLight,
    displayName: 'Modo Claro',
    background: Color(0xFFF3F3F6), // Papel cómic claro
    surface: Color(0xFFFFFFFF),
    surfaceLight: Color(0xFFE5E7EB),
    border: Color(0xFF18181B), // Tinta negra sólida
    comicShadow: Color(0xFF18181B), // Sombra sólida dura pop
    primary: Color(0xFF18181B), // Negro tinta puro: cero amarillo en modo claro
    accent: Color(0xFF2563EB),
    textPrimary: Color(0xFF18181B), // Negro tinta puro de máximo contraste
    textSecondary: Color(0xFF4B5563), // Gris carbón legible y nítido
    borderWidth: 2.0,
    shadowOffset: Offset(2.5, 2.5),
    isDark: false,
    isBarcelona: false,
  );

  static const ComicThemeTokens barcelona = ComicThemeTokens(
    mode: AppThemeMode.barcelona,
    displayName: 'Modo Barcelona SC',
    background: Color(0xFFFFDD00), // Amarillo Canario Ídolo oficial
    surface: Color(0xFFFFFFFF), // Contenedores blancos contrastados
    surfaceLight: Color(0xFFFFF7C2), // Amarillo suave para selecciones
    border: Color(0xFF121214), // Trazo de tinta negra
    comicShadow: Color(0xFFD32F2F), // Sombra sólida Rojo Pasión BSC
    primary: Color(0xFFD32F2F), // Rojo Pasión BSC
    accent: Color(0xFF121214), // Negro
    textPrimary: Color(0xFF121214), // Texto negro de alto contraste
    textSecondary: Color(0xFF424248), // Gris oscuro muy legible
    borderWidth: 2.0,
    shadowOffset: Offset(2.8, 2.8),
    isDark: false,
    isBarcelona: true,
  );

  static ComicThemeTokens fromMode(
    AppThemeMode mode, {
    Brightness? platformBrightness,
  }) {
    switch (mode) {
      case AppThemeMode.system:
        final isDark =
            (platformBrightness ??
                WidgetsBinding
                    .instance
                    .platformDispatcher
                    .platformBrightness) ==
            Brightness.dark;
        return isDark ? comicDark : comicLight;
      case AppThemeMode.comicDark:
        return comicDark;
      case AppThemeMode.comicLight:
        return comicLight;
      case AppThemeMode.barcelona:
        return barcelona;
    }
  }

  ThemeData toThemeData() {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    final baseTextTheme = brightness == Brightness.dark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;
    final textTheme = GoogleFonts.interTextTheme(
      baseTextTheme,
    ).apply(bodyColor: textPrimary, displayColor: textPrimary);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      textTheme: textTheme,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primary,
        onPrimary: onPrimaryColor,
        secondary: accent,
        onSecondary: Colors.white,
        error: Colors.redAccent,
        onError: Colors.white,
        surface: surface,
        onSurface: textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: isDark ? surfaceLight : border.withAlpha(60),
        thumbColor: primary,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        trackHeight: 4,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: borderWidth),
        ),
      ),
    );
  }
}
