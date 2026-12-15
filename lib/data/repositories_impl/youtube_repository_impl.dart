import '../../domain/entities/song.dart';
import '../../domain/entities/youtube_channel.dart';
import '../../domain/entities/youtube_playlist.dart';
import '../../domain/repositories/youtube_repository.dart';
import '../datasources/youtube_remote_datasource.dart';

class YoutubeRepositoryImpl implements YoutubeRepository {
  final YoutubeRemoteDataSource _remoteDataSource;

  YoutubeRepositoryImpl(this._remoteDataSource);

  @override
  Future<List<Song>> search(String query) => _remoteDataSource.search(query);

  @override
  Future<List<Song>> searchMore() => _remoteDataSource.searchMore();

  @override
  Future<List<YoutubePlaylist>> searchPlaylists(String query) =>
      _remoteDataSource.searchPlaylists(query);

  @override
  Future<YoutubePlaylist> playlist(String playlistId) =>
      _remoteDataSource.playlist(playlistId);

  @override
  Future<List<Song>> playlistSongs(String playlistId, {int limit = 100}) =>
      _remoteDataSource.playlistSongs(playlistId, limit: limit);

  @override
  Future<List<YoutubeChannel>> searchChannels(String query) =>
      _remoteDataSource.searchChannels(query);

  @override
  Future<YoutubeChannel> channel(String channelId) =>
      _remoteDataSource.channel(channelId);

  @override
  Future<List<Song>> channelSongs(String channelId) =>
      _remoteDataSource.channelSongs(channelId);

  @override
  Future<List<Song>> channelSongsMore() => _remoteDataSource.channelSongsMore();

  @override
  Future<List<Song>> related(String videoId) =>
      _remoteDataSource.related(videoId);
}
