import '../../domain/entities/custom_album.dart';
import '../../domain/repositories/custom_album_repository.dart';
import '../datasources/custom_album_local_datasource.dart';

class CustomAlbumRepositoryImpl implements CustomAlbumRepository {
  final CustomAlbumLocalDataSource _localDataSource;

  CustomAlbumRepositoryImpl(this._localDataSource);

  @override
  Future<List<CustomAlbum>> getCustomAlbums() {
    return _localDataSource.getCustomAlbums();
  }

  @override
  Future<void> saveCustomAlbum(CustomAlbum album) async {
    final list = await _localDataSource.getCustomAlbums();
    final index = list.indexWhere((a) => a.id == album.id);
    if (index >= 0) {
      list[index] = album;
    } else {
      list.insert(0, album);
    }
    await _localDataSource.saveCustomAlbums(list);
  }

  @override
  Future<void> deleteCustomAlbum(String id) async {
    final list = await _localDataSource.getCustomAlbums();
    list.removeWhere((a) => a.id == id);
    await _localDataSource.saveCustomAlbums(list);
  }

  @override
  Future<Set<String>> getHiddenDeviceAlbums() {
    return _localDataSource.getHiddenDeviceAlbums();
  }

  @override
  Future<void> hideDeviceAlbum(String albumName) async {
    final set = await _localDataSource.getHiddenDeviceAlbums();
    set.add(albumName.trim().toLowerCase());
    await _localDataSource.saveHiddenDeviceAlbums(set);
  }

  @override
  Future<void> unhideDeviceAlbum(String albumName) async {
    final set = await _localDataSource.getHiddenDeviceAlbums();
    set.remove(albumName.trim().toLowerCase());
    await _localDataSource.saveHiddenDeviceAlbums(set);
  }
}
