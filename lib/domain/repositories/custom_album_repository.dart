import '../entities/custom_album.dart';

abstract class CustomAlbumRepository {
  Future<List<CustomAlbum>> getCustomAlbums();
  Future<void> saveCustomAlbum(CustomAlbum album);
  Future<void> deleteCustomAlbum(String id);

  Future<Set<String>> getHiddenDeviceAlbums();
  Future<void> hideDeviceAlbum(String albumName);
  Future<void> unhideDeviceAlbum(String albumName);
}
