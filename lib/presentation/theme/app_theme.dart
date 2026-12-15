import 'package:flutter/material.dart';
import 'comic_theme_tokens.dart';

export 'comic_theme_tokens.dart';

class AppTheme {
  // Tokens base por defecto (Comic Dark con fondo #161617)
  static ComicThemeTokens get defaultTokens => ComicThemeTokens.comicDark;

  static Color get primary => defaultTokens.primary;
  static Color get background => defaultTokens.background;
  static Color get surface => defaultTokens.surface;
  static Color get surfaceLight => defaultTokens.surfaceLight;
  static Color get textPrimary => defaultTokens.textPrimary;
  static Color get textSecondary => defaultTokens.textSecondary;
  static Color get accent => defaultTokens.accent;

  static ThemeData get darkTheme => ComicThemeTokens.comicDark.toThemeData();
  static ThemeData get lightTheme => ComicThemeTokens.comicLight.toThemeData();
  static ThemeData get barcelonaTheme =>
      ComicThemeTokens.barcelona.toThemeData();
}
