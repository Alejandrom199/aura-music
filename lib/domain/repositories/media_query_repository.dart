import '../entities/song.dart';

abstract class MediaQueryRepository {
  Future<List<Song>> fetchLocalSongs();
  Future<bool> checkPermission();
  Future<bool> requestPermission();
}
