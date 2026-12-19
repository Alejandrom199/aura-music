import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/permissions/permission_service.dart';
import '../core/services/media_notification_service.dart';
import '../data/datasources/playlist_local_datasource.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../data/datasources/youtube_video_player.dart';
import '../data/datasources/youtube_remote_datasource.dart';
import '../data/repositories_impl/youtube_repository_impl.dart';
import '../data/repositories_impl/party_repository_impl.dart';
import '../domain/repositories/party_repository.dart';
import '../domain/repositories/youtube_repository.dart';
import 'state/app_update_download_notifier.dart';
import 'state/party_session_notifier.dart';
import 'state/party_sync_controller.dart';
import 'state/party_session_state.dart';
import 'state/youtube_data_saver_notifier.dart';
import 'state/saved_youtube_playlists_notifier.dart';
import '../domain/entities/youtube_playlist.dart';
import '../core/config/env.dart';
import '../data/datasources/app_update_remote_datasource.dart';
import 'state/app_update_checker.dart';
import 'state/listening_history_notifier.dart';
import '../domain/entities/listening_history.dart';
import '../domain/entities/song.dart';
import 'state/youtube_search_notifier.dart';
import 'state/youtube_search_state.dart';
import '../data/repositories_impl/audio_player_repository_impl.dart';
import '../data/repositories_impl/media_query_repository_impl.dart';
import '../data/repositories_impl/playlist_repository_impl.dart';
import '../domain/entities/playback_state.dart';
import '../domain/repositories/audio_player_repository.dart';
import '../domain/repositories/media_query_repository.dart';
import '../domain/repositories/playlist_repository.dart';
import 'state/library_notifier.dart';
import 'state/library_state.dart';
import 'state/player_notifier.dart';
import 'state/playlist_notifier.dart';
import 'state/playlist_state.dart';
import 'state/theme_notifier.dart';
import '../presentation/theme/comic_theme_tokens.dart';

import '../core/services/system_volume_service.dart';
import '../data/datasources/lyrics_local_datasource.dart';
import '../data/datasources/lyrics_remote_datasource.dart';
import '../data/repositories_impl/lyrics_repository_impl.dart';
import '../domain/repositories/lyrics_repository.dart';
import 'state/lyrics_notifier.dart';
import 'state/lyrics_state.dart';
import '../data/datasources/album_cover_local_datasource.dart';
import 'state/album_cover_notifier.dart';
import '../data/datasources/custom_album_local_datasource.dart';
import '../data/repositories_impl/custom_album_repository_impl.dart';
import '../domain/repositories/custom_album_repository.dart';
import 'state/custom_album_notifier.dart';
import 'state/custom_album_state.dart';
import '../data/datasources/song_metadata_local_datasource.dart';

// Inyección del servicio de notificaciones y segundo plano
final mediaNotificationServiceProvider = Provider<IMediaNotificationService>((
  ref,
) {
  return MediaNotificationServiceImpl();
});

// Inyección del servicio de sincronización de volumen del sistema
final systemVolumeServiceProvider = Provider<ISystemVolumeService>((ref) {
  return SystemVolumeServiceImpl();
});

// Inyección del servicio de permisos
final permissionServiceProvider = Provider<IPermissionService>((ref) {
  return PermissionService();
});

// Inyección del repositorio de escaneo de archivos locales
final mediaQueryRepositoryProvider = Provider<MediaQueryRepository>((ref) {
  final permissionService = ref.watch(permissionServiceProvider);
  return MediaQueryRepositoryImpl(permissionService: permissionService);
});

// Cliente de YouTube compartido (búsqueda y streams de audio)
final youtubeRemoteDataSourceProvider = Provider<YoutubeRemoteDataSource>((
  ref,
) {
  final dataSource = YoutubeRemoteDataSourceImpl();
  ref.onDispose(dataSource.dispose);
  return dataSource;
});

