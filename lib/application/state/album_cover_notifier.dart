import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/album_cover_local_datasource.dart';
import '../providers.dart';

class AlbumCoverNotifier extends Notifier<Map<String, String>> {
  late final AlbumCoverLocalDataSource _dataSource;

  @override
  Map<String, String> build() {
    _dataSource = ref.watch(albumCoverLocalDataSourceProvider);
    _loadCovers();
    return {};
  }

  Future<void> _loadCovers() async {
    final covers = await _dataSource.getAllCovers();
    state = covers;
  }

  String? getCoverForAlbum(String? albumName) {
    if (albumName == null) return null;
    final clean = albumName.trim().toLowerCase();
    return state[clean];
  }

  Future<void> setCoverForAlbum(String albumName, String? path) async {
    final clean = albumName.trim().toLowerCase();
    if (clean.isEmpty) return;

    await _dataSource.setCoverPath(albumName, path);

    final updated = Map<String, String>.from(state);
    if (path == null || path.isEmpty) {
      updated.remove(clean);
    } else {
      updated[clean] = path;
    }
    state = updated;
  }
}
