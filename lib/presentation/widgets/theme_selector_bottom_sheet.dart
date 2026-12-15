import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../theme/comic_theme_tokens.dart';
import 'comic_box.dart';

class ThemeSelectorBottomSheet extends ConsumerWidget {
  const ThemeSelectorBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const ThemeSelectorBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeNotifierProvider);
    final themeNotifier = ref.read(themeNotifierProvider.notifier);
    final currentMode = themeState.mode;
    final tokens = themeState.tokens;

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: tokens.border, width: tokens.borderWidth),
        boxShadow: [
          BoxShadow(
            color: tokens.comicShadow,
            offset: const Offset(0, -3),
            blurRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra superior de agarre
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: tokens.textSecondary.withAlpha(80),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Cabecera del modal
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: tokens.mode == AppThemeMode.comicDark
                          ? tokens.primary.withAlpha(40)
                          : (tokens.mode == AppThemeMode.barcelona
                                ? const Color(0xFFFFDD00)
                                : tokens.surfaceLight),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.border, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: tokens.comicShadow,
                          offset: const Offset(1.5, 1.5),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.palette_outlined,
                      color: tokens.mode == AppThemeMode.comicDark
                          ? tokens.primary
                          : (tokens.mode == AppThemeMode.barcelona
                                ? const Color(0xFF121214)
                                : tokens.textPrimary),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Apariencia',
                      style: TextStyle(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: tokens.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Opción 0: De acuerdo al sistema (Predeterminada)
              _buildThemeOption(
                tokens: tokens,
                mode: AppThemeMode.system,
                isSelected: currentMode == AppThemeMode.system,
                title: 'De acuerdo al sistema',
                accentColor: tokens.primary,
                previewBg: tokens.surfaceLight,
                previewBorder: tokens.border,
                icon: Icons.brightness_auto_rounded,
                onTap: () => themeNotifier.setTheme(AppThemeMode.system),
              ),
              const SizedBox(height: 12),

              // Opción 1: Modo Oscuro
              _buildThemeOption(
                tokens: tokens,
                mode: AppThemeMode.comicDark,
                isSelected: currentMode == AppThemeMode.comicDark,
                title: 'Modo Oscuro',
                accentColor: ComicThemeTokens.comicDark.primary,
                previewBg: const Color(0xFF161617),
                previewBorder: const Color(0xFF000000),
                icon: Icons.dark_mode_outlined,
                onTap: () => themeNotifier.setTheme(AppThemeMode.comicDark),
              ),
              const SizedBox(height: 12),

              // Opción 2: Modo Claro
              _buildThemeOption(
                tokens: tokens,
                mode: AppThemeMode.comicLight,
                isSelected: currentMode == AppThemeMode.comicLight,
                title: 'Modo Claro',
                accentColor: const Color(0xFF18181B),
                previewBg: const Color(0xFFFFFFFF),
                previewBorder: const Color(0xFF18181B),
                icon: Icons.light_mode_outlined,
                onTap: () => themeNotifier.setTheme(AppThemeMode.comicLight),
              ),
              const SizedBox(height: 12),

              // Opción 3: Modo Barcelona SC
              _buildThemeOption(
                tokens: tokens,
                mode: AppThemeMode.barcelona,
                isSelected: currentMode == AppThemeMode.barcelona,
                title: 'Modo Barcelona SC',
                accentColor: const Color(0xFFD32F2F),
                previewBg: const Color(0xFFFFDD00),
                previewBorder: const Color(0xFF121214),
                imageAsset: 'assets/images/barcelona-comic.png',
                onTap: () => themeNotifier.setTheme(AppThemeMode.barcelona),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeOption({
    required ComicThemeTokens tokens,
    required AppThemeMode mode,
    required bool isSelected,
    required String title,
    required Color accentColor,
    required Color previewBg,
    required Color previewBorder,
    IconData? icon,
    String? imageAsset,
    required VoidCallback onTap,
  }) {
    return ComicBox(
      backgroundColor: isSelected ? tokens.surfaceLight : tokens.surface,
      borderColor: isSelected ? tokens.primary : tokens.border,
      borderWidth: isSelected ? 2.2 : tokens.borderWidth,
      shadowColor: isSelected
          ? (mode == AppThemeMode.barcelona
                ? const Color(0xFFD32F2F)
                : tokens.primary.withAlpha(120))
          : tokens.comicShadow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          // Previsualizador visual o Escudo
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: previewBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: previewBorder, width: 2),
              boxShadow: [
                BoxShadow(
                  color: isSelected && mode == AppThemeMode.barcelona
                      ? const Color(0xFFD32F2F)
                      : (isSelected
                            ? accentColor.withAlpha(100)
                            : Colors.black26),
                  offset: const Offset(2, 2),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Center(
              child: imageAsset != null
                  ? Image.asset(
                      imageAsset,
                      width: 30,
                      height: 30,
                      fit: BoxFit.contain,
                    )
                  : Icon(
                      icon ?? Icons.brush_rounded,
                      color: mode == AppThemeMode.comicLight
                          ? const Color(0xFF18181B)
                          : accentColor,
                      size: 24,
                    ),
            ),
          ),
          const SizedBox(width: 16),

          // Título del Modo
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: tokens.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ),

          // Checkbox circular de selección
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? tokens.primary : Colors.transparent,
              border: Border.all(
                color: isSelected ? tokens.primary : tokens.border,
                width: 2,
              ),
            ),
            child: isSelected
                ? Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: mode == AppThemeMode.comicDark
                        ? Colors.black
                        : Colors.white,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