// Reproductor oficial de YouTube. Una sola instancia: la vista que lo
// muestra (YoutubePlayerHost) y el motor de reproducción la comparten.
final youtubePlayerControllerProvider = Provider<YoutubePlayerController>((
  ref,
) {
  return YoutubePlayerController(
    params: const YoutubePlayerParams(
      // Los controles son los de la app; los del video los duplicarían.
      showControls: false,
      showFullscreenButton: false,
      strictRelatedVideos: true,
      // Sin subtítulos encima del video: la app tiene su propia letra.
      enableCaption: false,
      // Tocar el video mostraría la capa de YouTube (título, "más videos").
      pointerEvents: PointerEvents.none,
    ),
  );
});

// Party compartida (Supabase). Null si no hay configuración o
// Supabase.initialize falló (ver main.dart): la party queda no disponible.
final partyRepositoryProvider = Provider<PartyRepository?>((ref) {
  if (!AppEnv.hasSupabaseConfig) return null;
  try {
    return PartyRepositoryImpl(Supabase.instance.client);
  } catch (_) {
    return null; // Supabase no quedó inicializado
  }
});

// Hace sonar en este teléfono lo que dice la party. Se mantiene vivo
// desde MusicPlayerApp.
final partySyncControllerProvider = Provider<PartySyncController>((ref) {
  return PartySyncController(ref);
});

final partySessionNotifierProvider =
    NotifierProvider<PartySessionNotifier, PartySessionState>(
      PartySessionNotifier.new,
    );

// Modo ahorro de datos de YouTube (solo portada, calidad mínima)
/// Playlists de YouTube guardadas por el usuario.
final savedYoutubePlaylistsProvider =
    NotifierProvider<SavedYoutubePlaylistsNotifier, List<YoutubePlaylist>>(
      SavedYoutubePlaylistsNotifier.new,
    );

final youtubeDataSaverProvider =
    NotifierProvider<YoutubeDataSaverNotifier, bool>(
      YoutubeDataSaverNotifier.new,
    );

final youtubeVideoPlayerProvider = Provider<YoutubeVideoPlayer>((ref) {
  final player = YoutubeVideoPlayerImpl(
    ref.watch(youtubePlayerControllerProvider),
  );
  ref.onDispose(player.dispose);
  return player;
});

final youtubeRepositoryProvider = Provider<YoutubeRepository>((ref) {
  return YoutubeRepositoryImpl(ref.watch(youtubeRemoteDataSourceProvider));
});

// Búsqueda de canciones en YouTube
final youtubeSearchNotifierProvider =
    NotifierProvider<YoutubeSearchNotifier, YoutubeSearchState>(
      YoutubeSearchNotifier.new,
    );

// Inyección del repositorio de reproducción de audio (Singleton gestionado por Riverpod)
final audioPlayerRepositoryProvider = Provider<AudioPlayerRepository>((ref) {
  final repo = AudioPlayerRepositoryImpl(
    video: ref.watch(youtubeVideoPlayerProvider),
  );
  ref.onDispose(() => repo.dispose());
  return repo;
});

// Inyección del datasource local de listas de reproducción
final playlistLocalDatasourceProvider = Provider<PlaylistLocalDatasource>((
  ref,
) {
  return PlaylistLocalDatasourceImpl();
});

// Inyección del repositorio de listas de reproducción
final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  final datasource = ref.watch(playlistLocalDatasourceProvider);
  return PlaylistRepositoryImpl(datasource);
});

// NotifierProvider moderno (Riverpod 3) de la biblioteca de canciones
final libraryNotifierProvider = NotifierProvider<LibraryNotifier, LibraryState>(
  LibraryNotifier.new,
);

// NotifierProvider moderno (Riverpod 3) del reproductor de música activo
final playerNotifierProvider = NotifierProvider<PlayerNotifier, PlaybackState>(
  PlayerNotifier.new,
);

// NotifierProvider moderno (Riverpod 3) para gestión de playlists
final playlistNotifierProvider =
    NotifierProvider<PlaylistNotifier, PlaylistState>(PlaylistNotifier.new);

