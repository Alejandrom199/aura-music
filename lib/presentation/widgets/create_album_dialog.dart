import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../theme/comic_theme_tokens.dart';
import 'juicy_pressable.dart';
import 'playlist_cover_picker_sheet.dart';

class CreateAlbumResult {
  final String title;
  final String artist;
  final String? year;
  final String? coverPath;
  final bool clearCover;

  const CreateAlbumResult({
    required this.title,
    required this.artist,
    this.year,
    this.coverPath,
    this.clearCover = false,
  });
}

class CreateAlbumDialog extends ConsumerStatefulWidget {
  final String? initialTitle;
  final String? initialArtist;
  final String? initialYear;
  final String? initialCoverPath;
  final String dialogTitle;
  final String confirmLabel;

  const CreateAlbumDialog({
    super.key,
    this.initialTitle,
    this.initialArtist,
    this.initialYear,
    this.initialCoverPath,
    this.dialogTitle = 'Nuevo Álbum',
    this.confirmLabel = 'Crear',
  });

  static Future<CreateAlbumResult?> show(
    BuildContext context, {
    String? initialTitle,
    String? initialArtist,
    String? initialYear,
    String? initialCoverPath,
    String dialogTitle = 'Nuevo Álbum',
    String confirmLabel = 'Crear',
  }) {
    return showDialog<CreateAlbumResult>(
      context: context,
      builder: (_) => CreateAlbumDialog(
        initialTitle: initialTitle,
        initialArtist: initialArtist,
        initialYear: initialYear,
        initialCoverPath: initialCoverPath,
        dialogTitle: dialogTitle,
        confirmLabel: confirmLabel,
      ),
    );
  }

  @override
  ConsumerState<CreateAlbumDialog> createState() => _CreateAlbumDialogState();
}

class _CreateAlbumDialogState extends ConsumerState<CreateAlbumDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _yearController;
  String? _coverPath;
  bool _clearCover = false;
  bool _canSubmit = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _artistController = TextEditingController(text: widget.initialArtist);
    _yearController = TextEditingController(text: widget.initialYear);
    _coverPath = widget.initialCoverPath;
    _canSubmit = _titleController.text.trim().isNotEmpty;
    _titleController.addListener(() {
      final can = _titleController.text.trim().isNotEmpty;
      if (can != _canSubmit) {
        setState(() => _canSubmit = can);
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Widget _buildCoverPreview(ComicThemeTokens tokens) {
    Widget imageContent;
    if (_coverPath != null && _coverPath!.isNotEmpty) {
      if (_coverPath!.startsWith('assets/')) {
        imageContent = Image.asset(_coverPath!, fit: BoxFit.contain);
      } else {
        imageContent = Image.file(
          File(_coverPath!),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              Icon(Icons.album_rounded, color: tokens.textSecondary, size: 44),
        );
      }
    } else {
      imageContent = Icon(
        Icons.album_rounded,
        color: tokens.textSecondary.withAlpha(160),
        size: 48,
      );
    }

    return JuicyPressable(
      onTap: () async {
        final newCover = await PlaylistCoverPickerSheet.show(
          context,
          currentCoverPath: _coverPath,
          tokens: tokens,
        );
        if (newCover != null) {
          setState(() {
            if (newCover == '__CLEAR__') {
              _coverPath = null;
              _clearCover = true;
            } else {
              _coverPath = newCover;
              _clearCover = false;
            }
          });
        }
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: tokens.surfaceLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tokens.border, width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: tokens.comicShadow,
                  offset: const Offset(3, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: imageContent,
            ),
          ),
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: tokens.surface,
                shape: BoxShape.circle,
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
                Icons.camera_alt_rounded,
                size: 14,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.border, width: 3.0),
          boxShadow: [
            BoxShadow(
              color: tokens.comicShadow,
              offset: const Offset(6, 6),
              blurRadius: 0,
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.dialogTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 16),
              Center(child: _buildCoverPreview(tokens)),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Toca la imagen para elegir portada',
                  style: TextStyle(
                    color: tokens.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Campo Título
              TextField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  labelText: 'Nombre del Álbum *',
                  labelStyle: TextStyle(color: tokens.textSecondary),
                  filled: true,
                  fillColor: tokens.surfaceLight,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: tokens.border, width: 2.0),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: tokens.primary, width: 2.5),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Campo Artista
              TextField(
                controller: _artistController,
                textCapitalization: TextCapitalization.words,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: 'Artista del Álbum',
                  hintText: 'Ej: Bad Bunny, Varios Artistas...',
                  hintStyle: TextStyle(
                    color: tokens.textSecondary.withAlpha(140),
                  ),
                  labelStyle: TextStyle(color: tokens.textSecondary),
                  filled: true,
                  fillColor: tokens.surfaceLight,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: tokens.border, width: 2.0),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: tokens.primary, width: 2.5),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Campo Año
              TextField(
                controller: _yearController,
                keyboardType: TextInputType.number,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: 'Año (Opcional)',
                  hintText: 'Ej: 2024',
                  hintStyle: TextStyle(
                    color: tokens.textSecondary.withAlpha(140),
                  ),
                  labelStyle: TextStyle(color: tokens.textSecondary),
                  filled: true,
                  fillColor: tokens.surfaceLight,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: tokens.border, width: 2.0),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: tokens.primary, width: 2.5),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              // Botones Cancelar y Guardar
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tokens.textPrimary,
                        side: BorderSide(color: tokens.border, width: 2.0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Cancelar',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _canSubmit
                            ? tokens.primary
                            : tokens.surfaceLight,
                        foregroundColor: tokens.primaryButtonForeground,
                        disabledForegroundColor: tokens.textSecondary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: tokens.border, width: 2.0),
                        ),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _canSubmit
                          ? () {
                              final title = _titleController.text.trim();
                              final artist =
                                  _artistController.text.trim().isNotEmpty
                                  ? _artistController.text.trim()
                                  : 'Varios Artistas';
                              final year =
                                  _yearController.text.trim().isNotEmpty
                                  ? _yearController.text.trim()
                                  : null;

                              Navigator.of(context).pop(
                                CreateAlbumResult(
                                  title: title,
                                  artist: artist,
                                  year: year,
                                  coverPath: _coverPath,
                                  clearCover: _clearCover,
                                ),
                              );
                            }
                          : null,
                      child: Text(
                        widget.confirmLabel,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
