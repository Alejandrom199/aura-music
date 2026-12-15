/// Controles de reproducción cuando el teléfono está en una party: en vez
/// de actuar sobre el reproductor local, mandan la orden a la party y el
/// motor de sincronización la aplica en todos los teléfonos.
abstract class PartyTransport {
  Future<void> togglePlayPause();
  Future<void> skipToNext();
  Future<void> skipToPrevious();
  Future<void> seek(Duration position);
}