// Provider del tema visual de la aplicación (Comic Dark #161617, Light, Barcelona)
final themeNotifierProvider = NotifierProvider<ThemeNotifier, ThemeState>(
  ThemeNotifier.new,
);

// Selector directo y reactivo a los tokens de diseño activos
final themeTokensProvider = Provider<ComicThemeTokens>((ref) {
  return ref.watch(themeNotifierProvider).tokens;
});

// Inyección de datasources y repositorio de letras (Lyrics LRCLIB + Cache)
final lyricsRemoteDataSourceProvider = Provider<LyricsRemoteDataSource>((ref) {
  return LyricsRemoteDataSourceImpl();
});

final lyricsLocalDataSourceProvider = Provider<LyricsLocalDataSource>((ref) {
  return LyricsLocalDataSourceImpl();
});

final lyricsRepositoryProvider = Provider<LyricsRepository>((ref) {
  final remote = ref.watch(lyricsRemoteDataSourceProvider);
  final local = ref.watch(lyricsLocalDataSourceProvider);
  return LyricsRepositoryImpl(local, remote);
});

// NotifierProvider moderno (Riverpod 3) para gestión de letras sincronizadas
final lyricsNotifierProvider = NotifierProvider<LyricsNotifier, LyricsState>(
  LyricsNotifier.new,
);

// Inyección de datasource y notifier para portadas personalizadas de álbumes
final albumCoverLocalDataSourceProvider = Provider<AlbumCoverLocalDataSource>((
  ref,
) {
  return AlbumCoverLocalDataSourceImpl();
});

final albumCoverNotifierProvider =
    NotifierProvider<AlbumCoverNotifier, Map<String, String>>(
      AlbumCoverNotifier.new,
    );

// Inyección de datasource y repositorio para Álbumes Propios / Personalizados
final customAlbumLocalDataSourceProvider = Provider<CustomAlbumLocalDataSource>(
  (ref) {
    return CustomAlbumLocalDataSourceImpl();
  },
);

final customAlbumRepositoryProvider = Provider<CustomAlbumRepository>((ref) {
  final local = ref.watch(customAlbumLocalDataSourceProvider);
  return CustomAlbumRepositoryImpl(local);
});

final customAlbumNotifierProvider =
    NotifierProvider<CustomAlbumNotifier, CustomAlbumState>(
      CustomAlbumNotifier.new,
    );

// Inyección de datasource para metadatos personalizados de canciones
final songMetadataLocalDataSourceProvider =
    Provider<SongMetadataLocalDataSource>((ref) {
      return SongMetadataLocalDataSourceImpl();
    });

/// Revisa si hay una versión nueva publicada en GitHub.
final appUpdateCheckerProvider = Provider<AppUpdateChecker>(
  (ref) => AppUpdateChecker(AppUpdateRemoteDataSource()),
);

/// Descarga de la versión nueva; sigue aunque se cierre el aviso.
final appUpdateDownloadProvider =
    NotifierProvider<AppUpdateDownloadNotifier, AppUpdateDownloadState>(
      AppUpdateDownloadNotifier.new,
    );

/// Lo que el usuario escuchó (base del inicio personalizado).
final listeningHistoryProvider =
    NotifierProvider<ListeningHistoryNotifier, ListeningHistory>(
      ListeningHistoryNotifier.new,
    );

/// "Para ti" (R-H4): canciones de YouTube relacionadas con [seed]. Si
/// YouTube no da relacionadas (a veces rechaza la consulta aunque el video
/// suene), se buscan canciones del mismo artista. Se pide una vez por semilla.
final forYouProvider = FutureProvider.autoDispose.family<List<Song>, Song>((
  ref,
  seed,
) async {
  final youtube = ref.read(youtubeRepositoryProvider);
  try {
    final related = await youtube.related(seed.youtubeId!);
    if (related.isNotEmpty) return related;
  } catch (_) {
    // Plan B abajo.
  }
  return youtube.search(seed.artist);
});
