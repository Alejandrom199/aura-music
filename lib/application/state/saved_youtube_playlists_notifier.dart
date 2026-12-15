import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/youtube_playlist.dart';

/// Playlists de YouTube que el usuario guardó para escuchar luego.
/// Se guardan en el teléfono (solo los datos, no las canciones: al abrirla
/// se piden a YouTube, así siempre está al día). La más reciente va primero.
class SavedYoutubePlaylistsNotifier extends Notifier<List<YoutubePlaylist>> {
  static const String prefsKey = 'saved_youtube_playlists';

  @override
  List<YoutubePlaylist> build() {
    _load();
    return const [];
  }

  bool isSaved(String playlistId) => state.any((p) => p.id == playlistId);

  /// Guarda o quita [playlist]. Devuelve true si quedó guardada.
  Future<bool> toggle(YoutubePlaylist playlist) async {
    final saved = isSaved(playlist.id);
    state = saved
        ? state.where((p) => p.id != playlist.id).toList()
        : [playlist, ...state];
    await _persist();
    return !saved;
  }

  /// Actualiza los datos de una playlist guardada (p. ej. su portada
  /// original). No hace nada si no está guardada o no cambió.
  Future<void> refresh(YoutubePlaylist latest) async {
    final index = state.indexWhere((p) => p.id == latest.id);
    if (index < 0) return;
    final current = state[index];
    final updated = YoutubePlaylist(
      id: current.id,
      title: latest.title.isEmpty ? current.title : latest.title,
      // Se conserva la cantidad que realmente se puede escuchar.
      videoCount: current.videoCount,
      thumbnailUrl: latest.thumbnailUrl ?? current.thumbnailUrl,
    );
    if (updated == current) return;
    state = [...state]..[index] = updated;
    await _persist();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || !ref.mounted) return;
      state = (jsonDecode(raw) as List)
          .cast<Map<String, dynamic>>()
          .map(_fromJson)
          .toList();
    } catch (error) {
      // Datos dañados: se empieza de cero en vez de romper la biblioteca.
      debugPrint(
        '[YouTube] No se pudieron leer las playlists guardadas: $error',
      );
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, jsonEncode(state.map(_toJson).toList()));
  }

  static Map<String, dynamic> _toJson(YoutubePlaylist p) => {
    'id': p.id,
    'title': p.title,
    'videoCount': p.videoCount,
    'thumbnailUrl': p.thumbnailUrl,
  };

  static YoutubePlaylist _fromJson(Map<String, dynamic> json) =>
      YoutubePlaylist(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Playlist',
        videoCount: json['videoCount'] as int? ?? 0,
        thumbnailUrl: json['thumbnailUrl'] as String?,
      );
}
