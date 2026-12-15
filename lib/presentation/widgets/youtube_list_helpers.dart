import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../domain/entities/song.dart';
import '../theme/comic_theme_tokens.dart';
import 'mini_player.dart';

/// Agrega [song] a la cola de la party y avisa con un SnackBar.
Future<void> addSongToParty(
  BuildContext context,
  WidgetRef ref,
  Song song,
) async {
  final notifier = ref.read(partySessionNotifierProvider.notifier);
  final added = await notifier.addToQueue(song);
  if (!context.mounted) return;
  final message = added
      ? 'Agregada a la party: ${song.title}'
      : (ref.read(partySessionNotifierProvider).errorMessage ??
            'No se pudo agregar a la party.');
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Aviso de que, en party, tocar una canción la agrega a la cola.
class PartyAddBanner extends StatelessWidget {
  final ComicThemeTokens tokens;

  const PartyAddBanner({super.key, required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: tokens.comicDecoration(
        color: tokens.surfaceLight,
        borderRadius: BorderRadius.circular(12),
        customBorderWidth: 1.5,
        customShadowOffset: const Offset(1.5, 1.5),
      ),
      child: Row(
        children: [
          Icon(Icons.groups_rounded, color: tokens.textPrimary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Estás en una party: toca una canción para agregarla a la cola',
              style: TextStyle(color: tokens.textPrimary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mini reproductor fijo abajo, con el fondo desenfocado de la app.
class FloatingMiniPlayer extends StatelessWidget {
  final ComicThemeTokens tokens;

  const FloatingMiniPlayer({super.key, required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: tokens.background.withAlpha(tokens.isDark ? 180 : 215),
              border: Border(
                top: BorderSide(
                  color: tokens.border.withAlpha(tokens.isDark ? 50 : 35),
                  width: 1,
                ),
              ),
            ),
            child: const SafeArea(top: false, child: MiniPlayer()),
          ),
        ),
      ),
    );
  }
}
