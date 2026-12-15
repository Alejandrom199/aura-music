import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import 'cached_artwork_widget.dart';
import 'juicy_pressable.dart';

class SongDetailsDialog extends ConsumerStatefulWidget {
  final Song song;

  const SongDetailsDialog({super.key, required this.song});

  static Future<bool?> show(BuildContext context, Song song) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => SongDetailsDialog(song: song),
    );
  }

  @override
  ConsumerState<SongDetailsDialog> createState() => _SongDetailsDialogState();
}

class _SongDetailsDialogState extends ConsumerState<SongDetailsDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.song.title);
    _artistController = TextEditingController(text: widget.song.artist);
    _albumController = TextEditingController(
      text:
          (widget.song.album == '<unknown>' ||
              widget.song.album == 'Álbum desconocido')
          ? ''
          : widget.song.album,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    super.dispose();
  }

  String _getFileFormat() {
    final path = widget.song.data ?? widget.song.uri;
    final dotIndex = path.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex < path.length - 1) {
      final ext = path.substring(dotIndex + 1).toUpperCase();
      if (ext.length <= 5 && !ext.contains('/')) {
        return ext;
      }
    }
    return 'AUDIO';
  }

  String _getFileSize() {
    final bytes = widget.song.sizeBytes;
    if (bytes == null || bytes <= 0) return 'No disponible';
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  Future<void> _saveMetadata() async {
    final newTitle = _titleController.text.trim();
    final newArtist = _artistController.text.trim();
    final newAlbum = _albumController.text.trim();

    if (newTitle.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El título de la canción no puede estar vacío'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await ref
          .read(libraryNotifierProvider.notifier)
          .updateSongMetadata(
            songId: widget.song.id,
            title: newTitle,
            artist: newArtist.isEmpty ? 'Artista desconocido' : newArtist,
            album: newAlbum.isEmpty ? 'Álbum desconocido' : newAlbum,
          );

      if (mounted) {
        final tokens = ref.read(themeTokensProvider);
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Metadatos actualizados. Se agrupará en "${newAlbum.isEmpty ? 'Álbum desconocido' : newAlbum}"',
            ),
            backgroundColor: tokens.border,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al guardar: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ref.watch(themeTokensProvider);
    final media = MediaQuery.of(context);
    final format = _getFileFormat();
    final sizeStr = _getFileSize();
    final durationStr = DurationFormatter.format(widget.song.duration);
    final filePath = widget.song.data ?? widget.song.uri;
    final isLandscape = media.orientation == Orientation.landscape;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 24 : 18,
        vertical: isLandscape ? 12 : 24,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: media.size.height * (isLandscape ? 0.94 : 0.88),
          maxWidth: isLandscape ? 680 : 440,
        ),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.border, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: tokens.comicShadow,
              offset: const Offset(4, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: tokens.isDark ? tokens.surfaceLight : tokens.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                border: Border(
                  bottom: BorderSide(color: tokens.border, width: 2.0),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tokens.primary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: tokens.border, width: 1.8),
                    ),
                    child: Icon(
                      Icons.edit_note_rounded,
                      color: tokens.primaryButtonForeground,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Detalles de Canción',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: tokens.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: tokens.textSecondary,
                      size: 24,
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),

            // Contenido desplazable
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: _buildDialogBody(
                  isLandscape: isLandscape,
                  tokens: tokens,
                  format: format,
                  durationStr: durationStr,
                  sizeStr: sizeStr,
                  filePath: filePath,
                ),
              ),
            ),

            // Botones de acción
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: tokens.isDark ? tokens.surfaceLight : tokens.background,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(18),
                ),
                border: Border(
                  top: BorderSide(color: tokens.border, width: 2.0),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: JuicyPressable(
                      onTap: () => Navigator.of(context).pop(false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: tokens.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: tokens.border, width: 1.8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Cancelar',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: tokens.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: JuicyPressable(
                      onTap: _isSaving ? null : _saveMetadata,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: tokens.primary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: tokens.border, width: 2.0),
                          boxShadow: [
                            BoxShadow(
                              color: tokens.comicShadow,
                              offset: const Offset(2, 2),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: _isSaving
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: tokens.primaryButtonForeground,
                                ),
                              )
                            : Text(
                                'Guardar',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: tokens.primaryButtonForeground,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogBody({
    required bool isLandscape,
    required ComicThemeTokens tokens,
    required String format,
    required String durationStr,
    required String sizeStr,
    required String filePath,
  }) {
    if (!isLandscape) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTrackInfo(tokens),
          const SizedBox(height: 16),
          _buildTechInfo(format, durationStr, sizeStr, filePath, tokens),
          const SizedBox(height: 16),
          _buildEditSectionHeader(tokens),
          const SizedBox(height: 10),
          _buildEditFields(tokens),
          const SizedBox(height: 12),
          _buildGroupingBanner(tokens),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Columna Izquierda: Portada, Info Técnica y Banner
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTrackInfo(tokens),
              const SizedBox(height: 12),
              _buildTechInfo(format, durationStr, sizeStr, filePath, tokens),
              const SizedBox(height: 12),
              _buildGroupingBanner(tokens),
            ],
          ),
        ),
        const SizedBox(width: 18),
        // Columna Derecha: Campos de edición de metadatos
        Expanded(
          flex: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildEditSectionHeader(tokens),
              const SizedBox(height: 10),
              _buildEditFields(tokens),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrackInfo(ComicThemeTokens tokens) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.border, width: 1.8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedArtworkWidget(
              id: widget.song.id,
              remoteUrl: widget.song.artworkUrl,
              width: 56,
              height: 56,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTechInfo(
    String format,
    String durationStr,
    String sizeStr,
    String filePath,
    ComicThemeTokens tokens,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: tokens.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'INFORMACIÓN TÉCNICA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: tokens.textSecondary,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildTechBadge('FORMATO', format, tokens),
              const SizedBox(width: 8),
              _buildTechBadge('DURACIÓN', durationStr, tokens),
              const SizedBox(width: 8),
              _buildTechBadge('TAMAÑO', sizeStr, tokens),
            ],
          ),
          if (filePath.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'UBICACIÓN',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: tokens.textSecondary.withAlpha(180),
              ),
            ),
            const SizedBox(height: 2),
            SelectableText(
              filePath,
              style: TextStyle(
                fontSize: 11,
                color: tokens.textPrimary,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEditSectionHeader(ComicThemeTokens tokens) {
    return Row(
      children: [
        Icon(Icons.tune_rounded, size: 16, color: tokens.primary),
        const SizedBox(width: 6),
        Text(
          'EDITAR METADATOS',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: tokens.isDark ? tokens.primary : tokens.textPrimary,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  Widget _buildEditFields(ComicThemeTokens tokens) {
    return Column(
      children: [
        _buildTextField(
          controller: _titleController,
          label: 'TÍTULO',
          hint: 'Nombre de la canción',
          icon: Icons.music_note_rounded,
          tokens: tokens,
        ),
        const SizedBox(height: 10),
        _buildTextField(
          controller: _artistController,
          label: 'ARTISTA',
          hint: 'Nombre del artista o banda',
          icon: Icons.person_rounded,
          tokens: tokens,
        ),
        const SizedBox(height: 10),
        _buildTextField(
          controller: _albumController,
          label: 'ÁLBUM',
          hint: 'Nombre del álbum',
          icon: Icons.album_rounded,
          tokens: tokens,
        ),
      ],
    );
  }

  Widget _buildGroupingBanner(ComicThemeTokens tokens) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.isDark
            ? tokens.primary.withAlpha(20)
            : tokens.surfaceLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.border.withAlpha(80), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.album_rounded,
            size: 18,
            color: tokens.isDark ? tokens.primary : tokens.textPrimary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Al cambiar el álbum, esta canción se agrupará sola automáticamente con las demás de ese álbum en la pestaña de Álbumes.',
              style: TextStyle(
                fontSize: 11,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: tokens.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTechBadge(String label, String value, ComicThemeTokens tokens) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: tokens.border, width: 1.0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: tokens.textSecondary.withAlpha(180),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required ComicThemeTokens tokens,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: tokens.textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: tokens.surfaceLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.border, width: 1.6),
          ),
          child: TextField(
            controller: controller,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, size: 20, color: tokens.textSecondary),
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 13,
                color: tokens.textSecondary.withAlpha(140),
                fontWeight: FontWeight.normal,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
