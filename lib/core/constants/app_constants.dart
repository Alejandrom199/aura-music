/// Constantes globales de la aplicación sin valores quemados en la UI.
class AppConstants {
  static const List<String> supportedAudioExtensions = [
    '.mp3',
    '.flac',
    '.wav',
    '.m4a',
    '.aac',
    '.ogg',
  ];

  static const String unknownTitle = 'Canción desconocida';
  static const String unknownArtist = 'Artista desconocido';
  static const String unknownAlbum = 'Álbum desconocido';

  // Animaciones y transiciones
  static const Duration animationDurationShort = Duration(milliseconds: 200);
  static const Duration animationDurationMedium = Duration(milliseconds: 350);
}
