import '../../core/permissions/permission_service.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/media_query_repository.dart';
import '../datasources/local_media_datasource.dart';

class MediaQueryRepositoryImpl implements MediaQueryRepository {
  final LocalMediaDataSource _dataSource;
  final IPermissionService _permissionService;

  MediaQueryRepositoryImpl({
    LocalMediaDataSource? dataSource,
    IPermissionService? permissionService,
  }) : _dataSource = dataSource ?? LocalMediaDataSourceImpl(),
       _permissionService = permissionService ?? PermissionService();

  @override
  Future<bool> checkPermission() async {
    return await _permissionService.hasAudioPermission();
  }

  @override
  Future<bool> requestPermission() async {
    return await _permissionService.requestAudioPermission();
  }

  @override
  Future<List<Song>> fetchLocalSongs() async {
    final hasPermission = await checkPermission();
    if (!hasPermission) {
      final granted = await requestPermission();
      if (!granted) {
        return [];
      }
    }

    return await _dataSource.queryDeviceSongs();
  }
}
