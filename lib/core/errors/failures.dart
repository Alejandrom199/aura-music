import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  final String? code;

  const Failure({required this.message, this.code});

  @override
  List<Object?> get props => [message, code];
}

class StoragePermissionFailure extends Failure {
  const StoragePermissionFailure({
    super.message = 'Permiso denegado para acceder a la memoria de audio.',
    super.code = 'PERMISSION_DENIED',
  });
}

class AudioPlaybackFailure extends Failure {
  const AudioPlaybackFailure({
    super.message = 'Error al reproducir el archivo de audio.',
    super.code = 'PLAYBACK_ERROR',
  });
}

class MediaScanFailure extends Failure {
  const MediaScanFailure({
    super.message = 'Error al escanear los archivos de audio locales.',
    super.code = 'SCAN_ERROR',
  });
}

class YoutubeFailure extends Failure {
  /// Se pidió otra canción antes de que esta empezara: no es un error.
  static const String replacedCode = 'YOUTUBE_REPLACED';

  const YoutubeFailure({
    super.message = 'No se pudo obtener la canción de YouTube.',
    super.code = 'YOUTUBE_ERROR',
  });

  bool get wasReplaced => code == replacedCode;
}

/// Errores de la party. [code] viene de las funciones de Supabase
/// (p. ej. 'party_not_found', 'not_a_member') o es 'unknown'.
class PartyFailure extends Failure {
  const PartyFailure({required super.message, super.code = 'unknown'});

  static const String partyNotFound = 'party_not_found';
  static const String notAMember = 'not_a_member';
  static const String itemNotFound = 'item_not_found';
  static const String notAuthenticated = 'not_authenticated';
  static const String onlyYoutube = 'only_youtube';
  static const String notConfigured = 'not_configured';
  static const String notHost = 'not_host';
  static const String skipRequiresVotes = 'skip_requires_votes';
}
