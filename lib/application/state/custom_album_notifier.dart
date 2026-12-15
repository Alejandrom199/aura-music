import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/custom_album.dart';
import '../../domain/repositories/custom_album_repository.dart';
import '../providers.dart';
import 'custom_album_state.dart';

class CustomAlbumNotifier extends Notifier<CustomAlbumState> {
  late final CustomAlbumRepository _repository;

  @override
  CustomAlbumState build() {
    _repository = ref.watch(customAlbumRepositoryProvider);
    _loadAlbums();
    return const CustomAlbumState(isLoading: true);
  }

  Future<void> _loadAlbums() async {
    final albums = await _repository.getCustomAlbums();
    final hidden = await _repository.getHiddenDeviceAlbums();
    state = state.copyWith(
      albums: albums,
      hiddenDeviceAlbums: hidden,
      isLoading: false,
    );
  }

  Future<CustomAlbum> createAlbum({
    required String title,
    required String artist,
    String? year,
    String? coverPath,
    List<int> initialSongIds = const [],
  }) async {
    final newAlbum = CustomAlbum(
      id: 'album_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      artist: artist.trim().isNotEmpty ? artist.trim() : 'Varios Artistas',
      year: year?.trim().isNotEmpty == true ? year!.trim() : null,
      coverPath: coverPath,
      songIds: initialSongIds,
      createdAt: DateTime.now(),
    );

    await _repository.saveCustomAlbum(newAlbum);

    final updated = List<CustomAlbum>.from(state.albums)..insert(0, newAlbum);
    state = state.copyWith(albums: updated);

    // Si tiene portada personalizada, vincularla también al sistema general de portadas de álbum
    if (coverPath != null && coverPath.isNotEmpty) {
      await ref
          .read(albumCoverNotifierProvider.notifier)
          .setCoverForAlbum(newAlbum.title, coverPath);
    }

    return newAlbum;
  }

  Future<void> updateAlbum(CustomAlbum album) async {
    await _repository.saveCustomAlbum(album);
    final updated = state.albums
        .map((a) => a.id == album.id ? album : a)
        .toList();
    state = state.copyWith(albums: updated);

    if (album.coverPath != null) {
      await ref
          .read(albumCoverNotifierProvider.notifier)
          .setCoverForAlbum(album.title, album.coverPath);
    }
  }

  Future<void> deleteAlbum(String id) async {
    await _repository.deleteCustomAlbum(id);
    final updated = state.albums.where((a) => a.id != id).toList();
    state = state.copyWith(albums: updated);
  }

  Future<void> hideDeviceAlbum(String albumName) async {
    final normalized = albumName.trim().toLowerCase();
    await _repository.hideDeviceAlbum(normalized);
    final updated = Set<String>.from(state.hiddenDeviceAlbums)..add(normalized);
    state = state.copyWith(hiddenDeviceAlbums: updated);
  }

  Future<void> addSongsToAlbum(String albumId, List<int> newSongIds) async {
    final index = state.albums.indexWhere((a) => a.id == albumId);
    if (index == -1) return;

    final current = state.albums[index];
    final mergedIds = Set<int>.from(current.songIds)..addAll(newSongIds);
    final updatedAlbum = current.copyWith(songIds: mergedIds.toList());

    await updateAlbum(updatedAlbum);
  }

  Future<void> setSongsForAlbum(String albumId, List<int> songIds) async {
    final index = state.albums.indexWhere((a) => a.id == albumId);
    if (index == -1) return;

    final current = state.albums[index];
    final updatedAlbum = current.copyWith(songIds: songIds);

    await updateAlbum(updatedAlbum);
  }

  Future<void> removeSongFromAlbum(String albumId, int songId) async {
    final index = state.albums.indexWhere((a) => a.id == albumId);
    if (index == -1) return;

    final current = state.albums[index];
    final updatedIds = current.songIds.where((id) => id != songId).toList();
    final updatedAlbum = current.copyWith(songIds: updatedIds);

    await updateAlbum(updatedAlbum);
  }

  Future<void> setAlbumCover(String albumId, String? coverPath) async {
    final index = state.albums.indexWhere((a) => a.id == albumId);
    if (index == -1) return;

    final current = state.albums[index];
    final updatedAlbum = current.copyWith(
      coverPath: coverPath,
      clearCover: coverPath == null,
    );

    await updateAlbum(updatedAlbum);
  }

  CustomAlbum? getAlbumById(String id) {
    try {
      return state.albums.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }
}
