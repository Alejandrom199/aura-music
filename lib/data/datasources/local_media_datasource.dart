import 'package:on_audio_query/on_audio_query.dart';
import '../../core/errors/failures.dart';
import '../models/song_model.dart';

abstract class LocalMediaDataSource {
  Future<List<LocalSongModel>> queryDeviceSongs();
  Future<bool> checkPermission();
  Future<bool> requestPermission();
}

class LocalMediaDataSourceImpl implements LocalMediaDataSource {
  final OnAudioQuery _audioQuery;

  LocalMediaDataSourceImpl({OnAudioQuery? audioQuery})
    : _audioQuery = audioQuery ?? OnAudioQuery();

  @override
  Future<bool> checkPermission() async {
    try {
      return await _audioQuery.permissionsStatus();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _audioQuery.permissionsRequest();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<LocalSongModel>> queryDeviceSongs() async {
    try {
      final rawSongs = await _audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      // Filtrar elementos sin URI ni ruta válida y canciones con duración mayor a 5 segundos (evita tonos de llamada)
      return rawSongs
          .where(
            (s) =>
                (s.uri != null || s.data.isNotEmpty) &&
                (s.duration ?? 0) > 5000,
          )
          .map((raw) => LocalSongModel.fromAudioQuery(raw))
          .toList();
    } catch (e) {
      throw const MediaScanFailure();
    }
  }
}
