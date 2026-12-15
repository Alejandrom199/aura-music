import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../theme/comic_theme_tokens.dart';
import 'juicy_pressable.dart';
import 'playlist_cover_picker_sheet.dart';

class CreatePlaylistResult {
  final String name;
  final String? coverPath;
  final bool clearCover;

  const CreatePlaylistResult({
    required this.name,
    this.coverPath,
    this.clearCover = false,
  });
}

class CreatePlaylistDialog extends ConsumerStatefulWidget {
  final String? initialName;
  final String? initialCoverPath;
  final String title;
  final String confirmLabel;

  const CreatePlaylistDialog({
    super.key,
    this.initialName,
    this.initialCoverPath,
    this.title = 'Nueva lista de reproducción',
    this.confirmLabel = 'Crear',
  });

  static Future<CreatePlaylistResult?> show(
    BuildContext context, {
    String? initialName,
    String? initialCoverPath,
    String title = 'Nueva lista de reproducción',
    String confirmLabel = 'Crear',
  }) {
    return showDialog<CreatePlaylistResult>(
      context: context,
      builder: (_) => CreatePlaylistDialog(
        initialName: initialName,
        initialCoverPath: initialCoverPath,
        title: title,
        confirmLabel: confirmLabel,
      ),
    );
  }

  @override
  ConsumerState<CreatePlaylistDialog> createState() =>
      _CreatePlaylistDialogState();
}

class _CreatePlaylistDialogState extends ConsumerState<CreatePlaylistDialog> {
  late final TextEditingController _controller;
  String? _coverPath;
  bool _clearCover = false;
  bool _canSubmit = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _coverPath = widget.initialCoverPath;
    _canSubmit = _controller.text.trim().isNotEmpty;
    _controller.addListener(() {
      final can = _controller.text.trim().isNotEmpty;
      if (can != _canSubmit) {
        setState(() => _canSubmit = can);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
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
          errorBuilder: (context, error, stackTrace) => Icon(
            Icons.music_note_rounded,
            color: tokens.textSecondary,
            size: 40,
          ),
        );
      }
    } else {
      imageContent = Image.asset(
        tokens.isBarcelona
            ? 'assets/images/barcelona_header_logo.png'
            : 'assets/images/aura_header_logo.png',
        fit: BoxFit.contain,
      );
    }

    return JuicyPressable(
      onTap: () async {
        final selected = await PlaylistCoverPickerSheet.show(
          context,
          currentCoverPath: _coverPath,
          tokens: tokens,
        );
        if (selected != null) {
          setState(() {
            if (selected == '__CLEAR__') {
              _coverPath = null;
              _clearCover = true;
            } else {
              _coverPath = selected;
              _clearCover = false;
            }
          });
        }
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: tokens.comicDecoration(
              color: tokens.surfaceLight,
              borderColor: tokens.border,
              borderRadius: BorderRadius.circular(18),
              customBorderWidth: 2.0,
              customShadowOffset: const Offset(3, 3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: imageContent,
            ),
          ),
          Positioned(
            bottom: 2,
            right: 2,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: tokens.primary,
                shape: BoxShape.circle,
                border: Border.all(color: tokens.border, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: tokens.comicShadow,
                    offset: const Offset(1, 1),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Icon(
                Icons.camera_alt_rounded,
                size: 13,
                color: tokens.primaryButtonForeground,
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

    return AlertDialog(
      backgroundColor: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: tokens.border, width: tokens.borderWidth),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          color: tokens.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ilustración / portada de la lista de reproducción interactiva
            Center(child: _buildCoverPreview(tokens)),
            const SizedBox(height: 8),
            Text(
              'Toca para cambiar la portada',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              style: TextStyle(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'Nombre de la lista',
                hintStyle: TextStyle(color: tokens.textSecondary),
                filled: true,
                fillColor: tokens.surfaceLight,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: tokens.border, width: 1.5),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: tokens.border, width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: tokens.primary, width: 2.0),
                ),
              ),
              onSubmitted: (val) {
                if (val.trim().isNotEmpty) {
                  Navigator.of(context).pop(
                    CreatePlaylistResult(
                      name: val.trim(),
                      coverPath: _coverPath,
                      clearCover: _clearCover,
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: TextStyle(
              color: tokens.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: _canSubmit
                ? [
                    BoxShadow(
                      color: tokens.comicShadow,
                      offset: const Offset(2, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: ElevatedButton.icon(
            icon: Icon(
              widget.confirmLabel == 'Guardar'
                  ? Icons.check_rounded
                  : Icons.playlist_add_check_rounded,
              size: 18,
              color: _canSubmit
                  ? tokens.primaryButtonForeground
                  : tokens.textSecondary,
            ),
            label: Text(
              widget.confirmLabel,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: _canSubmit
                    ? tokens.primaryButtonForeground
                    : tokens.textSecondary,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _canSubmit
                  ? tokens.primary
                  : tokens.surfaceLight,
              disabledBackgroundColor: tokens.surfaceLight,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: tokens.border, width: 1.8),
              ),
              elevation: 0,
            ),
            onPressed: _canSubmit
                ? () => Navigator.of(context).pop(
                    CreatePlaylistResult(
                      name: _controller.text.trim(),
                      coverPath: _coverPath,
                      clearCover: _clearCover,
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
