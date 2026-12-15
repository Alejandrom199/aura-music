import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/comic_theme_tokens.dart';
import 'juicy_pressable.dart';

class PlaylistCoverPickerSheet extends StatelessWidget {
  final String? currentCoverPath;
  final ComicThemeTokens tokens;

  const PlaylistCoverPickerSheet({
    super.key,
    this.currentCoverPath,
    required this.tokens,
  });

  static Future<String?> show(
    BuildContext context, {
    String? currentCoverPath,
    required ComicThemeTokens tokens,
  }) {
    return showModalBottomSheet<String?>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => PlaylistCoverPickerSheet(
        currentCoverPath: currentCoverPath,
        tokens: tokens,
      ),
    );
  }

  Future<void> _pickFromGallery(BuildContext context) async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image != null && context.mounted) {
        Navigator.of(context).pop(image.path);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo abrir la galería: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _pickFromCamera(BuildContext context) async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image != null && context.mounted) {
        Navigator.of(context).pop(image.path);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo abrir la cámara: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra de agarre
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: tokens.textSecondary.withAlpha(100),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Cabecera
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Portada de la playlist',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: tokens.textPrimary,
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
              const SizedBox(height: 12),

              // Opciones de Cámara y Galería
              Row(
                children: [
                  Expanded(
                    child: JuicyPressable(
                      onTap: () => _pickFromGallery(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: tokens.comicDecoration(
                          color: tokens.surfaceLight,
                          borderRadius: BorderRadius.circular(14),
                          customBorderWidth: 1.5,
                          customShadowOffset: const Offset(2, 2),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.photo_library_rounded,
                              color: tokens.primary,
                              size: 28,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Galería',
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: JuicyPressable(
                      onTap: () => _pickFromCamera(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: tokens.comicDecoration(
                          color: tokens.surfaceLight,
                          borderRadius: BorderRadius.circular(14),
                          customBorderWidth: 1.5,
                          customShadowOffset: const Offset(2, 2),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.camera_alt_rounded,
                              color: tokens.primary,
                              size: 28,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Cámara',
                              style: TextStyle(
                                color: tokens.textPrimary,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (currentCoverPath != null && currentCoverPath!.isNotEmpty) ...[
                const SizedBox(height: 16),
                TextButton.icon(
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  label: const Text(
                    'Restaurar portada predeterminada',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop('__CLEAR__'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
